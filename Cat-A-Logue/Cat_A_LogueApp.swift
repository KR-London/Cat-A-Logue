import ComposableArchitecture
import SwiftUI

@main
struct Cat_A_LogueApp: App {
    /// The single, long-lived store for the whole app.
    @MainActor static let store = Store(initialState: AppFeature.State()) {
        AppFeature()
    }

    var body: some Scene {
        WindowGroup {
            AppView(store: Self.store)
        }
    }
}
