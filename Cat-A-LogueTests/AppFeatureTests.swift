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

    /// An animal with 9 existing sightings, so one more capture crosses the first (10) milestone.
    private var animalWithNineSightings: Animal {
        Animal(
            id: .mock(20),
            name: "Milo",
            sightings: IdentifiedArray(
                uniqueElements: (0..<9).map { index in
                    Sighting(
                        id: .mock(30 + index),
                        date: Date(timeIntervalSince1970: Double(index)),
                        photoFileName: "existing\(index).jpg"
                    )
                }
            )
        )
    }

    private func milestoneCaptureRequest(target: Animal.ID) -> CaptureFeature.AddSightingRequest {
        CaptureFeature.AddSightingRequest(
            imageData: Data([1]),
            coordinate: nil,
            notes: "",
            animalFeaturePrintData: nil,
            featurePrintData: nil,
            catalogueKind: .cats,
            target: .existing(target)
        )
    }

    @Test func premiumCaptureCrossingAMilestonePresentsTheGallery() async {
        let animal = animalWithNineSightings
        let state = await AppFeatureTestSupport.captureCrossingMilestone(
            existingAnimal: animal,
            request: milestoneCaptureRequest(target: animal.id),
            fixedDate: fixedDate,
            isPremium: true
        )

        #expect(state.milestoneGallery?.catalogueKind == .cats)
        #expect(state.milestoneGallery?.milestone == 10)
        // The animal already had 9 sightings, so the true live count (shown in the copy) is 10,
        // even though "10" also happens to be the threshold that triggered this ceremony.
        #expect(state.milestoneGallery?.count == 10)
        #expect(state.milestoneGallery?.exhibits.map(\.name) == ["Milo"])
        #expect(state.milestoneGallery?.exhibits.first?.photoFileNames.count == 10)
        #expect(state.presentingMilestoneTeaser == nil)
        #expect(state.milestoneProgress["cats"] == 10)
    }

    /// A catalogue that already held more sightings than the next threshold before this capture
    /// (e.g. pre-existing photos from before this feature shipped) should still show the copy's
    /// true, live count — not the (lower) threshold number that happened to trigger the ceremony.
    @Test func celebrationCopyShowsTheTrueCountEvenWhenItExceedsTheThreshold() async {
        var animal = animalWithNineSightings
        let extraSightings = (9..<12).map { index in
            Sighting(
                id: .mock(30 + index),
                date: Date(timeIntervalSince1970: Double(index)),
                photoFileName: "existing\(index).jpg"
            )
        }
        animal.sightings.append(contentsOf: extraSightings)

        let state = await AppFeatureTestSupport.captureCrossingMilestone(
            existingAnimal: animal,
            request: milestoneCaptureRequest(target: animal.id),
            fixedDate: fixedDate,
            isPremium: true
        )

        #expect(state.milestoneGallery?.milestone == 10)
        #expect(state.milestoneGallery?.count == 13)
    }

    @Test func freeCaptureCrossingTheFirstMilestoneShowsTheTeaser() async {
        let animal = animalWithNineSightings
        let state = await AppFeatureTestSupport.captureCrossingMilestone(
            existingAnimal: animal,
            request: milestoneCaptureRequest(target: animal.id),
            fixedDate: fixedDate,
            isPremium: false
        )

        #expect(state.presentingMilestoneTeaser?.catalogueKind == .cats)
        #expect(state.presentingMilestoneTeaser?.count == 10)
        #expect(state.pendingMilestoneCelebration == AppFeature.State.PendingMilestoneCelebration(catalogueKind: .cats, milestone: 10))
        #expect(state.milestoneGallery == nil)
        #expect(state.milestoneProgress["cats"] == 10)
    }

    @Test func purchasingAfterTheTeaserReplaysTheFullGallery() async {
        let animal = animalWithNineSightings
        let state = await AppFeatureTestSupport.purchaseAfterMilestoneTeaserPresentsGallery(
            existingAnimal: animal,
            request: milestoneCaptureRequest(target: animal.id),
            fixedDate: fixedDate
        )

        #expect(state.isPremium)
        #expect(state.presentingMilestoneTeaser == nil)
        #expect(state.pendingMilestoneCelebration == nil)
        #expect(state.milestoneGallery?.catalogueKind == .cats)
        #expect(state.milestoneGallery?.milestone == 10)
        #expect(state.milestoneGallery?.count == 10)
    }
}
