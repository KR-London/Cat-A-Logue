import ComposableArchitecture
import Foundation

/// Root feature: owns the selected catalogue, loads/persists it, presents the capture flow, and
/// drives navigation to per-item detail screens.
@Reducer
struct AppFeature {
    /// Destinations reachable from the navigation stack.
    @Reducer
    enum Path {
        case detail(AnimalDetailFeature)
    }

    /// Free users may record this many sightings before the paywall gates further captures. Beyond
    /// it, unlocking "Cat-A-Logue Plus" (a one-time £0.99 purchase) removes the cap. See ``Plus``.
    static let freeEntryLimit = 12

    @ObservableState
    struct State: Equatable {
        var selectedCatalogueKind: CatalogueKind = .cats
        var animals: IdentifiedArrayOf<Animal> = []
        var isLoading = false
        /// Whether the "Cat-A-Logue Plus" entitlement is active (source of truth: RevenueCat).
        var isPremium = false
        var presentingPaywall = false
        /// A capture held back while the paywall is shown, replayed after a successful purchase.
        var pendingCapture: PendingCapture?
        /// Lifetime count of entries a free user has created, gating the paywall. Hydrated from
        /// ``AnimalStoreClient`` at launch and written through on every new entry, so the limit
        /// survives relaunches.
        var freeEntriesUsed = 0
        /// Highest milestone threshold acknowledged (celebrated or teased) per catalogue, keyed
        /// by ``CatalogueKind/rawValue``. Hydrated from ``AnimalStoreClient`` at launch.
        var milestoneProgress: [String: Int] = [:]
        /// A locked preview shown to a free user who reaches the first milestone (10 sightings in
        /// a catalogue), nudging them toward the paywall.
        var presentingMilestoneTeaser: MilestoneTeaser?
        /// A milestone celebration held back while the paywall is shown, replayed after a
        /// successful purchase — the milestone-gallery counterpart to ``PendingCapture``.
        var pendingMilestoneCelebration: PendingMilestoneCelebration?
        var path = StackState<Path.State>()
        @Presents var capture: CaptureFeature.State?
        @Presents var milestoneGallery: MilestoneGalleryFeature.State?

        struct PendingCapture: Equatable {
            var imageData: Data
            var matchThreshold: Double
        }

        struct PendingMilestoneCelebration: Equatable {
            var catalogueKind: CatalogueKind
            var milestone: Int
        }

        struct MilestoneTeaser: Equatable, Identifiable {
            let id = UUID()
            var catalogueKind: CatalogueKind
            /// The catalogue's true live sighting count, shown in the teaser's copy — not the
            /// (possibly lower) milestone threshold that triggered it.
            var count: Int
            var photoFileNames: [String]
        }
    }

    enum Action {
        case task(CatalogueKind)
        case catalogueSelected(CatalogueKind)
        case catsLoaded(CatalogueKind, [Animal])
        /// The free-entry usage count hydrated from disk at launch.
        case freeEntriesUsedLoaded(Int)
        /// The per-catalogue milestone progress hydrated from disk at launch.
        case milestoneProgressLoaded([String: Int])
        /// Sent by the view once a photo has been captured or picked.
        case imageCaptured(Data, matchThreshold: Double)
        /// Sent after a sighting is saved, with the updated catalogue, so a newly reached
        /// milestone can be detected and celebrated.
        case milestoneCheck(CatalogueKind, IdentifiedArrayOf<Animal>)
        /// The user tapped "Unlock" on the milestone teaser.
        case milestoneTeaserUnlockTapped
        /// The milestone teaser was dismissed without unlocking.
        case milestoneTeaserDismissed
        /// Sent when the user confirms deletion of a catalogue entry.
        case deleteAnimal(Animal.ID)
        case capture(PresentationAction<CaptureFeature.Action>)
        case milestoneGallery(PresentationAction<MilestoneGalleryFeature.Action>)
        /// Presents the milestone gallery once its catalogue snapshot has been (re)loaded after a
        /// purchase — see ``Action/entitlementUpdated(_:)``.
        case milestoneGalleryPresented(MilestoneGalleryFeature.State)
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
                @Dependency(\.animalStore) var animalStore
                // Observe entitlement changes for the app's lifetime. RevenueCat's stream emits the
                // current value immediately, so this also does the initial hydration.
                return .merge(
                    .concatenate(
                        loadCatalogue(kind, state: &state),
                        .run { send in
                            let count = (try? animalStore.loadEntryCount()) ?? 0
                            await send(.freeEntriesUsedLoaded(count))
                        }
                    ),
                    .run { send in
                        let progress = (try? animalStore.loadMilestoneProgress()) ?? [:]
                        await send(.milestoneProgressLoaded(progress))
                    },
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

            case let .milestoneProgressLoaded(progress):
                state.milestoneProgress = progress
                return .none

            case let .catsLoaded(kind, animals):
                guard kind == state.selectedCatalogueKind else { return .none }
                state.isLoading = false
                state.animals = IdentifiedArray(uniqueElements: animals)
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
                    animals: state.animals,
                    catalogueKind: state.selectedCatalogueKind,
                    matchThreshold: matchThreshold
                )
                return .none

