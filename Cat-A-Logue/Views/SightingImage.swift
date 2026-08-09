import ComposableArchitecture
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension Image {
    /// Cross-platform construction of a SwiftUI `Image` from raw photo data.
    init?(catPhotoData data: Data) {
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

    @Dependency(\.catStore) private var catStore
    @State private var image: Image?

    var body: some View {
        ZStack {
            if let image {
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
        .task(id: fileName) { await load() }
    }

    private func load() async {
        guard let fileName else {
            image = nil
            return
        }
        guard let data = try? await catStore.loadImage(fileName) else { return }
        image = Image(catPhotoData: data)
    }
}
