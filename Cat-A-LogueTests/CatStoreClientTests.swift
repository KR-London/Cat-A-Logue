import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

struct AnimalStoreClientTests {
    @Test func inMemoryStoreRoundTripsAnimalsAndImages() throws {
        let store = AnimalStoreClient.inMemory()

        #expect(try store.load(.cats).isEmpty)

        let fileName = try store.saveImage(Data([1, 2, 3]))
        #expect(try store.loadImage(fileName) == Data([1, 2, 3]))

        let animals = [
            Animal(
                id: .mock(0),
                name: "Biscuit",
                stats: AnimalStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 1),
                sightings: [
                    Sighting(id: .mock(1), date: Date(timeIntervalSince1970: 0), photoFileName: fileName)
                ]
            )
        ]
        try store.save(animals, .cats)

        #expect(try store.load(.cats) == animals)
        #expect(try store.load(.birds).isEmpty)
    }

    @Test func loadingAMissingImageThrows() {
        let store = AnimalStoreClient.inMemory()
        #expect(throws: (any Error).self) {
            _ = try store.loadImage("does-not-exist.jpg")
        }
    }

    @Test func inMemoryStoreRoundTripsTheEntryCount() throws {
        let store = AnimalStoreClient.inMemory()

        #expect(try store.loadEntryCount() == 0)

        try store.saveEntryCount(4)
        #expect(try store.loadEntryCount() == 4)
    }

    @Test func inMemoryStoreRoundTripsMilestoneProgress() throws {
        let store = AnimalStoreClient.inMemory()

        #expect(try store.loadMilestoneProgress().isEmpty)

        try store.saveMilestoneProgress(["cats": 25, "birds": 10])
        #expect(try store.loadMilestoneProgress() == ["cats": 25, "birds": 10])
    }
}
