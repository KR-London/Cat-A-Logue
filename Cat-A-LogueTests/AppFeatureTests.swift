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
        } withDependencies: {
            $0.catStore.load = { _ in [stored] }
            $0.catStore.loadEntryCount = { 0 }
            $0.purchases = .previewValue
        }

        await store.send(.task(.cats)) { $0.isLoading = true }
        await store.receive(\.catsLoaded) {
            $0.isLoading = false
            $0.cats = [stored]
        }
        await store.receive(\.freeEntriesUsedLoaded)
    }

    @Test func hydratesFreeEntriesUsedOnTask() async {
        let store = TestStore(initialState: AppFeature.State()) {
            AppFeature()
        } withDependencies: {
            $0.catStore.load = { _ in [] }
            $0.catStore.loadEntryCount = { 4 }
            $0.purchases = .previewValue
        }

        await store.send(.task(.cats)) { $0.isLoading = true }
        await store.receive(\.catsLoaded) { $0.isLoading = false }
        await store.receive(\.freeEntriesUsedLoaded) { $0.freeEntriesUsed = 4 }
    }

    @Test func capturingAPhotoForANewCatInsertsAndPersistsIt() async {
        let savedCats = LockIsolated<[Cat]>([])
        let savedEntryCount = LockIsolated<Int?>(nil)

        let store = TestStore(initialState: AppFeature.State()) {
            AppFeature()
        }
        store.dependencies.uuid = .incrementing
        store.dependencies.date = .constant(fixedDate)
        store.dependencies.catStore.saveImage = { _ in "photo.jpg" }
        store.dependencies.catStore.save = { cats, _ in savedCats.setValue(cats) }
        store.dependencies.catStore.saveEntryCount = { count in savedEntryCount.setValue(count) }

        await store.send(.imageCaptured(Data([1]), matchThreshold: 0.70)) {
            $0.capture = CaptureFeature.State(imageData: Data([1]), cats: [], catalogueKind: .cats, matchThreshold: 0.70)
        }

        let request = CaptureFeature.AddSightingRequest(
            imageData: Data([1]),
            coordinate: nil,
            notes: "Sat on the garden wall",
            catFeaturePrintData: nil,
            featurePrintData: nil,
            catalogueKind: .cats,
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
            $0.freeEntriesUsed = 1
        }
        await store.receive(\.catsLoaded) {
            $0.cats = [expected]
        }

        #expect(savedCats.value == [expected])
        #expect(savedEntryCount.value == 1)
    }

    @Test func capturingAPhotoForAnExistingCatAppendsASighting() async {
        let existing = Cat(id: .mock(9), name: "Cleo")

        let store = TestStore(initialState: AppFeature.State(cats: [existing])) {
            AppFeature()
        }
        store.dependencies.uuid = .incrementing
        store.dependencies.date = .constant(fixedDate)
        store.dependencies.catStore.saveImage = { _ in "photo.jpg" }
        store.dependencies.catStore.save = { _, _ in }
        store.dependencies.catStore.saveEntryCount = { _ in }

        await store.send(.imageCaptured(Data([1]), matchThreshold: 0.70)) {
            $0.capture = CaptureFeature.State(imageData: Data([1]), cats: [existing], catalogueKind: .cats, matchThreshold: 0.70)
        }

        let request = CaptureFeature.AddSightingRequest(
            imageData: Data([1]),
            coordinate: nil,
            notes: "",
            catFeaturePrintData: nil,
            featurePrintData: nil,
            catalogueKind: .cats,
            target: .existing(existing.id)
        )

        var expected = existing
        expected.sightings.append(
            Sighting(id: .mock(0), date: fixedDate, photoFileName: "photo.jpg")
        )

        await store.send(.capture(.presented(.delegate(.addSighting(request))))) {
            $0.capture = nil
            $0.freeEntriesUsed = 1
        }
        await store.receive(\.catsLoaded) {
            $0.cats = [expected]
        }
    }

    @Test func freeUserAtTheEntryLimitSeesPaywallInsteadOfCapture() async {
        var initial = AppFeature.State()
        initial.freeEntriesUsed = AppFeature.freeEntryLimit

        let store = TestStore(initialState: initial) {
            AppFeature()
        }

        await store.send(.imageCaptured(Data([1]), matchThreshold: 0.70)) {
            $0.pendingCapture = AppFeature.State.PendingCapture(imageData: Data([1]), matchThreshold: 0.70)
            $0.presentingPaywall = true
        }
    }

    @Test func premiumUserAtTheEntryLimitCanStillCapture() async {
        var initial = AppFeature.State()
        initial.freeEntriesUsed = AppFeature.freeEntryLimit

        let store = TestStore(initialState: initial) {
            AppFeature()
        }

        await store.send(.entitlementUpdated(true)) { $0.isPremium = true }
        await store.send(.imageCaptured(Data([1]), matchThreshold: 0.70)) {
            $0.capture = CaptureFeature.State(imageData: Data([1]), cats: [], catalogueKind: .cats, matchThreshold: 0.70)
        }
    }

    @Test func purchasingUnlocksAndReplaysTheHeldCapture() async {
        var initial = AppFeature.State()
        initial.freeEntriesUsed = AppFeature.freeEntryLimit

        let store = TestStore(initialState: initial) {
            AppFeature()
        }

        await store.send(.imageCaptured(Data([7]), matchThreshold: 0.70)) {
            $0.pendingCapture = AppFeature.State.PendingCapture(imageData: Data([7]), matchThreshold: 0.70)
            $0.presentingPaywall = true
        }
        await store.send(.entitlementUpdated(true)) {
            $0.isPremium = true
            $0.presentingPaywall = false
            $0.pendingCapture = nil
            $0.capture = CaptureFeature.State(imageData: Data([7]), cats: [], catalogueKind: .cats, matchThreshold: 0.70)
        }
    }
}
