import ComposableArchitecture
import SwiftUI

#if canImport(RevenueCat)
import RevenueCat
#endif

@main
struct Cat_A_LogueApp: App {
    /// The single, long-lived store for the whole app.
    @MainActor static let store = Store(initialState: AppFeature.State()) {
        AppFeature()
    }

    init() {
        #if canImport(RevenueCat)
        Purchases.logLevel = .debug
        if let apiKey = revenueCatAPIKey, !apiKey.isEmpty {
            Purchases.configure(withAPIKey: apiKey)
        }
        #endif
    }

    private var revenueCatAPIKey: String? {
        guard
            let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
            let data = try? Data(contentsOf: url),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String]
        else { return nil }

        return plist["RevenueCatAPIKey"]
    }

    var body: some Scene {
        WindowGroup {
            // Don't run the real app (and its @Shared/appStorage access) under tests, which would
            // otherwise pollute shared state — see swift-sharing's Testing guidance.
            if !isTesting {
                AppView(store: Self.store)
            }
        }
    }
}
