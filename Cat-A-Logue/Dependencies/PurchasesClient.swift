import ComposableArchitecture
import Foundation

#if canImport(RevenueCat)
import RevenueCat
#endif

/// Identifiers for the app's RevenueCat monetization, kept in one place.
///
/// These must match the RevenueCat dashboard configuration exactly: an ``offering`` containing a
/// package whose product is ``product`` (the "Lifetime" non-consumable unlock), attached to the
/// ``entitlement``. The bundled `StoreKit/Cat-A-Logue.storekit` file mirrors ``product`` for local
/// testing.
enum Plus {
    /// The RevenueCat entitlement that unlocks premium. Must match the dashboard identifier exactly
    /// (case-sensitive) — a mismatch makes every entitlement lookup return nil, so purchases never
    /// register.
    static let entitlement = "Cat-a-Logue Pro"
    /// The App Store product that grants the entitlement — the "Lifetime" non-consumable unlock.
    static let product = "Lifetime"
    /// The RevenueCat offering that surfaces the unlock on the paywall.
    static let offering = "default"
}

/// Boundary around RevenueCat so reducers stay pure and testable. This is the only type that
/// references the RevenueCat SDK; when the SDK package isn't linked yet the live implementation
/// degrades gracefully to "not premium" so the app still builds and runs.
@DependencyClient
struct PurchasesClient: Sendable {
    /// The customer's current entitlement state, read once (e.g. on launch).
    var isPremium: @Sendable () async -> Bool = { false }
    /// A stream of entitlement changes; emits the current value on subscription and again whenever
    /// the customer's `plus` status changes (purchase, restore, refund, expiry).
    var premiumUpdates: @Sendable () -> AsyncStream<Bool> = { .finished }
    /// Restores previous purchases and returns whether `plus` is active afterwards.
    var restore: @Sendable () async throws -> Bool
}

extension PurchasesClient: DependencyKey {
    static let liveValue: PurchasesClient = {
        #if canImport(RevenueCat)
        return PurchasesClient(
            isPremium: {
                let info = try? await Purchases.shared.customerInfo()
                return info?.entitlements.active[Plus.entitlement] != nil
            },
            premiumUpdates: {
                AsyncStream { continuation in
                    let task = Task {
                        for await info in Purchases.shared.customerInfoStream {
                            continuation.yield(info.entitlements.active[Plus.entitlement] != nil)
                        }
                        continuation.finish()
                    }
                    continuation.onTermination = { _ in task.cancel() }
                }
            },
            restore: {
                let info = try await Purchases.shared.restorePurchases()
                return info.entitlements.active[Plus.entitlement] != nil
            }
        )
        #else
        // RevenueCat package not linked yet: behave as a free (non-premium) user. Add the
        // `purchases-ios` Swift Package (RevenueCat + RevenueCatUI) to enable real purchases.
        return PurchasesClient(
            isPremium: { false },
            premiumUpdates: { .finished },
            restore: { false }
        )
        #endif
    }()

    /// Fails on use unless overridden; tests provide only the endpoints they exercise.
    static let testValue = PurchasesClient()

    static var previewValue: PurchasesClient {
        PurchasesClient(
            isPremium: { false },
            premiumUpdates: { .finished },
            restore: { false }
        )
    }
}

extension DependencyValues {
    var purchases: PurchasesClient {
        get { self[PurchasesClient.self] }
        set { self[PurchasesClient.self] = newValue }
    }
}
