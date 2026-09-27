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

/// Full-screen photo viewer used when a thumbnail or cover photo is tapped.
struct FullScreenPhotoView: View {
    let fileName: String?
    let imageData: Data?

    @Environment(\.dismiss) private var dismiss

    init(fileName: String) {
        self.fileName = fileName
        self.imageData = nil
    }

    init(imageData: Data) {
        self.fileName = nil
        self.imageData = imageData
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            photo
                .padding(.horizontal, 12)
                .padding(.vertical, 48)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close photo")
            .padding()
        }
        .statusBarHidden()
    }

    @ViewBuilder
    private var photo: some View {
        if let imageData, let image = Image(animalPhotoData: imageData) {
            image
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let fileName {
            SightingImage(fileName: fileName, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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
