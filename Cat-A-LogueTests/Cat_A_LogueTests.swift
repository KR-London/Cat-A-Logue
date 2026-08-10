import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

extension UUID {
    /// Deterministic UUID for tests, matching the `.incrementing` UUID generator's output.
    static func mock(_ value: Int) -> UUID {
        UUID(uuidString: "00000000-0000-0000-0000-\(String(format: "%012x", value))")!
    }
}

/// Tests for the pure grouping logic that decides which cat a new photo belongs to.
struct CatMatcherTests {
    /// Encodes a feature print as a single byte so distances are easy to reason about.
    private func fingerprint(_ value: UInt8) -> Data { Data([value]) }

    /// Distance = tenths of the byte difference (prints 10 apart => distance 1.0).
    private let distance: (Data, Data) throws -> Float = { lhs, rhs in
        abs(Float(lhs.first ?? 0) - Float(rhs.first ?? 0)) / 10
    }

    private func cat(_ id: Int, name: String = "Cat", sightings: [Sighting]) -> Cat {
        Cat(id: .mock(id), name: name, sightings: IdentifiedArray(uniqueElements: sightings))
    }

    private func sighting(
        _ id: Int,
        catPrint: UInt8,
        scenePrint: UInt8? = nil,
        coordinate: Coordinate? = nil
    ) -> Sighting {
        Sighting(
            id: .mock(id),
            date: Date(timeIntervalSince1970: 0),
            photoFileName: "\(id).jpg",
            coordinate: coordinate,
            catFeaturePrintData: fingerprint(catPrint),
            featurePrintData: scenePrint.map(fingerprint)
        )
    }

    @Test func picksNearestCatSpecificMatch() {
        let cats: IdentifiedArrayOf<Cat> = [
            cat(1, sightings: [sighting(10, catPrint: 50)]),
            cat(2, sightings: [sighting(20, catPrint: 80)]),
        ]

        let result = CatMatcher().bestMatch(
            candidateCatFeaturePrint: fingerprint(52),
            candidateSceneFeaturePrint: nil,
            candidateCoordinate: nil,
            cats: cats,
            distance: distance
        )

        #expect(result?.catID == .mock(1))
    }

    @Test func returnsNilWhenCatSpecificSimilarityIsBelowThreshold() {
        let cats: IdentifiedArrayOf<Cat> = [cat(1, sightings: [sighting(10, catPrint: 10)])]

        let result = CatMatcher(minimumCatSimilarity: 0.70).bestMatch(
            candidateCatFeaturePrint: fingerprint(110),
            candidateSceneFeaturePrint: fingerprint(90),
            candidateCoordinate: nil,
            cats: cats,
            distance: distance
        )

        #expect(result == nil)
    }

    @Test func similarBackgroundCannotOverrideLowCatSimilarity() {
        let cats: IdentifiedArrayOf<Cat> = [cat(1, sightings: [sighting(10, catPrint: 10, scenePrint: 90)])]

        let result = CatMatcher(minimumCatSimilarity: 0.70).bestMatch(
            candidateCatFeaturePrint: fingerprint(110),
            candidateSceneFeaturePrint: fingerprint(90),
            candidateCoordinate: nil,
            cats: cats,
            distance: distance
        )

        #expect(result == nil)
    }

    @Test func backgroundLightlyRanksEligibleCatMatches() {
        let cats: IdentifiedArrayOf<Cat> = [
            cat(1, name: "Same Wall", sightings: [sighting(10, catPrint: 51, scenePrint: 50)]),
            cat(2, name: "Different Wall", sightings: [sighting(20, catPrint: 51, scenePrint: 90)]),
        ]

        let result = CatMatcher(minimumCatSimilarity: 0.70).bestMatch(
            candidateCatFeaturePrint: fingerprint(50),
            candidateSceneFeaturePrint: fingerprint(50),
            candidateCoordinate: nil,
            cats: cats,
            distance: distance
        )

        #expect(result?.catID == .mock(1))
        #expect(result?.confidence ?? 0 >= 0.70)
    }

    @Test func legacyWholeScenePrintsCanStillMatch() {
        let legacySighting = Sighting(
            id: .mock(10),
            date: Date(timeIntervalSince1970: 0),
            photoFileName: "legacy.jpg",
            featurePrintData: fingerprint(50)
        )
        let cats: IdentifiedArrayOf<Cat> = [cat(1, sightings: [legacySighting])]

        let result = CatMatcher(minimumCatSimilarity: 0.70).bestMatch(
            candidateCatFeaturePrint: fingerprint(20),
            candidateSceneFeaturePrint: fingerprint(51),
            candidateCoordinate: nil,
            cats: cats,
            distance: distance
        )

        #expect(result?.catID == .mock(1))
    }

    @Test func proximityExcludesAGeographicallyDistantLookalike() {
        let near = Coordinate(latitude: 51.5000, longitude: -0.1000)
        let far = Coordinate(latitude: 52.5000, longitude: -0.1000) // ~111 km away
        let cats: IdentifiedArrayOf<Cat> = [
            cat(1, name: "Far Twin", sightings: [sighting(10, catPrint: 50, coordinate: far)]),
            cat(2, name: "Near Twin", sightings: [sighting(20, catPrint: 50, coordinate: near)]),
        ]

        let result = CatMatcher().bestMatch(
            candidateCatFeaturePrint: fingerprint(50),
            candidateSceneFeaturePrint: nil,
            candidateCoordinate: near,
            cats: cats,
            distance: distance
        )

        #expect(result?.catID == .mock(2))
    }

    @Test func proximityIsIgnoredWhenCandidateHasNoLocation() {
        let far = Coordinate(latitude: 52.5, longitude: -0.1)
        let cats: IdentifiedArrayOf<Cat> = [cat(1, sightings: [sighting(10, catPrint: 50, coordinate: far)])]

        let result = CatMatcher().bestMatch(
            candidateCatFeaturePrint: fingerprint(50),
            candidateSceneFeaturePrint: nil,
            candidateCoordinate: nil,
            cats: cats,
            distance: distance
        )

        #expect(result?.catID == .mock(1))
    }

    @Test func returnsNilWithoutACatFeaturePrint() {
        let cats: IdentifiedArrayOf<Cat> = [cat(1, sightings: [sighting(10, catPrint: 50)])]

        let result = CatMatcher().bestMatch(
            candidateCatFeaturePrint: nil,
            candidateSceneFeaturePrint: fingerprint(50),
            candidateCoordinate: nil,
            cats: cats,
            distance: distance
        )

        #expect(result == nil)
    }
}
