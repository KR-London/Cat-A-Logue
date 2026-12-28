import ComposableArchitecture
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
/// blowing out a card's height. `animalCard*` guard the card's own layout, including at large
/// Dynamic Type.
///
/// The `*Screen` cases snapshot whole screens (many views composed together) — the animal detail
/// screen and the new-sighting capture sheet — driven by real Composable Architecture stores. The
/// store, its stub dependencies, and the rendering all live in the app module (`SnapshotScreens`),
/// which returns a finished `UIImage`; the test only asserts on it. That boundary matters: the TCA
/// packages are linked into both the app and this test bundle, so instantiating a live `Store` or
/// reading a `@Dependency` override from here resolves duplicated runtime symbols and either traps
/// or silently misses. See `SnapshotScreens` for the details.
///
/// Component snapshots are synchronous: `SightingImage(previewImage:)` supplies a decoded image up
/// front so there's no async store load to wait on. Reference PNGs live under
/// `__Snapshots__/ViewSnapshotTests/`; delete one and re-run to re-record.
@Suite(.serialized)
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

    // MARK: - Animal card

    @Test func animalCard() {
        assertSnapshot(of: sampleCard(), as: .image(layout: .sizeThatFits))
    }

    @Test func animalCardAccessibilityText() {
        assertSnapshot(of: sampleCard(), as: .image(layout: .sizeThatFits, traits: accessibilityTraits))
    }

    @Test func emptyCatalogue() {
        assertSnapshot(of: EmptyCatalogueView().frame(width: 320, height: 320), as: .image(layout: .sizeThatFits))
    }

    // MARK: - Full screens (many views composed together)

    /// The catalogue grid: several animal cards laid out on one screen, whose covers span a range of
    /// aspect ratios (landscape, portrait, square, panorama, tall). Recorded at both an iPhone and an
    /// iPad size to guard the adaptive column count. Each card's most-recent sighting is dated a fixed
    /// number of days before "now", so the relative "Seen N days ago" label is stable across runs.
    @Test(arguments: SnapshotDevice.all)
    func catalogueScreen(device: SnapshotDevice) async {
        let image = await SnapshotScreens.catalogue(catalogueKind: .cats, size: device.size)
        assertSnapshot(
            of: image,
            as: .image(precision: 0.99, perceptualPrecision: 0.98),
            named: device.name,
            testName: "catalogueScreen"
        )
    }

    /// The animal detail screen: cover photo, editable profile fields, the stat editor, and the
    /// sightings list — all in a navigation stack, driven by a real `AnimalDetailFeature` store.
    @Test func animalDetailScreen() async {
        let image = await SnapshotScreens.animalDetail(animal: detailAnimal(kind: .cats), catalogueKind: .cats, images: Self.screenImages)
        assertSnapshot(of: image, as: .image(precision: 0.99, perceptualPrecision: 0.98))
    }

    /// The same detail screen for the bird catalogue, exercising the catalogue-specific stat labels
    /// and icons ("Plumage", "Song", "Flight Skill", "Boldness").
    @Test func animalDetailScreenBirds() async {
        let image = await SnapshotScreens.animalDetail(animal: detailAnimal(kind: .birds), catalogueKind: .birds, images: Self.screenImages)
        assertSnapshot(of: image, as: .image(precision: 0.99, perceptualPrecision: 0.98))
    }

    /// The "New Sighting" capture sheet after analysis completes: the captured photo, the catalogue
    /// guess, the "which animal is this?" chooser, and the new-animal details form.
    @Test func newSightingScreen() async {
        let image = await SnapshotScreens.capture(
            imageData: Self.jpeg(width: 1200, height: 1600, hue: 0.55),
            animals: [],
            catalogueKind: .cats,
            images: Self.screenImages
        )
        assertSnapshot(of: image, as: .image(precision: 0.99, perceptualPrecision: 0.98))
    }

    /// The milestone gallery ceremony's walking phase: two exhibits grouped by animal, each with its
    /// own placard — one with the "Spotted in Regent's Park & Camden Lock" flourish, the other with
    /// no known locations — followed by their framed-painting/statue photos.
    @Test func milestoneGalleryScreen() async {
        let image = await SnapshotScreens.milestoneGallery()
        assertSnapshot(of: image, as: .image(precision: 0.99, perceptualPrecision: 0.98))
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
        let animal = Animal(
            id: UUID(uuidString: "00000000-0000-0000-0000-0000000000AA")!,
            name: "Mr. Fluffington the Third",
            breed: "Maine Coon",
            stats: AnimalStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8)
        )
        return AnimalCardView(animal: animal, catalogueKind: .cats)
            .frame(width: 180)
            .padding()
    }

    /// A sample animal (or bird) with a couple of dated, located sightings so the detail screen shows a
    /// cover photo, a populated stat editor, and multiple sighting rows.
    private func detailAnimal(kind: CatalogueKind) -> Animal {
        Animal(
            id: .mock(0xD1),
            name: kind == .birds ? "Robin" : "Mr. Fluffington the Third",
            breed: kind == .birds ? "European Robin" : "Maine Coon",
            stats: AnimalStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8),
            sightings: [
                Sighting(
                    id: .mock(0xD2),
                    date: Date(timeIntervalSince1970: 1_700_000_000),
                    photoFileName: "detail-cover.jpg",
                    placeName: "Regent's Park",
                    notes: "Napping on the garden wall"
                ),
                Sighting(
                    id: .mock(0xD3),
                    date: Date(timeIntervalSince1970: 1_699_000_000),
                    photoFileName: "detail-second.jpg",
                    placeName: "Baker Street"
                ),
            ]
        )
    }

    /// Photos keyed by the sighting file names used in ``detailAnimal(kind:)``.
    private static let screenImages: [String: Data] = [
        "detail-cover.jpg": jpeg(width: 1600, height: 900, hue: 0.08),
        "detail-second.jpg": jpeg(width: 1200, height: 1200, hue: 0.55),
    ]

    /// JPEG-encoded reference photo, for stores that hand back raw `Data`.
    private static func jpeg(width: Int, height: Int, hue: Double) -> Data {
        referenceImage(width: width, height: height, hue: hue).jpegData(compressionQuality: 0.9) ?? Data()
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

/// A device canvas (in points) for the parametrised full-screen snapshots, so a single test records
/// one reference per device.
struct SnapshotDevice: Sendable, CustomTestStringConvertible {
    let name: String
    let size: CGSize

    var testDescription: String { name }

    /// iPhone 15/16 Pro portrait.
    static let iPhone = SnapshotDevice(name: "iPhone", size: CGSize(width: 393, height: 852))
    /// iPad Pro 11" portrait.
    static let iPad = SnapshotDevice(name: "iPad", size: CGSize(width: 834, height: 1194))

    static let all: [SnapshotDevice] = [.iPhone, .iPad]
}
