import ComposableArchitecture
import Foundation

/// Detail screen for a single cat: edit its name/stats and review or delete individual sightings.
/// Edits are reported to the parent via `delegate` so the catalogue can persist them.
@Reducer
struct CatDetailFeature {
    @ObservableState
    struct State: Equatable, Identifiable {
        var cat: Cat
        var catalogueKind: CatalogueKind = .cats
        var id: Cat.ID { cat.id }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        case deleteSightingButtonTapped(Sighting.ID)
        case setSightingPlaceName(Sighting.ID, String)
        case delegate(Delegate)

        enum Delegate: Equatable {
            case catUpdated(Cat)
        }
    }

    var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                // Name/stat edits flow through bindings; report the new value upward to persist.
                return .send(.delegate(.catUpdated(state.cat)))

            case let .deleteSightingButtonTapped(id):
                state.cat.sightings.remove(id: id)
                return .send(.delegate(.catUpdated(state.cat)))

            case let .setSightingPlaceName(id, name):
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                state.cat.sightings[id: id]?.placeName = trimmed.isEmpty ? nil : trimmed
                return .send(.delegate(.catUpdated(state.cat)))

            case .delegate:
                return .none
            }
        }
    }
}
