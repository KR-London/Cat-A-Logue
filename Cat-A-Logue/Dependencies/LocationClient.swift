import ComposableArchitecture
import CoreLocation
import Foundation
import MapKit

/// Provides a one-shot current location used to record where an animal was photographed.
@DependencyClient
struct LocationClient: Sendable {
    /// The device's current coordinate, or `nil` if it is unavailable or permission is denied.
    var currentLocation: @Sendable () async throws -> Coordinate?
    /// A friendly place name for a coordinate (e.g. "Regent's Park, London"), or `nil` if lookup fails.
    var placeName: @Sendable (_ coordinate: Coordinate) async -> String?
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
        },
        placeName: { coordinate in
            guard let request = MKReverseGeocodingRequest(location: coordinate.clLocation),
                  let mapItem = (try? await request.mapItems)?.first else {
                return nil
            }
            return friendlyPlaceName(from: mapItem)
        }
    )

    /// Fails on use; tests override this endpoint explicitly.
    static let testValue = LocationClient()

    /// Previews run without a location fix.
    static let previewValue = LocationClient(currentLocation: { nil }, placeName: { _ in nil })
}

/// Builds a short, human-friendly label from a reverse-geocoded map item, preferring the
/// point-of-interest or street name and falling back to the short address.
private func friendlyPlaceName(from mapItem: MKMapItem) -> String? {
    if let name = mapItem.name, !name.isEmpty {
        return name
    }
    return mapItem.address?.shortAddress
}

extension DependencyValues {
    var locationClient: LocationClient {
        get { self[LocationClient.self] }
        set { self[LocationClient.self] = newValue }
    }
}
