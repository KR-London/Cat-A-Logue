import ComposableArchitecture
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension Image {
    /// Cross-platform construction of a SwiftUI `Image` from raw photo data.
    init?(animalPhotoData data: Data) {
        #if canImport(UIKit)
        guard let uiImage = UIImage(data: data) else { return nil }
        self = Image(uiImage: uiImage)
        #elseif canImport(AppKit)
        guard let nsImage = NSImage(data: data) else { return nil }
        self = Image(nsImage: nsImage)
        #else
        return nil
        #endif
    }
}

/// Asynchronously loads and displays a stored sighting photo by file name, with a paw placeholder.
struct SightingImage: View {
    let fileName: String?
    var contentMode: ContentMode = .fill

    @Dependency(\.animalStore) private var animalStore
    @State private var image: Image?

    var body: some View {
        ZStack {
            if let image {
                // Aspect-fill so non-square photos fill the frame without distortion; the
                // surrounding clip keeps the overflow from spilling outside the view's bounds.
                image.resizable().aspectRatio(contentMode: contentMode)
            } else {
                Rectangle()
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: "pawprint.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .clipped()
        .task(id: fileName) { await load() }
    }

    private func load() async {
        guard let fileName else {
            image = nil
            return
        }
        guard let data = try? animalStore.loadImage(fileName) else { return }
        image = Image(animalPhotoData: data)
    }
}

#if DEBUG
extension SightingImage {
    /// Creates a view that already holds its image, bypassing the async store load. Used by previews
    /// and snapshot tests so real photos render synchronously.
    init(contentMode: ContentMode = .fill, previewImage: Image) {
        self.init(fileName: nil, contentMode: contentMode)
        self._image = State(initialValue: previewImage)
    }
}
#endif
