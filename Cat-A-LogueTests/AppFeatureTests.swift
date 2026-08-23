import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

@MainActor
struct AppFeatureTests {
    private let fixedDate = Date(timeIntervalSince1970: 1_000)

    @Test func loadsCatsOnTask() async {
        let stored = Cat(id: .mock(5), name: "Simba")

        let state = await AppFeatureTestSupport.loadCatsOnTask(stored: [stored])

        #expect(state.isLoading == false)
        #expect(state.cats == [stored])
        #expect(state.freeEntriesUsed == 0)
    }

    @Test func hydratesFreeEntriesUsedOnTask() async {
        let state = await AppFeatureTestSupport.loadCatsOnTask(stored: [], entryCount: 4)

        #expect(state.isLoading == false)
        #expect(state.cats.isEmpty)
        #expect(state.freeEntriesUsed == 4)
    }

    @Test func capturingAPhotoForANewCatInsertsAndPersistsIt() async {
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

        let result = await AppFeatureTestSupport.addNewCatSighting(
            request: request,
            fixedDate: fixedDate
        )

        #expect(result.state.capture == nil)
        #expect(result.state.freeEntriesUsed == 1)
        #expect(result.state.cats == [expected])
        #expect(result.savedCats == [expected])
        #expect(result.savedEntryCount == 1)
    }

    @Test func capturingAPhotoForAnExistingCatAppendsASighting() async {
        let existing = Cat(id: .mock(9), name: "Cleo")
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

        let state = await AppFeatureTestSupport.addExistingCatSighting(
            existing: existing,
            request: request,
            fixedDate: fixedDate
        )

        #expect(state.capture == nil)
        #expect(state.freeEntriesUsed == 1)
        #expect(state.cats == [expected])
    }

    @Test func freeUserAtTheEntryLimitSeesPaywallInsteadOfCapture() {
        let state = AppFeatureTestSupport.imageCaptureAtEntryLimit(isPremium: false)

        #expect(state.pendingCapture == AppFeature.State.PendingCapture(imageData: Data([1]), matchThreshold: 0.70))
        #expect(state.presentingPaywall)
        #expect(state.capture == nil)
    }

    @Test func premiumUserAtTheEntryLimitCanStillCapture() {
        let state = AppFeatureTestSupport.imageCaptureAtEntryLimit(isPremium: true)

        #expect(state.isPremium)
        #expect(state.pendingCapture == nil)
        #expect(state.presentingPaywall == false)
        #expect(state.capture == CaptureFeature.State(imageData: Data([1]), cats: [], catalogueKind: .cats, matchThreshold: 0.70))
    }

    @Test func purchasingUnlocksAndReplaysTheHeldCapture() {
        let state = AppFeatureTestSupport.purchasingUnlocksHeldCapture()

        #expect(state.isPremium)
        #expect(state.presentingPaywall == false)
        #expect(state.pendingCapture == nil)
        #expect(state.capture == CaptureFeature.State(imageData: Data([7]), cats: [], catalogueKind: .cats, matchThreshold: 0.70))
    }
}
