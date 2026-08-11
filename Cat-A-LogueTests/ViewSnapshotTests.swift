import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import Cat_A_Logue

/// Image snapshot tests for the app's views, written with Swift Testing.
///
/// The `sightingImage*` cases feed real reference photos of different aspect ratios (landscape,
/// portrait, square, panorama, tall) through the app's real `SightingImage` view, proving it
/// aspect-fills and crops without distortion — the behaviour that keeps landscape covers from
/// blowing out a card's height. `catCard*` guard the card's own layout, including at large
/// Dynamic Type.
///
/// Snapshots are synchronous: `SightingImage(previewImage:)` supplies a decoded image up front so
/// there's no async store load to wait on. Reference PNGs live under
/// `__Snapshots__/ViewSnapshotTests/`; delete one and re-run to re-record.
@MainActor
struct ViewSnapshotTests {
    private var accessibilityTraits: UITraitCollection {
        UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
    }

    // MARK: - Aspect-fill photos (real reference images, varied aspect ratios)

    @Test func sightingImageLandscape() { assertAspectFill(width: 1600, height: 900, hue: 0.08) }
    @Test func sightingImagePortrait() { assertAspectFill(width: 900, height: 1600, hue: 0.55) }
    @Test func sightingImageSquare() { assertAspectFill(width: 1200, height: 1200, hue: 0.33) }
    @Test func sightingImagePanorama() { assertAspectFill(width: 2400, height: 700, hue: 0.78) }
    @Test func sightingImageTall() { assertAspectFill(width: 700, height: 1900, hue: 0.95) }

    // MARK: - Cat card

    @Test func catCard() {
        assertSnapshot(of: sampleCard(), as: .image(layout: .sizeThatFits))
    }

    @Test func catCardAccessibilityText() {
        assertSnapshot(of: sampleCard(), as: .image(layout: .sizeThatFits, traits: accessibilityTraits))
    }

    @Test func emptyCatalogue() {
        assertSnapshot(of: EmptyCatalogueView().frame(width: 320, height: 320), as: .image(layout: .sizeThatFits))
    }

    // MARK: - Helpers

    /// Renders the real `SightingImage` in a landscape card-cover frame so the crop of each source
    /// aspect ratio is visible, and asserts the snapshot. Image generation happens here (main actor,
    /// at run time) rather than at test-discovery time.
    private func assertAspectFill(
        width: Int,
        height: Int,
        hue: Double,
        fileID: StaticString = #fileID,
        file filePath: StaticString = #filePath,
        testName: String = #function,
        line: UInt = #line,
        column: UInt = #column
    ) {
        let view = SightingImage(previewImage: Image(uiImage: Self.referenceImage(width: width, height: height, hue: hue)))
            .frame(width: 200, height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding()
        assertSnapshot(
            of: view,
            as: .image(layout: .sizeThatFits),
            fileID: fileID,
            file: filePath,
            testName: testName,
            line: line,
            column: column
        )
    }

    private func sampleCard() -> some View {
        let cat = Cat(
            id: UUID(uuidString: "00000000-0000-0000-0000-0000000000AA")!,
            name: "Mr. Fluffington the Third",
            breed: "Maine Coon",
            stats: CatStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8)
        )
        return CatCardView(cat: cat, catalogueKind: .cats)
            .frame(width: 180)
            .padding()
    }

    /// A solid-hued image with a border and diagonals so cropping is obvious in the snapshot.
    private static func referenceImage(width: Int, height: Int, hue: Double) -> UIImage {
        let size = CGSize(width: width, height: height)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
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
    }
}
