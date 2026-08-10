import ComposableArchitecture
import SwiftUI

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
    /// Sample entries for previews and snapshot tests.
    static func previewSamples() -> IdentifiedArrayOf<Cat> {
        [
            Cat(id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!, name: "Whiskers", breed: "Tabby",
                stats: CatStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 4)),
            Cat(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, name: "Mr. Fluffington the Third", breed: "Maine Coon",
                stats: CatStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8)),
            Cat(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, name: "Cleo", breed: "",
                stats: CatStats(cuteness: 6, shyness: 9, huntingSkill: 8, grumpiness: 2)),
            Cat(id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!, name: "Salem", breed: "British Shorthair",
                stats: CatStats(cuteness: 7, shyness: 4, huntingSkill: 6, grumpiness: 9)),
            Cat(id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!, name: "Biscuit", breed: "Ragdoll",
                stats: CatStats(cuteness: 10, shyness: 5, huntingSkill: 3, grumpiness: 1)),
        ]
    }
}

#Preview("Catalogue Grid") {
    NavigationStack {
        CatalogueGridView(cats: Cat.previewSamples(), catalogueKind: .cats)
    }
}
#endif

/// Shown when the catalogue is empty, nudging the user to photograph their first cat.
struct EmptyCatalogueView: View {
    var body: some View {
        ContentUnavailableView {
            Label("No cats yet", systemImage: "pawprint.circle")
        } description: {
            Text("Tap + to photograph your first neighbourhood cat.")
        }
    }
}
