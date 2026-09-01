import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

@MainActor
struct AnimalDetailFeatureTests {
    @Test func editingNameReportsUpdateToParent() async {
        let animal = Animal(id: .mock(0), name: "Old Name")

        let store = TestStore(initialState: AnimalDetailFeature.State(animal: animal)) {
            AnimalDetailFeature()
        }

        await store.send(.binding(.set(\.animal.name, "New Name"))) {
            $0.animal.name = "New Name"
        }
        await store.receive(\.delegate)
    }

    @Test func editingBreedReportsUpdateToParent() async {
        let animal = Animal(id: .mock(0), name: "Cleo")

        let store = TestStore(initialState: AnimalDetailFeature.State(animal: animal)) {
            AnimalDetailFeature()
        }

        await store.send(.binding(.set(\.animal.breed, "Tabby"))) {
            $0.animal.breed = "Tabby"
        }
        await store.receive(\.delegate)
    }

    @Test func deletingASightingRemovesItAndReportsUpdate() async {
        let sighting = Sighting(id: .mock(1), date: Date(timeIntervalSince1970: 0), photoFileName: "a.jpg")
        let animal = Animal(id: .mock(0), name: "Cleo", sightings: [sighting])

        let store = TestStore(initialState: AnimalDetailFeature.State(animal: animal)) {
            AnimalDetailFeature()
        }

        await store.send(.deleteSightingButtonTapped(sighting.id)) {
            $0.animal.sightings.remove(id: sighting.id)
        }
        await store.receive(\.delegate)
    }
}
