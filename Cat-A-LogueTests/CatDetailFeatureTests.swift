import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

@MainActor
struct CatDetailFeatureTests {
    @Test func editingNameReportsUpdateToParent() async {
        let cat = Cat(id: .mock(0), name: "Old Name")

        let store = TestStore(initialState: CatDetailFeature.State(cat: cat)) {
            CatDetailFeature()
        }

        await store.send(.binding(.set(\.cat.name, "New Name"))) {
            $0.cat.name = "New Name"
        }
        await store.receive(\.delegate)
    }

    @Test func editingBreedReportsUpdateToParent() async {
        let cat = Cat(id: .mock(0), name: "Cleo")

        let store = TestStore(initialState: CatDetailFeature.State(cat: cat)) {
            CatDetailFeature()
        }

        await store.send(.binding(.set(\.cat.breed, "Tabby"))) {
            $0.cat.breed = "Tabby"
        }
        await store.receive(\.delegate)
    }

    @Test func deletingASightingRemovesItAndReportsUpdate() async {
        let sighting = Sighting(id: .mock(1), date: Date(timeIntervalSince1970: 0), photoFileName: "a.jpg")
        let cat = Cat(id: .mock(0), name: "Cleo", sightings: [sighting])

        let store = TestStore(initialState: CatDetailFeature.State(cat: cat)) {
            CatDetailFeature()
        }

        await store.send(.deleteSightingButtonTapped(sighting.id)) {
            $0.cat.sightings.remove(id: sighting.id)
        }
        await store.receive(\.delegate)
    }
}
