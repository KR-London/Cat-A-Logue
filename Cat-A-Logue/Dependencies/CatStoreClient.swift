import ComposableArchitecture
import Foundation

/// Persistence boundary for catalogues and their photos.
///
/// The live implementation stores each catalogue as JSON and each photo as a JPEG in a dedicated
/// directory inside Application Support. Wrapping this in a dependency keeps reducers free of file I/O.
@DependencyClient
struct CatStoreClient: Sendable {
    var load: @Sendable (_ catalogueKind: CatalogueKind) throws -> [Cat]
    var save: @Sendable (_ cats: [Cat], _ catalogueKind: CatalogueKind) throws -> Void
    /// Persists image data and returns the generated file name used to reference it later.
    var saveImage: @Sendable (_ data: Data) throws -> String
    var loadImage: @Sendable (_ fileName: String) throws -> Data
    /// Reads the lifetime count of free-tier entries recorded so far (0 if never recorded).
    var loadEntryCount: @Sendable () throws -> Int
    /// Persists the lifetime count of free-tier entries, so the paywall's free limit survives relaunches.
    var saveEntryCount: @Sendable (_ count: Int) throws -> Void
}

extension CatStoreClient: DependencyKey {
    static let liveValue: CatStoreClient = {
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

        return CatStoreClient(
            load: { kind in
                let url = try catalogueURL(for: kind)
                guard FileManager.default.fileExists(atPath: url.path) else { return [] }
                return try JSONDecoder().decode([Cat].self, from: Data(contentsOf: url))
            },
            save: { cats, kind in
                let data = try JSONEncoder().encode(cats)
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
            }
        )
    }()

    /// Fails on use; individual tests override only the endpoints they exercise.
    static let testValue = CatStoreClient()

    static var previewValue: CatStoreClient { .inMemory() }
}

extension CatStoreClient {
    /// An in-memory implementation for previews and tests that need working reads and writes.
    static func inMemory() -> CatStoreClient {
        let storage = LockIsolated<(
            catalogues: [CatalogueKind: [Cat]],
            images: [String: Data],
            entryCount: Int
        )>(([:], [:], 0))
        return CatStoreClient(
            load: { kind in storage.value.catalogues[kind] ?? [] },
            save: { cats, kind in storage.withValue { $0.catalogues[kind] = cats } },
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
            saveEntryCount: { count in storage.withValue { $0.entryCount = count } }
        )
    }
}

extension DependencyValues {
    var catStore: CatStoreClient {
        get { self[CatStoreClient.self] }
        set { self[CatStoreClient.self] = newValue }
    }
}
