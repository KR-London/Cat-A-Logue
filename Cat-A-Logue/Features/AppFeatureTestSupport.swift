#if DEBUG
import ComposableArchitecture
import Foundation

@MainActor
enum AppFeatureTestSupport {
    struct CaptureResult: Equatable {
        var state: AppFeature.State
        var savedCats: [Cat]
        var savedEntryCount: Int?
    }

    static func loadCatsOnTask(stored: [Cat], entryCount: Int = 0) async -> AppFeature.State {
        await withDependencies {
            $0.catStore.load = { _ in stored }
            $0.catStore.loadEntryCount = { entryCount }
            $0.purchases.premiumUpdates = { finishedPremiumUpdates() }
        } operation: {
            let store = Store(initialState: AppFeature.State()) {
                AppFeature()
            }
            await store.send(.task(.cats)).finish()
            return store.state
        }
    }

    static func addNewCatSighting(
        request: CaptureFeature.AddSightingRequest,
        fixedDate: Date
    ) async -> CaptureResult {
        let savedCats = LockIsolated<[Cat]>([])
        let savedEntryCount = LockIsolated<Int?>(nil)

        return await withDependencies {
            $0.uuid = .incrementing
            $0.date = .constant(fixedDate)
            $0.catStore.saveImage = { _ in "photo.jpg" }
            $0.catStore.save = { cats, _ in savedCats.setValue(cats) }
            $0.catStore.saveEntryCount = { count in savedEntryCount.setValue(count) }
        } operation: {
            let store = Store(initialState: AppFeature.State()) {
                AppFeature()
            }
            store.send(.imageCaptured(request.imageData, matchThreshold: 0.70))
            await store.send(.capture(.presented(.delegate(.addSighting(request))))).finish()
            return CaptureResult(
                state: store.state,
                savedCats: savedCats.value,
                savedEntryCount: savedEntryCount.value
            )
        }
    }

    static func addExistingCatSighting(
        existing: Cat,
        request: CaptureFeature.AddSightingRequest,
        fixedDate: Date
    ) async -> AppFeature.State {
        await withDependencies {
            $0.uuid = .incrementing
            $0.date = .constant(fixedDate)
            $0.catStore.saveImage = { _ in "photo.jpg" }
            $0.catStore.save = { _, _ in }
            $0.catStore.saveEntryCount = { _ in }
        } operation: {
            let store = Store(initialState: AppFeature.State(cats: [existing])) {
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
}

private func finishedPremiumUpdates() -> AsyncStream<Bool> {
    AsyncStream { continuation in
        continuation.finish()
    }
}
#endif
