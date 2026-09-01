import ComposableArchitecture
import CoreLocation
import Foundation

/// The matcher's recommendation: which existing animal a new photo most likely belongs to.
struct MatchSuggestion: Equatable, Sendable {
    var animalID: Animal.ID
    /// Distance between animal-focused feature prints. Smaller = more similar.
    var animalVisualDistance: Float
    /// Distance between whole-scene feature prints, used only as a light background signal.
    var sceneVisualDistance: Float?
    /// Combined score used to rank eligible matches. Higher = more likely.
    var score: Double

    /// The displayed match confidence is the animal-specific similarity, not the background score.
    var confidence: Double { animalSimilarity }

    var animalSimilarity: Double {
        Self.similarity(for: animalVisualDistance)
    }

    var sceneSimilarity: Double? {
        sceneVisualDistance.map(Self.similarity(for:))
    }

    /// Distance at which similarity reaches 0. Vision feature-print distances commonly exceed 1.0,
    /// so this keeps the user-facing percentage calibrated for real captures.
    static let referenceDistance = 3.0

    static func similarity(for distance: Float) -> Double {
        let normalised = Double(distance) / referenceDistance
        return max(0, min(1, 1 - normalised))
    }
}

/// Pure, dependency-free logic that decides which existing animal a new photo most likely belongs to.
///
/// It is deliberately kept free of Vision and CoreLocation side effects so it can be unit-tested
/// deterministically: callers inject a `distance` closure that yields the visual distance between
/// two feature prints. Grouping gates on animal-specific visual similarity, then uses a small amount of
/// whole-scene/background similarity and geographic proximity to rank matches.
struct AnimalMatcher: Sendable {
    /// Minimum animal-specific similarity for two photos to be considered the same animal.
    var minimumAnimalSimilarity: Double
    /// Maximum metres apart two sightings can be while still counting as the same neighbourhood animal.
    var proximityThreshold: CLLocationDistance
    /// How much the whole-scene/background score contributes after animal-specific thresholding.
    var sceneWeight: Double

    init(
        minimumAnimalSimilarity: Double = 0.70,
        proximityThreshold: CLLocationDistance = 200,
        sceneWeight: Double = 0.10
    ) {
        self.minimumAnimalSimilarity = minimumAnimalSimilarity
        self.proximityThreshold = proximityThreshold
        self.sceneWeight = sceneWeight
    }

    /// Ranks `animals` against a candidate photo and returns the best match, or `nil` for "new animal".
    ///
    /// - Parameters:
    ///   - candidateAnimalFeaturePrint: archived feature print of the cropped animal (nil => cannot match).
    ///   - candidateSceneFeaturePrint: archived feature print of the whole photo.
    ///   - candidateCoordinate: where the new photo was taken, if known.
    ///   - animals: the existing catalogue to rank against.
    ///   - distance: visual distance between two feature prints; throwing calls are skipped.
    /// - Returns: the highest scoring animal whose animal-specific similarity passes the threshold.
    func bestMatch(
        candidateAnimalFeaturePrint: Data?,
        candidateSceneFeaturePrint: Data?,
        candidateCoordinate: Coordinate?,
        animals: IdentifiedArrayOf<Animal>,
        distance: (Data, Data) throws -> Float
    ) -> MatchSuggestion? {
        guard let candidateAnimalFeaturePrint else { return nil }

        var suggestions: [MatchSuggestion] = []
        for animal in animals {
            var best: MatchSuggestion?
            for sighting in animal.sightings {
                // When both coordinates are known, exclude sightings that are too far away.
                if let candidateCoordinate, let sightingCoordinate = sighting.coordinate,
                   candidateCoordinate.distance(to: sightingCoordinate) > proximityThreshold {
                    continue
                }

                let storedAnimalPrint = sighting.animalFeaturePrintData
                let sceneDistance: Float?
                if let candidateSceneFeaturePrint, let storedScenePrint = sighting.featurePrintData {
                    sceneDistance = try? distance(candidateSceneFeaturePrint, storedScenePrint)
                } else {
                    sceneDistance = nil
                }

                let animalDistance: Float?
                if let storedAnimalPrint {
                    animalDistance = try? distance(candidateAnimalFeaturePrint, storedAnimalPrint)
                } else {
                    // Legacy sightings only stored whole-scene prints. Compare scene-to-scene rather
                    // than crop-to-scene so existing catalogues can still produce matches.
                    animalDistance = sceneDistance
                }
                guard let animalDistance else { continue }

                let animalSimilarity = MatchSuggestion.similarity(for: animalDistance)
                guard animalSimilarity >= minimumAnimalSimilarity else { continue }

                let sceneSimilarity = sceneDistance.map(MatchSuggestion.similarity(for:)) ?? animalSimilarity
                let clampedSceneWeight = max(0, min(1, sceneWeight))
                let score = animalSimilarity * (1 - clampedSceneWeight) + sceneSimilarity * clampedSceneWeight
                let suggestion = MatchSuggestion(
                    animalID: animal.id,
                    animalVisualDistance: animalDistance,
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
