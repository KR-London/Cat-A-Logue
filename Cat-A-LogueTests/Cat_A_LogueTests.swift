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

/// Tests for the pure grouping logic that decides which animal a new photo belongs to.
struct AnimalMatcherTests {
    /// Encodes a feature print as a single byte so distances are easy to reason about.
    private func fingerprint(_ value: UInt8) -> Data { Data([value]) }

    /// Distance = tenths of the byte difference (prints 10 apart => distance 1.0).
    private let distance: (Data, Data) throws -> Float = { lhs, rhs in
        abs(Float(lhs.first ?? 0) - Float(rhs.first ?? 0)) / 10
    }

    private func animal(_ id: Int, name: String = "Animal", sightings: [Sighting]) -> Animal {
        Animal(id: .mock(id), name: name, sightings: IdentifiedArray(uniqueElements: sightings))
    }

    private func sighting(
        _ id: Int,
        animalPrint: UInt8,
        scenePrint: UInt8? = nil,
        coordinate: Coordinate? = nil
    ) -> Sighting {
        Sighting(
            id: .mock(id),
            date: Date(timeIntervalSince1970: 0),
            photoFileName: "\(id).jpg",
            coordinate: coordinate,
            animalFeaturePrintData: fingerprint(animalPrint),
            featurePrintData: scenePrint.map(fingerprint)
        )
    }

    @Test func picksNearestAnimalSpecificMatch() {
        let animals: IdentifiedArrayOf<Animal> = [
            animal(1, sightings: [sighting(10, animalPrint: 50)]),
            animal(2, sightings: [sighting(20, animalPrint: 80)]),
        ]

        let result = AnimalMatcher().bestMatch(
            candidateAnimalFeaturePrint: fingerprint(52),
            candidateSceneFeaturePrint: nil,
            candidateCoordinate: nil,
            animals: animals,
            distance: distance
        )

        #expect(result?.animalID == .mock(1))
    }

    @Test func returnsNilWhenAnimalSpecificSimilarityIsBelowThreshold() {
        let animals: IdentifiedArrayOf<Animal> = [animal(1, sightings: [sighting(10, animalPrint: 10)])]

        let result = AnimalMatcher(minimumAnimalSimilarity: 0.70).bestMatch(
            candidateAnimalFeaturePrint: fingerprint(110),
            candidateSceneFeaturePrint: fingerprint(90),
            candidateCoordinate: nil,
            animals: animals,
            distance: distance
        )

        #expect(result == nil)
    }

    @Test func similarBackgroundCannotOverrideLowAnimalSimilarity() {
        let animals: IdentifiedArrayOf<Animal> = [animal(1, sightings: [sighting(10, animalPrint: 10, scenePrint: 90)])]

        let result = AnimalMatcher(minimumAnimalSimilarity: 0.70).bestMatch(
            candidateAnimalFeaturePrint: fingerprint(110),
            candidateSceneFeaturePrint: fingerprint(90),
            candidateCoordinate: nil,
            animals: animals,
            distance: distance
        )

        #expect(result == nil)
    }

    @Test func backgroundLightlyRanksEligibleAnimalMatches() {
        let animals: IdentifiedArrayOf<Animal> = [
            animal(1, name: "Same Wall", sightings: [sighting(10, animalPrint: 51, scenePrint: 50)]),
            animal(2, name: "Different Wall", sightings: [sighting(20, animalPrint: 51, scenePrint: 90)]),
        ]

        let result = AnimalMatcher(minimumAnimalSimilarity: 0.70).bestMatch(
            candidateAnimalFeaturePrint: fingerprint(50),
            candidateSceneFeaturePrint: fingerprint(50),
            candidateCoordinate: nil,
            animals: animals,
            distance: distance
        )

        #expect(result?.animalID == .mock(1))
        #expect(result?.confidence ?? 0 >= 0.70)
    }

    @Test func legacyWholeScenePrintsCanStillMatch() {
        let legacySighting = Sighting(
            id: .mock(10),
            date: Date(timeIntervalSince1970: 0),
            photoFileName: "legacy.jpg",
            featurePrintData: fingerprint(50)
        )
        let animals: IdentifiedArrayOf<Animal> = [animal(1, sightings: [legacySighting])]

        let result = AnimalMatcher(minimumAnimalSimilarity: 0.70).bestMatch(
            candidateAnimalFeaturePrint: fingerprint(20),
            candidateSceneFeaturePrint: fingerprint(51),
            candidateCoordinate: nil,
            animals: animals,
            distance: distance
        )

        #expect(result?.animalID == .mock(1))
    }

    @Test func proximityExcludesAGeographicallyDistantLookalike() {
        let near = Coordinate(latitude: 51.5000, longitude: -0.1000)
        let far = Coordinate(latitude: 52.5000, longitude: -0.1000) // ~111 km away
        let animals: IdentifiedArrayOf<Animal> = [
            animal(1, name: "Far Twin", sightings: [sighting(10, animalPrint: 50, coordinate: far)]),
            animal(2, name: "Near Twin", sightings: [sighting(20, animalPrint: 50, coordinate: near)]),
        ]

        let result = AnimalMatcher().bestMatch(
            candidateAnimalFeaturePrint: fingerprint(50),
            candidateSceneFeaturePrint: nil,
            candidateCoordinate: near,
            animals: animals,
            distance: distance
        )

        #expect(result?.animalID == .mock(2))
    }

    @Test func proximityIsIgnoredWhenCandidateHasNoLocation() {
        let far = Coordinate(latitude: 52.5, longitude: -0.1)
        let animals: IdentifiedArrayOf<Animal> = [animal(1, sightings: [sighting(10, animalPrint: 50, coordinate: far)])]

        let result = AnimalMatcher().bestMatch(
            candidateAnimalFeaturePrint: fingerprint(50),
            candidateSceneFeaturePrint: nil,
            candidateCoordinate: nil,
            animals: animals,
            distance: distance
        )

        #expect(result?.animalID == .mock(1))
    }

    @Test func returnsNilWithoutAnAnimalFeaturePrint() {
        let animals: IdentifiedArrayOf<Animal> = [animal(1, sightings: [sighting(10, animalPrint: 50)])]

        let result = AnimalMatcher().bestMatch(
            candidateAnimalFeaturePrint: nil,
            candidateSceneFeaturePrint: fingerprint(50),
            candidateCoordinate: nil,
            animals: animals,
            distance: distance
        )

        #expect(result == nil)
    }
}
