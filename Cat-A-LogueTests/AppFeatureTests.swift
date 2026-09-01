import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

@MainActor
struct AppFeatureTests {
    private let fixedDate = Date(timeIntervalSince1970: 1_000)

    @Test func loadsAnimalsOnTask() async {
        let stored = Animal(id: .mock(5), name: "Simba")

        let state = await AppFeatureTestSupport.loadAnimalsOnTask(stored: [stored])

        #expect(state.isLoading == false)
        #expect(state.animals == [stored])
        #expect(state.freeEntriesUsed == 0)
    }

    @Test func hydratesFreeEntriesUsedOnTask() async {
        let state = await AppFeatureTestSupport.loadAnimalsOnTask(stored: [], entryCount: 4)

        #expect(state.isLoading == false)
        #expect(state.animals.isEmpty)
        #expect(state.freeEntriesUsed == 4)
    }

    @Test func capturingAPhotoForANewAnimalInsertsAndPersistsIt() async {
        let request = CaptureFeature.AddSightingRequest(
            imageData: Data([1]),
            coordinate: nil,
            notes: "Sat on the garden wall",
            animalFeaturePrintData: nil,
            featurePrintData: nil,
            catalogueKind: .cats,
            target: .newAnimal(name: "Milo", breed: "Tabby", stats: AnimalStats())
        )

        let expected = Animal(
            id: .mock(1),
            name: "Milo",
            breed: "Tabby",
            stats: AnimalStats(),
            sightings: [
                Sighting(
                    id: .mock(0),
                    date: fixedDate,
                    photoFileName: "photo.jpg",
                    notes: "Sat on the garden wall"
                )
            ]
        )

        let result = await AppFeatureTestSupport.addNewAnimalSighting(
            request: request,
            fixedDate: fixedDate
        )

        #expect(result.state.capture == nil)
        #expect(result.state.freeEntriesUsed == 1)
        #expect(result.state.animals == [expected])
        #expect(result.savedAnimals == [expected])
        #expect(result.savedEntryCount == 1)
    }

    @Test func capturingAPhotoForAnExistingAnimalAppendsASighting() async {
        let existing = Animal(id: .mock(9), name: "Cleo")
        let request = CaptureFeature.AddSightingRequest(
            imageData: Data([1]),
            coordinate: nil,
            notes: "",
            animalFeaturePrintData: nil,
            featurePrintData: nil,
            catalogueKind: .cats,
            target: .existing(existing.id)
        )

        var expected = existing
        expected.sightings.append(
            Sighting(id: .mock(0), date: fixedDate, photoFileName: "photo.jpg")
        )

        let state = await AppFeatureTestSupport.addExistingAnimalSighting(
            existing: existing,
            request: request,
            fixedDate: fixedDate
        )

        #expect(state.capture == nil)
        #expect(state.freeEntriesUsed == 1)
        #expect(state.animals == [expected])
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
        #expect(state.capture == CaptureFeature.State(imageData: Data([1]), animals: [], catalogueKind: .cats, matchThreshold: 0.70))
    }

    @Test func purchasingUnlocksAndReplaysTheHeldCapture() {
        let state = AppFeatureTestSupport.purchasingUnlocksHeldCapture()

        #expect(state.isPremium)
        #expect(state.presentingPaywall == false)
        #expect(state.pendingCapture == nil)
        #expect(state.capture == CaptureFeature.State(imageData: Data([7]), animals: [], catalogueKind: .cats, matchThreshold: 0.70))
    }
}
