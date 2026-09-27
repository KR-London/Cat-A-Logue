#if DEBUG
import ComposableArchitecture
import Foundation

@MainActor
enum AppFeatureTestSupport {
    struct CaptureResult: Equatable {
        var state: AppFeature.State
        var savedAnimals: [Animal]
        var savedEntryCount: Int?
    }

    static func loadAnimalsOnTask(stored: [Animal], entryCount: Int = 0) async -> AppFeature.State {
        await withDependencies {
            $0.animalStore.load = { _ in stored }
            $0.animalStore.loadEntryCount = { entryCount }
            $0.purchases.premiumUpdates = { finishedPremiumUpdates() }
        } operation: {
            let store = Store(initialState: AppFeature.State()) {
                AppFeature()
            }
            await store.send(.task(.cats)).finish()
            return store.state
        }
    }

    static func addNewAnimalSighting(
        request: CaptureFeature.AddSightingRequest,
        fixedDate: Date
    ) async -> CaptureResult {
        let savedAnimals = LockIsolated<[Animal]>([])
        let savedEntryCount = LockIsolated<Int?>(nil)

        return await withDependencies {
            $0.uuid = .incrementing
            $0.date = .constant(fixedDate)
            $0.animalStore.saveImage = { _ in "photo.jpg" }
            $0.animalStore.save = { animals, _ in savedAnimals.setValue(animals) }
            $0.animalStore.saveEntryCount = { count in savedEntryCount.setValue(count) }
        } operation: {
            let store = Store(initialState: AppFeature.State()) {
                AppFeature()
            }
            store.send(.imageCaptured(request.imageData, matchThreshold: 0.70))
            await store.send(.capture(.presented(.delegate(.addSighting(request))))).finish()
            return CaptureResult(
                state: store.state,
                savedAnimals: savedAnimals.value,
                savedEntryCount: savedEntryCount.value
            )
        }
    }

    static func addExistingAnimalSighting(
        existing: Animal,
        request: CaptureFeature.AddSightingRequest,
        fixedDate: Date
    ) async -> AppFeature.State {
        await withDependencies {
            $0.uuid = .incrementing
            $0.date = .constant(fixedDate)
            $0.animalStore.saveImage = { _ in "photo.jpg" }
            $0.animalStore.save = { _, _ in }
            $0.animalStore.saveEntryCount = { _ in }
        } operation: {
            let store = Store(initialState: AppFeature.State(animals: [existing])) {
                AppFeature()
            }
            store.send(.imageCaptured(request.imageData, matchThreshold: 0.70))
            await store.send(.capture(.presented(.delegate(.addSighting(request))))).finish()
            return store.state
        }
    }

    static func imageCaptureAtEntryLimit(isPremium: Bool) -> AppFeature.State {
        var initial = AppFeature.State()
        initial.freeEntriesUsed = AppFeature.freeEntryLimit
        let store = Store(initialState: initial) {
            AppFeature()
        }
        if isPremium {
            store.send(.entitlementUpdated(true))
        }
        store.send(.imageCaptured(Data([1]), matchThreshold: 0.70))
        return store.state
    }

    static func purchasingUnlocksHeldCapture() -> AppFeature.State {
        var initial = AppFeature.State()
        initial.freeEntriesUsed = AppFeature.freeEntryLimit
        let store = Store(initialState: initial) {
            AppFeature()
        }
        store.send(.imageCaptured(Data([7]), matchThreshold: 0.70))
        store.send(.entitlementUpdated(true))
        return store.state
    }

    /// Captures a sighting for `existingAnimal` (already holding some sightings, so this capture
    /// can cross a milestone threshold) as either a premium or free user.
    static func captureCrossingMilestone(
        existingAnimal: Animal,
        request: CaptureFeature.AddSightingRequest,
        fixedDate: Date,
        isPremium: Bool
    ) async -> AppFeature.State {
        await withDependencies {
            $0.uuid = .incrementing
            $0.date = .constant(fixedDate)
            $0.animalStore.saveImage = { _ in "photo.jpg" }
            $0.animalStore.save = { _, _ in }
            $0.animalStore.saveEntryCount = { _ in }
            $0.animalStore.saveMilestoneProgress = { _ in }
        } operation: {
            var initial = AppFeature.State(animals: [existingAnimal])
            initial.isPremium = isPremium
            let store = Store(initialState: initial) {
                AppFeature()
            }
            store.send(.imageCaptured(request.imageData, matchThreshold: 0.70))
            await store.send(.capture(.presented(.delegate(.addSighting(request))))).finish()
            return store.state
        }
    }

    /// A free user reaches the first milestone (sees the teaser, holds a pending celebration),
    /// then purchases Plus — the held celebration should replay as the full gallery.
    static func purchaseAfterMilestoneTeaserPresentsGallery(
        existingAnimal: Animal,
        request: CaptureFeature.AddSightingRequest,
        fixedDate: Date
    ) async -> AppFeature.State {
        await withDependencies {
            $0.uuid = .incrementing
            $0.date = .constant(fixedDate)
            $0.animalStore.saveImage = { _ in "photo.jpg" }
            $0.animalStore.save = { _, _ in }
            $0.animalStore.saveEntryCount = { _ in }
            $0.animalStore.saveMilestoneProgress = { _ in }
        } operation: {
            let store = Store(initialState: AppFeature.State(animals: [existingAnimal])) {
                AppFeature()
            }
            store.send(.imageCaptured(request.imageData, matchThreshold: 0.70))
            await store.send(.capture(.presented(.delegate(.addSighting(request))))).finish()
            await store.send(.entitlementUpdated(true)).finish()
            return store.state
        }
    }
}

private func finishedPremiumUpdates() -> AsyncStream<Bool> {
    AsyncStream { continuation in
        continuation.finish()
    }
}
#endif
