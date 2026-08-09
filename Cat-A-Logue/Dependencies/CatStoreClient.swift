import ComposableArchitecture
import Foundation

/// Persistence boundary for cats and their photos.
///
/// The live implementation stores the catalogue as a single JSON file and each photo as a JPEG in a
/// dedicated directory inside Application Support. Wrapping this in a dependency keeps the reducers
/// free of file I/O and fully testable via `inMemory()`.
@DependencyClient
struct CatStoreClient: Sendable {
    var load: @Sendable () throws -> [Cat]
    var save: @Sendable (_ cats: [Cat]) throws -> Void
    /// Persists image data and returns the generated file name used to reference it later.
    var saveImage: @Sendable (_ data: Data) throws -> String
    var loadImage: @Sendable (_ fileName: String) throws -> Data
}

extension CatStoreClient: DependencyKey {
    static let liveValue: CatStoreClient = {
        let fileManager = FileManager.default

        func baseDirectory() throws -> URL {
            let root = try fileManager
                .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("CatALogue", isDirectory: true)
            try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
            return root
        }

        func photosDirectory() throws -> URL {
            let directory = try baseDirectory().appendingPathComponent("Photos", isDirectory: true)
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory
        }

        func catalogueURL() throws -> URL {
            try baseDirectory().appendingPathComponent("catalogue.json")
        }

        return CatStoreClient(
            load: {
                let url = try catalogueURL()
                guard fileManager.fileExists(atPath: url.path) else { return [] }
                return try JSONDecoder().decode([Cat].self, from: Data(contentsOf: url))
            },
            save: { cats in
                let data = try JSONEncoder().encode(cats)
                try data.write(to: catalogueURL(), options: .atomic)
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
        let storage = LockIsolated<(cats: [Cat], images: [String: Data])>(([], [:]))
        return CatStoreClient(
            load: { storage.value.cats },
            save: { cats in storage.withValue { $0.cats = cats } },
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