            case let .deleteAnimal(id):
                @Dependency(\.animalStore) var animalStore
                let kind = state.selectedCatalogueKind
                state.animals.remove(id: id)
                let animals = state.animals
                return .run { _ in try animalStore.save(Array(animals), kind) }

            case let .capture(.presented(.delegate(.addSighting(request)))):
                @Dependency(\.animalStore) var animalStore
                @Dependency(\.uuid) var uuid
                @Dependency(\.date.now) var now
                state.capture = nil
                // Count every saved entry so the free limit is enforced across relaunches.
                state.freeEntriesUsed += 1
                let freeEntriesUsed = state.freeEntriesUsed
                let isCurrentCatalogue = request.catalogueKind == state.selectedCatalogueKind
                state.selectedCatalogueKind = request.catalogueKind
                state.path.removeAll()
                let currentAnimals = state.animals
                return .run { send in
                    let sourceAnimals = isCurrentCatalogue
                        ? currentAnimals
                        : IdentifiedArray(uniqueElements: (try? animalStore.load(request.catalogueKind)) ?? [])
                    let updated = try applySighting(
                        request, to: sourceAnimals, animalStore: animalStore, uuid: uuid, now: now
                    )
                    try animalStore.saveEntryCount(freeEntriesUsed)
                    await send(.catsLoaded(request.catalogueKind, Array(updated)))
                    await send(.milestoneCheck(request.catalogueKind, updated))
                }

            case .capture:
                return .none

            case let .milestoneCheck(kind, animals):
                @Dependency(\.animalStore) var animalStore
                let count = animals.reduce(0) { $0 + $1.sightingCount }
                let acknowledged = state.milestoneProgress[kind.rawValue] ?? 0
                guard let milestone = Milestone.highestCrossed(count: count, since: acknowledged) else {
                    return .none
                }
                state.milestoneProgress[kind.rawValue] = milestone
                let progress = state.milestoneProgress
                let exhibits = buildMilestoneExhibits(from: animals)

                if state.isPremium {
                    state.milestoneGallery = MilestoneGalleryFeature.State(
                        catalogueKind: kind,
                        milestone: milestone,
                        exhibits: exhibits
                    )
                } else if milestone == Milestone.first {
                    // The 12-entry free cap means 10 is the only threshold a free user can reach.
                    state.presentingMilestoneTeaser = State.MilestoneTeaser(
                        catalogueKind: kind,
                        count: count,
                        photoFileNames: Array(exhibits.flatMap(\.photoFileNames).suffix(4))
                    )
                    state.pendingMilestoneCelebration = State.PendingMilestoneCelebration(
                        catalogueKind: kind,
                        milestone: milestone
                    )
                }
                return .run { _ in try animalStore.saveMilestoneProgress(progress) }

            case .milestoneTeaserUnlockTapped:
                state.presentingMilestoneTeaser = nil
                state.presentingPaywall = true
                return .none

            case .milestoneTeaserDismissed:
                state.presentingMilestoneTeaser = nil
                return .none

            case let .entitlementUpdated(isPremium):
                state.isPremium = isPremium
                guard isPremium else { return .none }
                // Purchase (or restore) succeeded: dismiss the paywall and resume any held capture
                // or milestone celebration.
                state.presentingPaywall = false

                if let pendingMilestone = state.pendingMilestoneCelebration {
                    @Dependency(\.animalStore) var animalStore
                    state.pendingMilestoneCelebration = nil
                    let kind = pendingMilestone.catalogueKind
                    let milestone = pendingMilestone.milestone
                    let isCurrentCatalogue = kind == state.selectedCatalogueKind
                    let currentAnimals = state.animals
                    // The milestone gallery takes the fullScreenCover; defer reopening a held
                    // capture sheet until it's dismissed (see `.milestoneGallery(.dismiss)`) so
                    // the two presentations don't stack.
                    return .run { send in
                        let animals = isCurrentCatalogue
                            ? currentAnimals
                            : IdentifiedArray(uniqueElements: (try? animalStore.load(kind)) ?? [])
                        await send(.milestoneGalleryPresented(
                            MilestoneGalleryFeature.State(
                                catalogueKind: kind,
                                milestone: milestone,
                                exhibits: buildMilestoneExhibits(from: animals)
                            )
                        ))
                    }
                }

