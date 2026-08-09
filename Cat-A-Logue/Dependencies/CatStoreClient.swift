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
            images: [String: Data]
        )>(([:], [:]))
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
            }
        )
    }
}

extension DependencyValues {
    var catStore: CatStoreClient {
        get { self[CatStoreClient.self] }
        set { self[CatStoreClient.self] = newValue }
    }
}
