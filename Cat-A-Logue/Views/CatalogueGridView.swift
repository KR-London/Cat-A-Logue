import ComposableArchitecture
import SwiftUI

#if DEBUG
import ImageIO
import UniformTypeIdentifiers
#endif

/// The catalogue: every neighbourhood animal as a grid of tappable cards. Each card pushes a detail
/// screen via the navigation stack owned by ``AppFeature``.
struct CatalogueGridView: View {
    let animals: IdentifiedArrayOf<Animal>
    let catalogueKind: CatalogueKind
    /// Called once the user confirms deletion of an entry.
    var onDelete: (Animal) -> Void = { _ in }

    /// The entry a pending long-press deletion refers to; drives the confirmation dialog.
    @State private var animalPendingDeletion: Animal?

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
                ForEach(animals) { animal in
                    NavigationLink(
                        state: AppFeature.Path.State.detail(
                            AnimalDetailFeature.State(animal: animal, catalogueKind: catalogueKind)
                        )
                    ) {
                        AnimalCardView(animal: animal, catalogueKind: catalogueKind)
                            .contentShape(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .onLongPressGesture { animalPendingDeletion = animal }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Layout.horizontalPadding)
            .padding(.vertical, Layout.verticalPadding)
        }
        .confirmationDialog(
            "Delete \(animalPendingDeletion?.name ?? "")?",
            isPresented: Binding(
                get: { animalPendingDeletion != nil },
                set: { if !$0 { animalPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: animalPendingDeletion
        ) { animal in
            Button("Delete", role: .destructive) { onDelete(animal) }
            Button("Cancel", role: .cancel) {}
        } message: { animal in
            Text("This removes \(animal.name) and \(animal.sightingCount) sighting\(animal.sightingCount == 1 ? "" : "s") from your catalogue. This can't be undone.")
        }
    }
}

#if DEBUG
extension Animal {
    /// Sample entries whose cover photos span several aspect ratios, so previews exercise the
    /// aspect-fill cropping rather than a placeholder. Photo file names map to ``previewPhotos``.
    static func previewSamples() -> IdentifiedArrayOf<Animal> {
        let specs: [(name: String, breed: String, file: String, stats: AnimalStats)] = [
            ("Whiskers", "Tabby", "landscape.jpg", AnimalStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 4)),
            ("Mr. Fluffington the Third", "Maine Coon", "portrait.jpg", AnimalStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8)),
            ("Cleo", "", "square.jpg", AnimalStats(cuteness: 6, shyness: 9, huntingSkill: 8, grumpiness: 2)),
            ("Salem", "British Shorthair", "panorama.jpg", AnimalStats(cuteness: 7, shyness: 4, huntingSkill: 6, grumpiness: 9)),
            ("Biscuit", "Ragdoll", "tall.jpg", AnimalStats(cuteness: 10, shyness: 5, huntingSkill: 3, grumpiness: 1)),
        ]
        let animals = specs.enumerated().map { index, spec in
            Animal(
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
        return IdentifiedArray(uniqueElements: animals)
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
    prepareDependencies { $0.animalStore.loadImage = { name in Animal.previewPhotos[name] ?? Data() } }
    return NavigationStack {
        CatalogueGridView(animals: Animal.previewSamples(), catalogueKind: .cats)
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
