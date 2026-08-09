import ComposableArchitecture
import Foundation

/// Root feature: owns the catalogue of cats, loads/persists it, presents the capture flow, and
/// drives navigation to per-cat detail screens.
@Reducer
struct AppFeature {
    /// Destinations reachable from the navigation stack.
    @Reducer(state: .equatable)
    enum Path {
        case detail(CatDetailFeature)
    }

    @ObservableState
    struct State: Equatable {
        var cats: IdentifiedArrayOf<Cat> = []
        var isLoading = false
        var path = StackState<Path.State>()
        @Presents var capture: CaptureFeature.State?
    }

    enum Action {
        case task
        case catsLoaded([Cat])
        /// Sent by the view once a photo has been captured or picked.
        case imageCaptured(Data)
        case capture(PresentationAction<CaptureFeature.Action>)
        case path(StackActionOf<Path>)
    }

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                @Dependency(\.catStore) var catStore
                guard state.cats.isEmpty else { return .none }
                state.isLoading = true
                return .run { send in
                    let cats = (try? catStore.load()) ?? []
                    await send(.catsLoaded(cats))
                }

            case let .catsLoaded(cats):
                state.isLoading = false
                state.cats = IdentifiedArray(uniqueElements: cats)
                return .none

            case let .imageCaptured(data):
                state.capture = CaptureFeature.State(imageData: data, cats: state.cats)
                return .none

            case let .capture(.presented(.delegate(.addSighting(request)))):
                @Dependency(\.catStore) var catStore
                @Dependency(\.uuid) var uuid
                @Dependency(\.date.now) var now
                state.capture = nil
                let cats = state.cats
                return .run { send in
                    let updated = try applySighting(
                        request, to: cats, catStore: catStore, uuid: uuid, now: now
                    )
                    await send(.catsLoaded(Array(updated)))
                }

            case .capture:
                return .none

            case let .path(.element(id: _, action: .detail(.delegate(.catUpdated(cat))))):
                @Dependency(\.catStore) var catStore
                state.cats[id: cat.id] = cat
                let cats = state.cats
                return .run { _ in try catStore.save(Array(cats)) }

            case .path:
                return .none
            }
        }
        .ifLet(\.$capture, action: \.capture) {
            CaptureFeature()
        }
        .forEach(\.path, action: \.path)
    }
}

/// Writes the captured image, builds the sighting, attaches it to the target cat (existing or new),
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

    try catStore.save(Array(updated))
    return updated
}
