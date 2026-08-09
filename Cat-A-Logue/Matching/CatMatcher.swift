import ComposableArchitecture
import CoreLocation
import Foundation

/// The matcher's recommendation: which existing cat a new photo most likely belongs to.
struct MatchSuggestion: Equatable, Sendable {
    var catID: Cat.ID
    /// Distance between cat-focused feature prints. Smaller = more similar.
    var catVisualDistance: Float
    /// Distance between whole-scene feature prints, used only as a light background signal.
    var sceneVisualDistance: Float?
    /// Combined score used to rank eligible matches. Higher = more likely.
    var score: Double

    /// The displayed match confidence is the cat-specific similarity, not the background score.
    var confidence: Double { catSimilarity }

    var catSimilarity: Double {
        Self.similarity(for: catVisualDistance)
    }

    var sceneSimilarity: Double? {
        sceneVisualDistance.map(Self.similarity(for:))
    }

    /// Distance at which similarity reaches 0. Feature-print distances are typically ~0...2.
    static let referenceDistance = 1.5

    static func similarity(for distance: Float) -> Double {
        let normalised = Double(distance) / referenceDistance
        return max(0, min(1, 1 - normalised))
    }
}

/// Pure, dependency-free logic that decides which existing cat a new photo most likely belongs to.
///
/// It is deliberately kept free of Vision and CoreLocation side effects so it can be unit-tested
/// deterministically: callers inject a `distance` closure that yields the visual distance between
/// two feature prints. Grouping gates on cat-specific visual similarity, then uses a small amount of
/// whole-scene/background similarity and geographic proximity to rank matches.
struct CatMatcher: Sendable {
    /// Minimum cat-specific similarity for two photos to be considered the same cat.
    var minimumCatSimilarity: Double
    /// Maximum metres apart two sightings can be while still counting as the same neighbourhood cat.
    var proximityThreshold: CLLocationDistance
    /// How much the whole-scene/background score contributes after cat-specific thresholding.
    var sceneWeight: Double

    init(
        minimumCatSimilarity: Double = 0.70,
        proximityThreshold: CLLocationDistance = 200,
        sceneWeight: Double = 0.15
    ) {
        self.minimumCatSimilarity = minimumCatSimilarity
        self.proximityThreshold = proximityThreshold
        self.sceneWeight = sceneWeight
    }

    /// Ranks `cats` against a candidate photo and returns the best match, or `nil` for "new cat".
    ///
    /// - Parameters:
    ///   - candidateCatFeaturePrint: archived feature print of the cropped cat (nil => cannot match).
    ///   - candidateSceneFeaturePrint: archived feature print of the whole photo.
    ///   - candidateCoordinate: where the new photo was taken, if known.
    ///   - cats: the existing catalogue to rank against.
    ///   - distance: visual distance between two feature prints; throwing calls are skipped.
    /// - Returns: the highest scoring cat whose cat-specific similarity passes the threshold.
    func bestMatch(
        candidateCatFeaturePrint: Data?,
        candidateSceneFeaturePrint: Data?,
        candidateCoordinate: Coordinate?,
        cats: IdentifiedArrayOf<Cat>,
        distance: (Data, Data) throws -> Float
    ) -> MatchSuggestion? {
        guard let candidateCatFeaturePrint else { return nil }

        var suggestions: [MatchSuggestion] = []
        for cat in cats {
            var best: MatchSuggestion?
            for sighting in cat.sightings {
                // When both coordinates are known, exclude sightings that are too far away.
                if let candidateCoordinate, let sightingCoordinate = sighting.coordinate,
                   candidateCoordinate.distance(to: sightingCoordinate) > proximityThreshold {
                    continue
                }

                let storedCatPrint = sighting.catFeaturePrintData ?? sighting.featurePrintData
                guard let storedCatPrint,
                      let catDistance = try? distance(candidateCatFeaturePrint, storedCatPrint) else {
                    continue
                }

                let catSimilarity = MatchSuggestion.similarity(for: catDistance)
                guard catSimilarity >= minimumCatSimilarity else { continue }

                let sceneDistance: Float?
                if let candidateSceneFeaturePrint, let storedScenePrint = sighting.featurePrintData {
                    sceneDistance = try? distance(candidateSceneFeaturePrint, storedScenePrint)
                } else {
                    sceneDistance = nil
                }

                let sceneSimilarity = sceneDistance.map(MatchSuggestion.similarity(for:)) ?? catSimilarity
                let clampedSceneWeight = max(0, min(1, sceneWeight))
                let score = catSimilarity * (1 - clampedSceneWeight) + sceneSimilarity * clampedSceneWeight
                let suggestion = MatchSuggestion(
                    catID: cat.id,
                    catVisualDistance: catDistance,
                    sceneVisualDistance: sceneDistance,
                    score: score
                )

                if best.map({ suggestion.score > $0.score }) ?? true {
                    best = suggestion
                }
            }

            if let best {
                suggestions.append(best)
            }
        }

        return suggestions.max { $0.score < $1.score }
    }
}