                if let pending = state.pendingCapture {
                    state.pendingCapture = nil
                    state.capture = CaptureFeature.State(
                        imageData: pending.imageData,
                        animals: state.animals,
                        catalogueKind: state.selectedCatalogueKind,
                        matchThreshold: pending.matchThreshold
                    )
                }
                return .none

            case let .milestoneGalleryPresented(galleryState):
                state.milestoneGallery = galleryState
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

            case let .path(.element(id: _, action: .detail(.delegate(.animalUpdated(animal))))):
                @Dependency(\.animalStore) var animalStore
                let kind = state.selectedCatalogueKind
                state.animals[id: animal.id] = animal
                let animals = state.animals
                return .run { _ in try animalStore.save(Array(animals), kind) }

            case .path:
                return .none

            case .milestoneGallery(.dismiss):
                // The gallery just closed. If a capture was held back behind the paywall, open it
                // now rather than stacking it under the fullScreenCover.
                if let pending = state.pendingCapture {
                    state.pendingCapture = nil
                    state.capture = CaptureFeature.State(
                        imageData: pending.imageData,
                        animals: state.animals,
                        catalogueKind: state.selectedCatalogueKind,
                        matchThreshold: pending.matchThreshold
                    )
                }
                return .none

            case .milestoneGallery:
                return .none
            }
        }
        .ifLet(\.$capture, action: \.capture) {
            CaptureFeature()
        }
        .ifLet(\.$milestoneGallery, action: \.milestoneGallery) {
            MilestoneGalleryFeature()
        }
        .forEach(\.path, action: \.path)
    }

    private func loadCatalogue(_ kind: CatalogueKind, state: inout State) -> Effect<Action> {
        @Dependency(\.animalStore) var animalStore
        state.selectedCatalogueKind = kind
        state.isLoading = true
        return .run { send in
            let animals = (try? animalStore.load(kind)) ?? []
            await send(.catsLoaded(kind, animals))
        }
    }
}

extension AppFeature.Path.State: Equatable {}

/// Writes the captured image, builds the sighting, attaches it to the target item (existing or new),
/// persists the whole catalogue, and returns the updated catalogue.
private func applySighting(
    _ request: CaptureFeature.AddSightingRequest,
    to animals: IdentifiedArrayOf<Animal>,
    animalStore: AnimalStoreClient,
    uuid: UUIDGenerator,
    now: Date
) throws -> IdentifiedArrayOf<Animal> {
    let fileName = try animalStore.saveImage(request.imageData)
    let sighting = Sighting(
        id: uuid(),
        date: now,
        photoFileName: fileName,
        coordinate: request.coordinate,
        placeName: request.placeName,
        notes: request.notes,
        animalFeaturePrintData: request.animalFeaturePrintData,
        featurePrintData: request.featurePrintData
    )

    var updated = animals
    switch request.target {
    case let .existing(id):
        updated[id: id]?.sightings.append(sighting)
    case let .newAnimal(name, breed, stats):
        var animal = Animal(id: uuid(), name: name, breed: breed, stats: stats)
        animal.sightings.append(sighting)
        updated.append(animal)
    }

    try animalStore.save(Array(updated), request.catalogueKind)
    return updated
}

/// Groups a catalogue's animals into milestone-gallery exhibits — one per animal, its photos
/// oldest first, ordered by most-recent sighting so the walk ends on whoever was seen last.
private func buildMilestoneExhibits(from animals: IdentifiedArrayOf<Animal>) -> [MilestoneGalleryFeature.State.Exhibit] {
    animals
        .filter { !$0.sightings.isEmpty }
        .sorted { ($0.lastSeen ?? .distantPast) < ($1.lastSeen ?? .distantPast) }
        .map { animal in
            let sightingsByDate = animal.sightingsByRecency.reversed()
            var placeNames: [String] = []
            for sighting in sightingsByDate {
                if let place = sighting.placeName, !placeNames.contains(place) {
                    placeNames.append(place)
                }
            }
            return MilestoneGalleryFeature.State.Exhibit(
                id: animal.id,
                name: animal.name,
                photoFileNames: sightingsByDate.map(\.photoFileName),
                placeNames: placeNames
            )
        }
}
