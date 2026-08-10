import ComposableArchitecture
import SwiftUI

/// The catalogue: every neighbourhood cat as a grid of tappable cards. Each card pushes a detail
/// screen via the navigation stack owned by ``AppFeature``.
struct CatalogueGridView: View {
    let cats: IdentifiedArrayOf<Cat>

    private let cardSpacing: CGFloat = 16
    private let columns = [
        GridItem(.adaptive(minimum: 170, maximum: 220), spacing: 16, alignment: .top)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, alignment: .center, spacing: cardSpacing) {
                ForEach(cats) { cat in
                    NavigationLink(
                        state: AppFeature.Path.State.detail(CatDetailFeature.State(cat: cat))
                    ) {
                        CatCardView(cat: cat)
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, cardSpacing)
            .padding(.vertical, 12)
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
