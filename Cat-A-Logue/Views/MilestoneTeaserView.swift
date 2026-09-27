import SwiftUI

#if DEBUG
import ComposableArchitecture
#endif

/// A free-tier "your gallery is ready" teaser shown when a catalogue reaches its first milestone
/// (10 sightings) — a locked, blurred peek at the user's own photos leading to the paywall. Free
/// users never see the full ceremony directly; unlocking replays it in full.
struct MilestoneTeaserView: View {
    let catalogueKind: CatalogueKind
    /// The catalogue's true live sighting count — not the (possibly lower) threshold that
    /// triggered this teaser.
    let count: Int
    let photoFileNames: [String]
    let onUnlock: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                peekStrip

                VStack(spacing: 8) {
                    Text("Your gallery is ready")
                        .font(.catalogueTitle)
                        .foregroundStyle(Theme.primaryText)
                    Text("You've photographed \(count) \(catalogueKind.pluralName). Unlock Cat-A-Logue Plus to walk through them as a framed gallery.")
                        .font(.catalogueBody)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)

                Button(action: onUnlock) {
                    Text("Unlock Cat-A-Logue Plus")
                        .font(.catalogueHeadline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)

                Spacer()
            }
            .padding(.top, 32)
            .background(Theme.background)
            .navigationTitle("")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        onDismiss()
                    } label: {
                        Text("Not now")
                            .font(.catalogueBody)
                    }
                }
            }
        }
        .font(.catalogueBody)
    }

    private var peekStrip: some View {
        HStack(spacing: -20) {
            ForEach(Array(photoFileNames.enumerated()), id: \.offset) { index, fileName in
                SightingImage(fileName: fileName)
                    .frame(width: 96, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Theme.surface, lineWidth: 3)
                    }
                    .rotationEffect(.degrees(index % 2 == 0 ? -4 : 4))
                    .zIndex(Double(photoFileNames.count - index))
            }
        }
        .blur(radius: 6)
        .overlay {
            Image(systemName: "lock.fill")
                .font(.system(size: 34))
                .foregroundStyle(.white)
                .padding(18)
                .background(.black.opacity(0.55), in: Circle())
        }
        .padding(.top, 12)
    }
}

#if DEBUG
#Preview("Milestone Teaser") {
    prepareDependencies { $0.animalStore.loadImage = { name in Animal.previewPhotos[name] ?? Data() } }
    return MilestoneTeaserView(
        catalogueKind: .cats,
        count: 11,
        photoFileNames: Array(Animal.previewPhotos.keys.prefix(4)),
        onUnlock: {},
        onDismiss: {}
    )
}
#endif
