import ComposableArchitecture
import Foundation

/// Root feature: owns the selected catalogue, loads/persists it, presents the capture flow, and
/// drives navigation to per-item detail screens.
@Reducer
struct AppFeature {
    /// Destinations reachable from the navigation stack.
    @Reducer(state: .equatable)
    enum Path {
        case detail(CatDetailFeature)
    }

    @ObservableState
    struct State: Equatable {
        var selectedCatalogueKind: CatalogueKind = .cats
        var cats: IdentifiedArrayOf<Cat> = []
        var isLoading = false
        var path = StackState<Path.State>()
        @Presents var capture: CaptureFeature.State?
    }

    enum Action {
        case task(CatalogueKind)
        case catalogueSelected(CatalogueKind)
        case catsLoaded(CatalogueKind, [Cat])
        /// Sent by the view once a photo has been captured or picked.
        case imageCaptured(Data, matchThreshold: Double)
        case capture(PresentationAction<CaptureFeature.Action>)
        case path(StackActionOf<Path>)
    }

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .task(kind):
                return loadCatalogue(kind, state: &state)

            case let .catalogueSelected(kind):
                guard kind != state.selectedCatalogueKind else { return .none }
                state.path.removeAll()
                state.capture = nil
                return loadCatalogue(kind, state: &state)

            case let .catsLoaded(kind, cats):
                guard kind == state.selectedCatalogueKind else { return .none }
                state.isLoading = false
                state.cats = IdentifiedArray(uniqueElements: cats)
                return .none

            case let .imageCaptured(data, matchThreshold):
                state.capture = CaptureFeature.State(
                    imageData: data,
                    cats: state.cats,
                    catalogueKind: state.selectedCatalogueKind,
                    matchThreshold: matchThreshold
                )
                return .none

            case let .capture(.presented(.delegate(.addSighting(request)))):
                @Dependency(\.catStore) var catStore
                @Dependency(\.uuid) var uuid
                @Dependency(\.date.now) var now
                state.capture = nil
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
                    await send(.catsLoaded(request.catalogueKind, Array(updated)))
                }

            case .capture:
                return .none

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
