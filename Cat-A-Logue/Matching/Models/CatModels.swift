import ComposableArchitecture
import CoreLocation
import Foundation

// MARK: - CatalogueKind

enum CatalogueKind: String, CaseIterable, Codable, Equatable, Identifiable, Sendable {
    case cats
    case birds
    case dogs

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cats:
            return "Cat-A-Logue"
        case .birds:
            return "Bird-A-Logue"
        case .dogs:
            return "Dog-A-Logue"
        }
    }

    var singularName: String {
        switch self {
        case .cats:
            return "cat"
        case .birds:
            return "bird"
        case .dogs:
            return "dog"
        }
    }

    var pluralName: String {
        switch self {
        case .cats:
            return "cats"
        case .birds:
            return "birds"
        case .dogs:
            return "dogs"
        }
    }

}

struct AnimalClassification: Equatable, Sendable {
    var catalogueKind: CatalogueKind
    var confidence: Double
}

// MARK: - Coordinate

/// A lightweight, `Codable` geographic coordinate used to gauge how close two sightings are.
struct Coordinate: Equatable, Codable, Sendable {
    var latitude: Double
    var longitude: Double
}

extension Coordinate {
    init(_ location: CLLocation) {
        self.latitude = location.coordinate.latitude
        self.longitude = location.coordinate.longitude
    }

    var clLocation: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }

    /// Distance in metres between the two coordinates.
    func distance(to other: Coordinate) -> CLLocationDistance {
        clLocation.distance(from: other.clLocation)
    }
}

// MARK: - Sighting

/// A single photographed encounter with an animal.
struct Sighting: Equatable, Codable, Identifiable, Sendable {
    let id: UUID
    var date: Date
    /// File name (within the store's photo directory) of the saved photo.
    var photoFileName: String
    /// Where the photo was taken, when location was available.
    var coordinate: Coordinate?
    /// A friendly, user-editable name for where the photo was taken (e.g. "Regent's Park").
    /// Seeded by reverse-geocoding the coordinate, then freely editable.
    var placeName: String?
    /// Free-form notes recorded with this sighting.
    var notes: String
    /// Archived Vision `VNFeaturePrintObservation` for the cropped animal when Vision can localize one.
    var animalFeaturePrintData: Data?
    /// Archived Vision `VNFeaturePrintObservation` for the whole scene, kept as a light background signal.
    var featurePrintData: Data?

    init(
        id: UUID,
        date: Date,
        photoFileName: String,
        coordinate: Coordinate? = nil,
        placeName: String? = nil,
        notes: String = "",
        animalFeaturePrintData: Data? = nil,
        featurePrintData: Data? = nil
    ) {
        self.id = id
        self.date = date
        self.photoFileName = photoFileName
        self.coordinate = coordinate
        self.placeName = placeName
        self.notes = notes
        self.animalFeaturePrintData = animalFeaturePrintData
        self.featurePrintData = featurePrintData
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case photoFileName
        case coordinate
        case placeName
        case notes
        case animalFeaturePrintData
        case featurePrintData
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.date = try container.decode(Date.self, forKey: .date)
        self.photoFileName = try container.decode(String.self, forKey: .photoFileName)
        self.coordinate = try container.decodeIfPresent(Coordinate.self, forKey: .coordinate)
        self.placeName = try container.decodeIfPresent(String.self, forKey: .placeName)
        self.notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        self.animalFeaturePrintData = try container.decodeIfPresent(Data.self, forKey: .animalFeaturePrintData)
        self.featurePrintData = try container.decodeIfPresent(Data.self, forKey: .featurePrintData)
    }
}

// MARK: - Animal

/// A neighbourhood animal: its Top-Trumps card details plus every sighting photographed of it.
struct Animal: Equatable, Codable, Identifiable, Sendable {
    let id: UUID
    var name: String
    var breed: String
    var stats: AnimalStats
    var sightings: IdentifiedArrayOf<Sighting>

    init(
        id: UUID,
        name: String,
        breed: String = "",
        stats: AnimalStats = AnimalStats(),
        sightings: IdentifiedArrayOf<Sighting> = []
    ) {
        self.id = id
        self.name = name
        self.breed = breed
        self.stats = stats
        self.sightings = sightings
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case breed
        case stats
        case sightings
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.breed = try container.decodeIfPresent(String.self, forKey: .breed) ?? ""
        self.stats = try container.decode(AnimalStats.self, forKey: .stats)
        self.sightings = try container.decode(IdentifiedArrayOf<Sighting>.self, forKey: .sightings)
    }
}

extension Animal {
    /// The most recent sighting, used for the card's cover photo and "last seen" label.
    var mostRecentSighting: Sighting? {
        sightings.max { $0.date < $1.date }
    }

    var coverPhotoFileName: String? { mostRecentSighting?.photoFileName }
    var lastSeen: Date? { mostRecentSighting?.date }
    var sightingCount: Int { sightings.count }

    /// Sightings ordered newest-first for display.
    var sightingsByRecency: [Sighting] {
        sightings.sorted { $0.date > $1.date }
    }
}
