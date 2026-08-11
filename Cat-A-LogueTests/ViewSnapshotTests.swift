import ComposableArchitecture
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import Cat_A_Logue

/// Image snapshot tests for the app's views, written with Swift Testing.
///
/// Two things are guarded here:
///   * The catalogue cards must grow with Dynamic Type instead of overflowing a fixed height and
///     overlapping the row below — see `catalogueGrid*`.
///   * Photos must aspect-fill their frame (fill + crop, never distort) for any aspect ratio — see
///     `sightingImage*`, which feed real reference images that are portrait, landscape, square,
///     panorama and tall.
///
/// Snapshots are taken synchronously (`.image(layout:)`); the `SightingImage(previewImage:)`
/// initializer supplies decoded images up front so no async store load is needed. Reference PNGs
/// live under `__Snapshots__/ViewSnapshotTests/`; delete one and re-run to re-record.
@MainActor
struct ViewSnapshotTests {
    private let device: ViewImageConfig = .iPhone13

    private var accessibilityTraits: UITraitCollection {
        UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
    }

    // MARK: - Aspect-fill photos

    @Test(arguments: Fixture.aspectRatios)
    func sightingImage(_ sample: Fixture.AspectSample) {
        // A landscape card-cover frame so cropping of each aspect ratio is visible.
        let view = SightingImage(previewImage: sample.image)
            .frame(width: 200, height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding()
        assertSnapshot(
            of: view,
            as: .image(layout: .sizeThatFits),
            named: sample.name
        )
    }

    // MARK: - Cat card

    @Test func catCard() {
        let view = CatCardView(cat: Fixture.cats[1], catalogueKind: .cats)
            .frame(width: 180)
            .padding()
        assertSnapshot(of: view, as: .image(layout: .sizeThatFits))
    }

    @Test func catCardAccessibilityText() {
        let view = CatCardView(cat: Fixture.cats[1], catalogueKind: .cats)
            .frame(width: 180)
            .padding()
        assertSnapshot(of: view, as: .image(layout: .sizeThatFits, traits: accessibilityTraits))
    }

    // MARK: - Catalogue grid (overlap regression)

    @Test func catalogueGrid() {
        let store = Store(initialState: AppFeature.State()) { AppFeature() }
        let view = CatalogueGridHarness(cats: Fixture.cats, store: store)
        assertSnapshot(of: view, as: .image(layout: .device(config: device)))
    }

    /// Regression guard: at accessibility text sizes cards grow to fit rather than overlapping.
    @Test func catalogueGridAccessibilityText() {
        let store = Store(initialState: AppFeature.State()) { AppFeature() }
        let view = CatalogueGridHarness(cats: Fixture.cats, store: store)
        assertSnapshot(of: view, as: .image(layout: .device(config: device), traits: accessibilityTraits))
    }

    @Test func emptyCatalogue() {
        assertSnapshot(of: EmptyCatalogueView(), as: .image(layout: .device(config: device)))
    }
}

/// Hosts ``CatalogueGridView`` inside a store-powered `NavigationStack`, which TCA's
/// `NavigationLink(state:)` requires in order to render.
@MainActor
private struct CatalogueGridHarness: View {
    let cats: IdentifiedArrayOf<Cat>
    @Bindable var store: StoreOf<AppFeature>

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

// MARK: - Fixtures

/// Sample data backed by generated reference photos spanning several aspect ratios.
enum Fixture {
    struct AspectSample: CustomTestStringConvertible {
        let name: String
        let image: Image
        var testDescription: String { name }
    }

    /// A spread of aspect ratios so the aspect-fill snapshots prove cropping in every direction.
    static let aspectRatios: [AspectSample] = [
        AspectSample(name: "landscape", image: image(width: 1600, height: 900, hue: 0.08)),
        AspectSample(name: "portrait", image: image(width: 900, height: 1600, hue: 0.55)),
        AspectSample(name: "square", image: image(width: 1200, height: 1200, hue: 0.33)),
        AspectSample(name: "panorama", image: image(width: 2400, height: 700, hue: 0.78)),
        AspectSample(name: "tall", image: image(width: 700, height: 1900, hue: 0.95)),
    ]

    static let cats: IdentifiedArrayOf<Cat> = {
        let specs: [(name: String, breed: String, stats: CatStats)] = [
            ("Whiskers", "Tabby", CatStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 4)),
            ("Mr. Fluffington the Third", "Maine Coon", CatStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8)),
            ("Cleo", "", CatStats(cuteness: 6, shyness: 9, huntingSkill: 8, grumpiness: 2)),
            ("Salem", "British Shorthair", CatStats(cuteness: 7, shyness: 4, huntingSkill: 6, grumpiness: 9)),
            ("Biscuit", "Ragdoll", CatStats(cuteness: 10, shyness: 5, huntingSkill: 3, grumpiness: 1)),
        ]
        let cats = specs.enumerated().map { index, spec in
            Cat(
                id: UUID(uuidString: "00000000-0000-0000-0000-\(String(format: "%012x", index))")!,
                name: spec.name,
                breed: spec.breed,
                stats: spec.stats
            )
        }
        return IdentifiedArray(uniqueElements: cats)
    }()

    /// Draws a solid-hued image with a border and diagonals so cropping is obvious in snapshots.
    static func image(width: Int, height: Int, hue: Double) -> Image {
        let size = CGSize(width: width, height: height)
        let renderer = UIGraphicsImageRenderer(size: size)
        let uiImage = renderer.image { context in
            let cg = context.cgContext
            UIColor(hue: CGFloat(hue), saturation: 0.55, brightness: 0.9, alpha: 1).setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            UIColor.white.withAlphaComponent(0.7).setStroke()
            cg.setLineWidth(CGFloat(min(width, height)) * 0.03)
            cg.stroke(CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 20))
            cg.move(to: .zero)
            cg.addLine(to: CGPoint(x: width, y: height))
            cg.move(to: CGPoint(x: width, y: 0))
            cg.addLine(to: CGPoint(x: 0, y: height))
            cg.strokePath()
        }
        return Image(uiImage: uiImage)
    }
}
