import ComposableArchitecture
import Foundation

/// Persistence boundary for catalogues and their photos.
///
/// The live implementation stores each catalogue as JSON and each photo as a JPEG in a dedicated
/// directory inside Application Support. Wrapping this in a dependency keeps reducers free of file I/O.
@DependencyClient
struct AnimalStoreClient: Sendable {
    var load: @Sendable (_ catalogueKind: CatalogueKind) throws -> [Animal]
    var save: @Sendable (_ animals: [Animal], _ catalogueKind: CatalogueKind) throws -> Void
    /// Persists image data and returns the generated file name used to reference it later.
    var saveImage: @Sendable (_ data: Data) throws -> String
    var loadImage: @Sendable (_ fileName: String) throws -> Data
    /// Reads the lifetime count of free-tier entries recorded so far (0 if never recorded).
    var loadEntryCount: @Sendable () throws -> Int
    /// Persists the lifetime count of free-tier entries, so the paywall's free limit survives relaunches.
    var saveEntryCount: @Sendable (_ count: Int) throws -> Void
    /// Reads the highest milestone threshold acknowledged (celebrated or teased) per catalogue,
    /// keyed by `CatalogueKind.rawValue`. Missing keys mean no milestone has been reached yet.
    var loadMilestoneProgress: @Sendable () throws -> [String: Int]
    /// Persists the highest milestone threshold acknowledged per catalogue.
    var saveMilestoneProgress: @Sendable (_ progress: [String: Int]) throws -> Void
}

extension AnimalStoreClient: DependencyKey {
    static let liveValue: AnimalStoreClient = {
        @Sendable func baseDirectory() throws -> URL {
            let root = try FileManager.default
                .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("CatALogue", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            return root
        }

        @Sendable func photosDirectory() throws -> URL {
            let directory = try baseDirectory().appendingPathComponent("Photos", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory
        }

        @Sendable func catalogueURL(for kind: CatalogueKind) throws -> URL {
            let fileName: String
            switch kind {
            case .cats:
                fileName = "catalogue.json"
            case .birds:
                fileName = "bird-catalogue.json"
            case .dogs:
                fileName = "dog-catalogue.json"
            }
            return try baseDirectory().appendingPathComponent(fileName)
        }

        @Sendable func entryCountURL() throws -> URL {
            try baseDirectory().appendingPathComponent("entry-count.txt")
        }

        @Sendable func milestoneProgressURL() throws -> URL {
            try baseDirectory().appendingPathComponent("milestones.json")
        }

        return AnimalStoreClient(
            load: { kind in
                let url = try catalogueURL(for: kind)
                guard FileManager.default.fileExists(atPath: url.path) else { return [] }
                return try JSONDecoder().decode([Animal].self, from: Data(contentsOf: url))
            },
            save: { animals, kind in
                let data = try JSONEncoder().encode(animals)
                try data.write(to: catalogueURL(for: kind), options: .atomic)
            },
            saveImage: { data in
                let fileName = "\(UUID().uuidString).jpg"
                try data.write(to: photosDirectory().appendingPathComponent(fileName), options: .atomic)
                return fileName
            },
            loadImage: { fileName in
                try Data(contentsOf: photosDirectory().appendingPathComponent(fileName))
            },
            loadEntryCount: {
                let url = try entryCountURL()
                guard FileManager.default.fileExists(atPath: url.path) else { return 0 }
                let text = try String(contentsOf: url, encoding: .utf8)
                return Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
            },
            saveEntryCount: { count in
                guard let data = String(count).data(using: .utf8) else { return }
                try data.write(to: entryCountURL(), options: .atomic)
            },
            loadMilestoneProgress: {
                let url = try milestoneProgressURL()
                guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
                return try JSONDecoder().decode([String: Int].self, from: Data(contentsOf: url))
            },
            saveMilestoneProgress: { progress in
                let data = try JSONEncoder().encode(progress)
                try data.write(to: milestoneProgressURL(), options: .atomic)
            }
        )
    }()

    /// Fails on use; individual tests override only the endpoints they exercise.
    static let testValue = AnimalStoreClient()

    static var previewValue: AnimalStoreClient { .inMemory() }
}

extension AnimalStoreClient {
    /// An in-memory implementation for previews and tests that need working reads and writes.
    static func inMemory() -> AnimalStoreClient {
        let storage = LockIsolated<(
            catalogues: [CatalogueKind: [Animal]],
            images: [String: Data],
            entryCount: Int,
            milestoneProgress: [String: Int]
        )>(([:], [:], 0, [:]))
        return AnimalStoreClient(
            load: { kind in storage.value.catalogues[kind] ?? [] },
            save: { animals, kind in storage.withValue { $0.catalogues[kind] = animals } },
            saveImage: { data in
                let fileName = "\(UUID().uuidString).jpg"
                storage.withValue { $0.images[fileName] = data }
                return fileName
            },
            loadImage: { fileName in
                guard let data = storage.value.images[fileName] else {
                    throw CocoaError(.fileNoSuchFile)
                }
                return data
            },
            loadEntryCount: { storage.value.entryCount },
            saveEntryCount: { count in storage.withValue { $0.entryCount = count } },
            loadMilestoneProgress: { storage.value.milestoneProgress },
            saveMilestoneProgress: { progress in storage.withValue { $0.milestoneProgress = progress } }
        )
    }
}

extension DependencyValues {
    var animalStore: AnimalStoreClient {
        get { self[AnimalStoreClient.self] }
        set { self[AnimalStoreClient.self] = newValue }
    }
}
