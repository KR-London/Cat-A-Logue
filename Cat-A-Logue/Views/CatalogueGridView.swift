import ComposableArchitecture
import SwiftUI

/// The catalogue: every neighbourhood cat as a grid of tappable cards. Each card pushes a detail
/// screen via the navigation stack owned by ``AppFeature``.
struct CatalogueGridView: View {
    let cats: IdentifiedArrayOf<Cat>
    let catalogueKind: CatalogueKind

    private enum Layout {
        static let minimumCardWidth: CGFloat = 160
        static let cardHeight: CGFloat = 260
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
                            .frame(maxWidth: .infinity)
                            .frame(height: Layout.cardHeight)
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                    .frame(height: Layout.cardHeight)
                }
            }
            .padding(.horizontal, Layout.horizontalPadding)
            .padding(.vertical, Layout.verticalPadding)
        }
    }
}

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
