import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

@MainActor
struct AppFeatureTests {
    private let fixedDate = Date(timeIntervalSince1970: 1_000)

    @Test func loadsCatsOnTask() async {
        let stored = Cat(id: .mock(5), name: "Simba")

        let store = TestStore(initialState: AppFeature.State()) {
            AppFeature()
        }
        store.dependencies.catStore.load = { [stored] }

        await store.send(.task) { $0.isLoading = true }
        await store.receive(\.catsLoaded) {
            $0.isLoading = false
            $0.cats = [stored]
        }
    }

    @Test func capturingAPhotoForANewCatInsertsAndPersistsIt() async {
        let savedCats = LockIsolated<[Cat]>([])

        let store = TestStore(initialState: AppFeature.State()) {
            AppFeature()
        }
        store.dependencies.uuid = .incrementing
        store.dependencies.date = .constant(fixedDate)
        store.dependencies.catStore.saveImage = { _ in "photo.jpg" }
        store.dependencies.catStore.save = { cats in savedCats.setValue(cats) }

        await store.send(.imageCaptured(Data([1]))) {
            $0.capture = CaptureFeature.State(imageData: Data([1]), cats: [])
        }

        let request = CaptureFeature.AddSightingRequest(
            imageData: Data([1]),
            coordinate: nil,
            notes: "Sat on the garden wall",
            featurePrintData: nil,
            target: .newCat(name: "Milo", breed: "Tabby", stats: CatStats())
        )

        let expected = Cat(
            id: .mock(1),
            name: "Milo",
            breed: "Tabby",
            stats: CatStats(),
            sightings: [
                Sighting(
                    id: .mock(0),
                    date: fixedDate,
                    photoFileName: "photo.jpg",
                    notes: "Sat on the garden wall"
                )
            ]
        )

        await store.send(.capture(.presented(.delegate(.addSighting(request))))) {
            $0.capture = nil
        }
        await store.receive(\.catsLoaded) {
            $0.cats = [expected]
        }

        #expect(savedCats.value == [expected])
    }

    @Test func capturingAPhotoForAnExistingCatAppendsASighting() async {
        let existing = Cat(id: .mock(9), name: "Cleo")

        let store = TestStore(initialState: AppFeature.State(cats: [existing])) {
            AppFeature()
        }
        store.dependencies.uuid = .incrementing
        store.dependencies.date = .constant(fixedDate)
        store.dependencies.catStore.saveImage = { _ in "photo.jpg" }
        store.dependencies.catStore.save = { _ in }

        await store.send(.imageCaptured(Data([1]))) {
            $0.capture = CaptureFeature.State(imageData: Data([1]), cats: [existing])
        }

        let request = CaptureFeature.AddSightingRequest(
            imageData: Data([1]),
            coordinate: nil,
            notes: "",
            featurePrintData: nil,
            target: .existing(existing.id)
        )

        var expected = existing
        expected.sightings.append(
            Sighting(id: .mock(0), date: fixedDate, photoFileName: "photo.jpg")
        )

        await store.send(.capture(.presented(.delegate(.addSighting(request))))) {
            $0.capture = nil
        }
        await store.receive(\.catsLoaded) {
            $0.cats = [expected]
        }
    }
}
