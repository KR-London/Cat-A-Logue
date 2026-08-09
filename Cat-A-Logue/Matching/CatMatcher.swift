import ComposableArchitecture
import CoreLocation
import Foundation

/// The matcher's recommendation: which existing cat a new photo most likely belongs to.
struct MatchSuggestion: Equatable, Sendable {
    var catID: Cat.ID
    /// Vision feature-print distance to the closest matching sighting. Smaller = more similar.
    var visualDistance: Float

    /// A 0...1 confidence for display, derived from the visual distance.
    var confidence: Double {
        let normalised = Double(visualDistance) / MatchSuggestion.referenceDistance
        return max(0, min(1, 1 - normalised))
    }

    /// Distance at which confidence reaches 0. Feature-print distances are typically ~0...2.
    static let referenceDistance = 1.5
}

/// Pure, dependency-free logic that decides which existing cat a new photo most likely belongs to.
///
/// It is deliberately kept free of Vision and CoreLocation side effects so it can be unit-tested
/// deterministically: callers inject a `distance` closure that yields the visual distance between
/// two feature prints. Grouping combines **visual similarity** with **geographic proximity**.
struct CatMatcher: Sendable {
    /// Maximum feature-print distance for two photos to be considered the same cat (smaller = stricter).
    var visualThreshold: Float
    /// Maximum metres apart two sightings can be while still counting as the same neighbourhood cat.
    var proximityThreshold: CLLocationDistance

    init(visualThreshold: Float = 0.85, proximityThreshold: CLLocationDistance = 200) {
        self.visualThreshold = visualThreshold
        self.proximityThreshold = proximityThreshold
    }

    /// Ranks `cats` against a candidate photo and returns the best match, or `nil` for "new cat".
    ///
    /// - Parameters:
    ///   - candidateFeaturePrint: archived feature print of the new photo (nil ⇒ cannot match).
    ///   - candidateCoordinate: where the new photo was taken, if known.
    ///   - cats: the existing catalogue to rank against.
    ///   - distance: visual distance between two feature prints; throwing calls are skipped.
    /// - Returns: the closest cat within both thresholds, or `nil` when nothing qualifies.
    func bestMatch(
        candidateFeaturePrint: Data?,
        candidateCoordinate: Coordinate?,
        cats: IdentifiedArrayOf<Cat>,
        distance: (Data, Data) throws -> Float
    ) -> MatchSuggestion? {
        guard let candidateFeaturePrint else { return nil }

        var suggestions: [MatchSuggestion] = []
        for cat in cats {
            var closest: Float?
            for sighting in cat.sightings {
                guard let storedPrint = sighting.featurePrintData else { continue }

                // When both coordinates are known, exclude sightings that are too far away.
                if let candidateCoordinate, let sightingCoordinate = sighting.coordinate,
                   candidateCoordinate.distance(to: sightingCoordinate) > proximityThreshold {
                    continue
                }

                guard let d = try? distance(candidateFeaturePrint, storedPrint) else { continue }
                guard d <= visualThreshold else { continue }
                closest = min(closest ?? .greatestFiniteMagnitude, d)
            }

            if let closest {
                suggestions.append(MatchSuggestion(catID: cat.id, visualDistance: closest))
            }
        }

        return suggestions.min { $0.visualDistance < $1.visualDistance }
    }
}
