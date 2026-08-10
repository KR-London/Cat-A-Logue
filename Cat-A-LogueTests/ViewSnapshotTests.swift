import ComposableArchitecture
import SnapshotTesting
import SwiftUI
import Testing

@testable import Cat_A_Logue

/// Image snapshot tests for the app's views, written with Swift Testing.
///
/// These guard visual regressions — most importantly the catalogue grid, whose cards previously
/// overlapped at large Dynamic Type sizes because they were pinned to a fixed height. The
/// `accessibilityExtraExtraExtraLarge` cases are the regression guard for that fix.
///
/// Reference images live next to this file under `__Snapshots__/ViewSnapshotTests/`. To (re)record
/// them, run once with `withSnapshotTesting(record: .all)` or delete the reference and re-run.
@MainActor
struct ViewSnapshotTests {
    private let device: ViewImageConfig = .iPhone13

    private var accessibilityTraits: UITraitCollection {
        UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
    }

    // MARK: - Catalogue grid

    @Test func catalogueGrid() {
        let store = Store(initialState: AppFeature.State()) { AppFeature() }
        let view = CatalogueGridHarness(cats: Cat.previewSamples(), store: store)
        assertSnapshot(of: view, as: .image(layout: .device(config: device)))
    }

    /// Regression guard: at accessibility text sizes the cards must grow to fit their content
    /// rather than overflowing and overlapping the row below.
    @Test func catalogueGridAccessibilityText() {
        let store = Store(initialState: AppFeature.State()) { AppFeature() }
        let view = CatalogueGridHarness(cats: Cat.previewSamples(), store: store)
        assertSnapshot(of: view, as: .image(layout: .device(config: device), traits: accessibilityTraits))
    }

    @Test func emptyCatalogue() {
        assertSnapshot(of: EmptyCatalogueView(), as: .image(layout: .device(config: device)))
    }

    // MARK: - Cat card

    @Test func catCard() {
        let view = CatCardView(cat: Cat.previewSamples()[0], catalogueKind: .cats)
            .frame(width: 180)
            .padding()
        assertSnapshot(of: view, as: .image(layout: .sizeThatFits))
    }

    @Test func catCardAccessibilityText() {
        let view = CatCardView(cat: Cat.previewSamples()[1], catalogueKind: .cats)
            .frame(width: 180)
            .padding()
        assertSnapshot(of: view, as: .image(layout: .sizeThatFits, traits: accessibilityTraits))
    }
}

/// Hosts ``CatalogueGridView`` inside a store-powered `NavigationStack`, which TCA's
/// `NavigationLink(state:)` requires in order to render.
@MainActor
private struct CatalogueGridHarness: View {
    let cats: IdentifiedArrayOf<Cat>
    @Bindable private var store = Store(initialState: AppFeature.State()) { AppFeature() }

    init(cats: IdentifiedArrayOf<Cat>) {
        self.cats = cats
    }

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            CatalogueGridView(cats: cats, catalogueKind: .cats)
        } destination: { store in
            switch store.case {
            case let .detail(detailStore):
                CatDetailView(store: detailStore)
            }
        }
    }
}
