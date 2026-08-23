import ComposableArchitecture
import SwiftUI

#if DEBUG
import UIKit
#endif

/// The catalogue: every neighbourhood cat as a grid of tappable cards. Each card pushes a detail
/// screen via the navigation stack owned by ``AppFeature``.
struct CatalogueGridView: View {
    let cats: IdentifiedArrayOf<Cat>
    let catalogueKind: CatalogueKind
    /// Called once the user confirms deletion of an entry.
    var onDelete: (Cat) -> Void = { _ in }

    /// The entry a pending long-press deletion refers to; drives the confirmation dialog.
    @State private var catPendingDeletion: Cat?

    private enum Layout {
        static let minimumCardWidth: CGFloat = 160
        static let spacing: CGFloat = 18
        static let horizontalPadding: CGFloat = 18
        static let verticalPadding: CGFloat = 16
    }

    private var columns: [GridItem] {
        [
            GridItem(
                .adaptive(minimum: Layout.minimumCardWidth),
                spacing: Layout.spacing,
                alignment: .top
            )
        ]
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, alignment: .center, spacing: Layout.spacing) {
                ForEach(cats) { cat in
                    NavigationLink(
                        state: AppFeature.Path.State.detail(
                            CatDetailFeature.State(cat: cat, catalogueKind: catalogueKind)
                        )
                    ) {
                        CatCardView(cat: cat, catalogueKind: catalogueKind)
                            .contentShape(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .onLongPressGesture { catPendingDeletion = cat }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Layout.horizontalPadding)
            .padding(.vertical, Layout.verticalPadding)
        }
        .confirmationDialog(
            "Delete \(catPendingDeletion?.name ?? "")?",
            isPresented: Binding(
                get: { catPendingDeletion != nil },
                set: { if !$0 { catPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: catPendingDeletion
        ) { cat in
            Button("Delete", role: .destructive) { onDelete(cat) }
            Button("Cancel", role: .cancel) {}
        } message: { cat in
            Text("This removes \(cat.name) and \(cat.sightingCount) sighting\(cat.sightingCount == 1 ? "" : "s") from your catalogue. This can't be undone.")
        }
    }
}

#if DEBUG
extension Cat {
    /// Sample entries whose cover photos span several aspect ratios, so previews exercise the
    /// aspect-fill cropping rather than a placeholder. Photo file names map to ``previewPhotos``.
    static func previewSamples() -> IdentifiedArrayOf<Cat> {
        let specs: [(name: String, breed: String, file: String, stats: CatStats)] = [
            ("Whiskers", "Tabby", "landscape.jpg", CatStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 4)),
            ("Mr. Fluffington the Third", "Maine Coon", "portrait.jpg", CatStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8)),
            ("Cleo", "", "square.jpg", CatStats(cuteness: 6, shyness: 9, huntingSkill: 8, grumpiness: 2)),
            ("Salem", "British Shorthair", "panorama.jpg", CatStats(cuteness: 7, shyness: 4, huntingSkill: 6, grumpiness: 9)),
            ("Biscuit", "Ragdoll", "tall.jpg", CatStats(cuteness: 10, shyness: 5, huntingSkill: 3, grumpiness: 1)),
        ]
        let cats = specs.enumerated().map { index, spec in
            Cat(
                id: UUID(uuidString: "00000000-0000-0000-0000-\(String(format: "%012x", index))")!,
                name: spec.name,
                breed: spec.breed,
                stats: spec.stats,
                sightings: [
                    Sighting(
                        id: UUID(uuidString: "00000000-0000-0000-0001-\(String(format: "%012x", index))")!,
                        date: Date(),
                        photoFileName: spec.file
                    )
                ]
            )
        }
        return IdentifiedArray(uniqueElements: cats)
    }

    /// Reference cover photos keyed by file name, spanning aspect ratios from panorama to tall.
    static let previewPhotos: [String: Data] = [
        "landscape.jpg": previewPhoto(width: 1600, height: 900, hue: 0.08),
        "portrait.jpg": previewPhoto(width: 900, height: 1600, hue: 0.55),
        "square.jpg": previewPhoto(width: 1200, height: 1200, hue: 0.33),
        "panorama.jpg": previewPhoto(width: 2400, height: 700, hue: 0.78),
        "tall.jpg": previewPhoto(width: 700, height: 1900, hue: 0.95),
    ]

    private static func previewPhoto(width: Int, height: Int, hue: Double) -> Data {
        let size = CGSize(width: width, height: height)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let cg = context.cgContext
            UIColor(hue: CGFloat(hue), saturation: 0.55, brightness: 0.9, alpha: 1).setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            UIColor.white.withAlphaComponent(0.7).setStroke()
            cg.setLineWidth(CGFloat(min(width, height)) * 0.03)
            cg.stroke(CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 20))
            cg.move(to: .zero); cg.addLine(to: CGPoint(x: width, y: height))
            cg.move(to: CGPoint(x: width, y: 0)); cg.addLine(to: CGPoint(x: 0, y: height))
            cg.strokePath()
        }
        return image.jpegData(compressionQuality: 0.9) ?? Data()
    }
}

#Preview("Catalogue Grid") {
    prepareDependencies { $0.catStore.loadImage = { name in Cat.previewPhotos[name] ?? Data() } }
    return NavigationStack {
        CatalogueGridView(cats: Cat.previewSamples(), catalogueKind: .cats)
    }
}
#endif

/// Shown when the catalogue is empty, nudging the user to photograph their first animal.
struct EmptyCatalogueView: View {
    var catalogueKind: CatalogueKind = .cats

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("No \(catalogueKind.pluralName) yet")
            } icon: {
                catalogueKind.emptyStateIcon
            }
        } description: {
            Text("Tap 📷 to photograph your first neighbourhood \(catalogueKind.singularName).")
        }
    }
}

private extension CatalogueKind {
    /// Icon shown on the empty-catalogue screen, matched to each kind of animal.
    /// `pawprint` is a built-in SF Symbol; `nest` and `bone` are custom symbol
    /// assets in Assets.xcassets (placeholder artwork for now).
    var emptyStateIcon: Image {
        switch self {
        case .cats:
            return Image(systemName: "pawprint")
        case .birds:
            return Image("nest")
        case .dogs:
            return Image("bone")
        }
    }
}
