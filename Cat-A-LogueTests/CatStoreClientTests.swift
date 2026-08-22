import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

struct CatStoreClientTests {
    @Test func inMemoryStoreRoundTripsCatsAndImages() throws {
        let store = CatStoreClient.inMemory()

        #expect(try store.load(.cats).isEmpty)

        let fileName = try store.saveImage(Data([1, 2, 3]))
        #expect(try store.loadImage(fileName) == Data([1, 2, 3]))

        let cats = [
            Cat(
                id: .mock(0),
                name: "Biscuit",
                stats: CatStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 1),
                sightings: [
                    Sighting(id: .mock(1), date: Date(timeIntervalSince1970: 0), photoFileName: fileName)
                ]
            )
        ]
        try store.save(cats, .cats)

        #expect(try store.load(.cats) == cats)
        #expect(try store.load(.birds).isEmpty)
    }

    @Test func loadingAMissingImageThrows() {
        let store = CatStoreClient.inMemory()
        #expect(throws: (any Error).self) {
            _ = try store.loadImage("does-not-exist.jpg")
        }
    }

    @Test func inMemoryStoreRoundTripsTheEntryCount() throws {
        let store = CatStoreClient.inMemory()

        #expect(try store.loadEntryCount() == 0)

        try store.saveEntryCount(4)
        #expect(try store.loadEntryCount() == 4)
    }
}
