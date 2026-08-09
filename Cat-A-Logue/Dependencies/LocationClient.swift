import ComposableArchitecture
import CoreLocation
import Foundation

/// Provides a one-shot current location used to record where a cat was photographed.
@DependencyClient
struct LocationClient: Sendable {
    /// The device's current coordinate, or `nil` if it is unavailable or permission is denied.
    var currentLocation: @Sendable () async throws -> Coordinate?
}

extension LocationClient: DependencyKey {
    static let liveValue = LocationClient(
        currentLocation: {
            let manager = CLLocationManager()
            manager.requestWhenInUseAuthorization()

            // Await the first usable fix, or bail out if the user has denied access.
            for try await update in CLLocationUpdate.liveUpdates() {
                if let location = update.location {
                    return Coordinate(location)
                }
                if update.authorizationDenied || update.authorizationDeniedGlobally {
                    return nil
                }
            }
            return nil
        }
    )

    /// Fails on use; tests override this endpoint explicitly.
    static let testValue = LocationClient()

    /// Previews run without a location fix.
    static let previewValue = LocationClient(currentLocation: { nil })
}

extension DependencyValues {
    var locationClient: LocationClient {
        get { self[LocationClient.self] }
        set { self[LocationClient.self] = newValue }
    }
}
