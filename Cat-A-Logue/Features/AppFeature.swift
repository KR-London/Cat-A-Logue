import ComposableArchitecture
import Foundation

/// Root feature: owns the selected catalogue, loads/persists it, presents the capture flow, and
/// drives navigation to per-item detail screens.
@Reducer
struct AppFeature {
    /// Destinations reachable from the navigation stack.
    @Reducer
    enum Path {
        case detail(CatDetailFeature)
    }

    /// Free users may record this many sightings before the paywall gates further captures. Beyond
    /// it, unlocking "Cat-A-Logue Plus" (a one-time £0.99 purchase) removes the cap. See ``Plus``.
    static let freeEntryLimit = 12

    @ObservableState
    struct State: Equatable {
        var selectedCatalogueKind: CatalogueKind = .cats
        var cats: IdentifiedArrayOf<Cat> = []
        var isLoading = false
        /// Whether the "Cat-A-Logue Plus" entitlement is active (source of truth: RevenueCat).
        var isPremium = false
        var presentingPaywall = false
        /// A capture held back while the paywall is shown, replayed after a successful purchase.
        var pendingCapture: PendingCapture?
        /// Lifetime count of entries a free user has created, gating the paywall. Hydrated from
        /// ``CatStoreClient`` at launch and written through on every new entry, so the limit
        /// survives relaunches.
        var freeEntriesUsed = 0
        var path = StackState<Path.State>()
        @Presents var capture: CaptureFeature.State?

        struct PendingCapture: Equatable {
            var imageData: Data
            var matchThreshold: Double
        }
    }

    enum Action {
        case task(CatalogueKind)
        case catalogueSelected(CatalogueKind)
        case catsLoaded(CatalogueKind, [Cat])
        /// The free-entry usage count hydrated from disk at launch.
        case freeEntriesUsedLoaded(Int)
        /// Sent by the view once a photo has been captured or picked.
        case imageCaptured(Data, matchThreshold: Double)
        /// Sent when the user confirms deletion of a catalogue entry.
        case deleteCat(Cat.ID)
        case capture(PresentationAction<CaptureFeature.Action>)
        case path(StackActionOf<Path>)
        /// Latest entitlement state from RevenueCat.
        case entitlementUpdated(Bool)
        /// Paywall sheet presentation toggled (e.g. user swiped it away).
        case paywallPresentationChanged(Bool)
        case restorePurchasesTapped
    }

    private enum CancelID { case premiumUpdates }

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .task(kind):
                @Dependency(\.purchases) var purchases
                @Dependency(\.catStore) var catStore
                // Observe entitlement changes for the app's lifetime. RevenueCat's stream emits the
                // current value immediately, so this also does the initial hydration.
                return .merge(
                    .concatenate(
                        loadCatalogue(kind, state: &state),
                        .run { send in
                            let count = (try? catStore.loadEntryCount()) ?? 0
                            await send(.freeEntriesUsedLoaded(count))
                        }
                    ),
                    .run { send in
                        for await isPremium in purchases.premiumUpdates() {
                            await send(.entitlementUpdated(isPremium))
                        }
                    }
                    .cancellable(id: CancelID.premiumUpdates, cancelInFlight: true)
                )

            case let .catalogueSelected(kind):
                guard kind != state.selectedCatalogueKind else { return .none }
                state.path.removeAll()
                state.capture = nil
                return loadCatalogue(kind, state: &state)

            case let .freeEntriesUsedLoaded(count):
                state.freeEntriesUsed = count
                return .none

            case let .catsLoaded(kind, cats):
                guard kind == state.selectedCatalogueKind else { return .none }
                state.isLoading = false
                state.cats = IdentifiedArray(uniqueElements: cats)
                return .none

            case let .imageCaptured(data, matchThreshold):
                // Gate: free users past the entry limit see the paywall instead of the capture
                // sheet. The capture is stashed and replayed if they purchase.
                if !state.isPremium, state.freeEntriesUsed >= Self.freeEntryLimit {
                    state.pendingCapture = State.PendingCapture(imageData: data, matchThreshold: matchThreshold)
                    state.presentingPaywall = true
                    return .none
                }
                state.capture = CaptureFeature.State(
                    imageData: data,
                    cats: state.cats,
                    catalogueKind: state.selectedCatalogueKind,
                    matchThreshold: matchThreshold
                )
                return .none

