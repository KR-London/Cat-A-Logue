import ComposableArchitecture
import Foundation

/// Detail screen for a single animal: edit its name/stats and review or delete individual sightings.
/// Edits are reported to the parent via `delegate` so the catalogue can persist them.
@Reducer
struct AnimalDetailFeature {
    @ObservableState
    struct State: Equatable, Identifiable {
        var animal: Animal
        var catalogueKind: CatalogueKind = .cats
        var id: Animal.ID { animal.id }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        case deleteSightingButtonTapped(Sighting.ID)
        case setSightingPlaceName(Sighting.ID, String)
        case delegate(Delegate)

        enum Delegate: Equatable {
            case animalUpdated(Animal)
        }
    }

    var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                // Name/stat edits flow through bindings; report the new value upward to persist.
                return .send(.delegate(.animalUpdated(state.animal)))

            case let .deleteSightingButtonTapped(id):
                state.animal.sightings.remove(id: id)
                return .send(.delegate(.animalUpdated(state.animal)))

            case let .setSightingPlaceName(id, name):
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                state.animal.sightings[id: id]?.placeName = trimmed.isEmpty ? nil : trimmed
                return .send(.delegate(.animalUpdated(state.animal)))

            case .delegate:
                return .none
            }
        }
    }
}
