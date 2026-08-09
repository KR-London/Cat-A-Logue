import ComposableArchitecture
import SwiftUI

/// The catalogue: every neighbourhood cat as a grid of tappable cards. Each card pushes a detail
/// screen via the navigation stack owned by ``AppFeature``.
struct CatalogueGridView: View {
    let cats: IdentifiedArrayOf<Cat>

    private let columns = [GridItem(.adaptive(minimum: 160, maximum: 240), spacing: 16)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(cats) { cat in
                    NavigationLink(
                        state: AppFeature.Path.State.detail(CatDetailFeature.State(cat: cat))
                    ) {
                        CatCardView(cat: cat)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
    }
}

/// Shown when the catalogue is empty, nudging the user to photograph their first cat.
struct EmptyCatalogueView: View {
    var body: some View {
        ContentUnavailableView {
            Label("No cats yet", systemImage: "pawprint.circle")
        } description: {
            Text("Tap ＋ to photograph your first neighbourhood cat.")
        }
    }
}