            case let .deleteCat(id):
                @Dependency(\.catStore) var catStore
                let kind = state.selectedCatalogueKind
                state.cats.remove(id: id)
                let cats = state.cats
                return .run { _ in try catStore.save(Array(cats), kind) }

            case let .capture(.presented(.delegate(.addSighting(request)))):
                @Dependency(\.catStore) var catStore
                @Dependency(\.uuid) var uuid
                @Dependency(\.date.now) var now
                state.capture = nil
                // Count every saved entry so the free limit is enforced across relaunches.
                state.freeEntriesUsed += 1
                let freeEntriesUsed = state.freeEntriesUsed
                let isCurrentCatalogue = request.catalogueKind == state.selectedCatalogueKind
                state.selectedCatalogueKind = request.catalogueKind
                state.path.removeAll()
                let currentCats = state.cats
                return .run { send in
                    let sourceCats = isCurrentCatalogue
                        ? currentCats
                        : IdentifiedArray(uniqueElements: (try? catStore.load(request.catalogueKind)) ?? [])
                    let updated = try applySighting(
                        request, to: sourceCats, catStore: catStore, uuid: uuid, now: now
                    )
                    try catStore.saveEntryCount(freeEntriesUsed)
                    await send(.catsLoaded(request.catalogueKind, Array(updated)))
                }

            case .capture:
                return .none

            case let .entitlementUpdated(isPremium):
                state.isPremium = isPremium
                guard isPremium else { return .none }
                // Purchase (or restore) succeeded: dismiss the paywall and resume any held capture.
                state.presentingPaywall = false
                if let pending = state.pendingCapture {
                    state.pendingCapture = nil
                    state.capture = CaptureFeature.State(
                        imageData: pending.imageData,
                        cats: state.cats,
                        catalogueKind: state.selectedCatalogueKind,
                        matchThreshold: pending.matchThreshold
                    )
                }
                return .none

            case let .paywallPresentationChanged(isPresented):
                state.presentingPaywall = isPresented
                // Dismissing the paywall without purchasing abandons the held capture.
                if !isPresented {
                    state.pendingCapture = nil
                }
                return .none

            case .restorePurchasesTapped:
                @Dependency(\.purchases) var purchases
                return .run { send in
                    let active = (try? await purchases.restore()) ?? false
                    await send(.entitlementUpdated(active))
                }

            case let .path(.element(id: _, action: .detail(.delegate(.catUpdated(cat))))):
                @Dependency(\.catStore) var catStore
                let kind = state.selectedCatalogueKind
                state.cats[id: cat.id] = cat
                let cats = state.cats
                return .run { _ in try catStore.save(Array(cats), kind) }

            case .path:
                return .none
            }
        }
        .ifLet(\.$capture, action: \.capture) {
            CaptureFeature()
        }
        .forEach(\.path, action: \.path)
    }

    private func loadCatalogue(_ kind: CatalogueKind, state: inout State) -> Effect<Action> {
        @Dependency(\.catStore) var catStore
        state.selectedCatalogueKind = kind
        state.isLoading = true
        return .run { send in
            let cats = (try? catStore.load(kind)) ?? []
            await send(.catsLoaded(kind, cats))
        }
    }
}

extension AppFeature.Path.State: Equatable {}

/// Writes the captured image, builds the sighting, attaches it to the target item (existing or new),
/// persists the whole catalogue, and returns the updated catalogue.
private func applySighting(
    _ request: CaptureFeature.AddSightingRequest,
    to cats: IdentifiedArrayOf<Cat>,
    catStore: CatStoreClient,
    uuid: UUIDGenerator,
    now: Date
) throws -> IdentifiedArrayOf<Cat> {
    let fileName = try catStore.saveImage(request.imageData)
    let sighting = Sighting(
        id: uuid(),
        date: now,
        photoFileName: fileName,
        coordinate: request.coordinate,
        placeName: request.placeName,
        notes: request.notes,
        catFeaturePrintData: request.catFeaturePrintData,
        featurePrintData: request.featurePrintData
    )

    var updated = cats
    switch request.target {
    case let .existing(id):
        updated[id: id]?.sightings.append(sighting)
    case let .newCat(name, breed, stats):
        var cat = Cat(id: uuid(), name: name, breed: breed, stats: stats)
        cat.sightings.append(sighting)
        updated.append(cat)
    }

    try catStore.save(Array(updated), request.catalogueKind)
    return updated
}
