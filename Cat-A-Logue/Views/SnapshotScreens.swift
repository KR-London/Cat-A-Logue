#if DEBUG
import ComposableArchitecture
import SwiftUI
import UIKit

/// DEBUG-only helpers that render whole screens to images for the snapshot tests.
///
/// Everything here deliberately runs **inside the app module**. The Composable Architecture packages
/// (and their dependencies) are linked into both the app and the test bundle, so instantiating a
/// live `Store`, or reading a `@Dependency` override, from the test bundle resolves the wrong,
/// duplicated runtime symbols — the store trap crashes, and overrides silently miss. Creating the
/// store, injecting the stub dependencies, and rendering the view here keeps all of that on the
/// app's side of that boundary; the test only asserts on the returned `UIImage`.
@MainActor
enum SnapshotScreens {
    /// iPhone-sized portrait canvas, in points.
    static let defaultSize = CGSize(width: 393, height: 852)

    /// The cat detail screen — cover photo, editable profile, the stat editor, and the sightings
    /// list — inside a navigation stack, rendered to an image.
    static func catDetail(
        cat: Cat,
        catalogueKind: CatalogueKind,
        images: [String: Data]
    ) async -> UIImage {
        await withSnapshotDependencies(images: images) {
            let store = Store(
                initialState: CatDetailFeature.State(cat: cat, catalogueKind: catalogueKind)
            ) {
                CatDetailFeature()
            }
            return await render(NavigationStack { CatDetailView(store: store) })
        }
    }

    /// The "New Sighting" capture sheet, after its analysis effect settles, rendered to an image.
    static func capture(
        imageData: Data,
        cats: IdentifiedArrayOf<Cat>,
        catalogueKind: CatalogueKind,
        images: [String: Data]
    ) async -> UIImage {
        await withSnapshotDependencies(images: images) {
            let store = Store(
                initialState: CaptureFeature.State(imageData: imageData, cats: cats, catalogueKind: catalogueKind)
            ) {
                CaptureFeature()
            }
            return await render(CaptureView(store: store))
        }
    }

    /// The catalogue grid — several cat cards (cover photo, name/breed, "seen" label, sighting-count
    /// badge, and stat bars) laid out in the adaptive grid — inside a navigation stack.
    static func catalogue(catalogueKind: CatalogueKind = .cats) async -> UIImage {
        // Each entry's cover hue, "seen" recency (as whole days before now), and stats. The sighting
        // date is a FIXED delta before the current date, so the card's relative "Seen N days ago"
        // label renders identically on every run instead of drifting as real time passes.
        let specs: [(name: String, breed: String, hue: Double, daysAgo: Int, stats: CatStats)] = [
            ("Whiskers", "Tabby", 0.08, 2, CatStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 4)),
            ("Mr. Fluffington the Third", "Maine Coon", 0.55, 3, CatStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8)),
            ("Cleo", "", 0.33, 4, CatStats(cuteness: 6, shyness: 9, huntingSkill: 8, grumpiness: 2)),
            ("Salem", "British Shorthair", 0.78, 5, CatStats(cuteness: 7, shyness: 4, huntingSkill: 6, grumpiness: 9)),
            ("Biscuit", "Ragdoll", 0.95, 6, CatStats(cuteness: 10, shyness: 5, huntingSkill: 3, grumpiness: 1)),
        ]

        var images: [String: Data] = [:]
        var cats: [Cat] = []
        for (index, spec) in specs.enumerated() {
            let fileName = "grid-\(index).jpg"
            images[fileName] = photo(width: 1600, height: 900, hue: spec.hue)
            cats.append(
                Cat(
                    id: gridID(index),
                    name: spec.name,
                    breed: spec.breed,
                    stats: spec.stats,
                    sightings: [
                        Sighting(
                            id: gridID(100 + index),
                            date: Date().addingTimeInterval(-Double(spec.daysAgo) * 86_400),
                            photoFileName: fileName
                        )
                    ]
                )
            )
        }
        let catalogueCats = IdentifiedArray(uniqueElements: cats)

        return await withSnapshotDependencies(images: images) {
            await render(NavigationStack { CatalogueGridView(cats: catalogueCats, catalogueKind: catalogueKind) })
        }
    }

    // MARK: - Internals

    /// Runs `body` with the deterministic dependencies the screens reach for: an in-memory photo
    /// store plus stubbed image-analysis and location clients so the capture flow settles to a fixed
    /// state. `@Dependency` captures the current values when each view is initialised, so building
    /// the views inside this scope is what makes the overrides stick.
    private static func withSnapshotDependencies<T>(images: [String: Data], _ body: () async -> T) async -> T {
        await withDependencies {
            $0.catStore.loadImage = { name in images[name] ?? fallbackPhoto }
            $0.imageAnalysis = ImageAnalysisClient(
                featurePrint: { _ in Data([1]) },
                catFeaturePrint: { _ in Data([1]) },
                distance: { _, _ in 0 },
                classifyCatalogue: { _ in AnimalClassification(catalogueKind: .cats, confidence: 0.9) },
                containsCat: { _ in true }
            )
            $0.locationClient = LocationClient(currentLocation: { nil }, placeName: { _ in nil })
        } operation: {
            await body()
        }
    }

    /// Hosts a view in a live window at `size`, lets its async `.task` work settle, then captures the
    /// rendered hierarchy as an image.
    ///
    /// The settle loop `await`s rather than blocking the main thread with `RunLoop.run`: yielding
    /// returns control to the run loop so SwiftUI's `.task` and the store's effects (e.g. the capture
    /// screen's photo analysis) can actually make progress before we capture pixels.
    private static func render(_ view: some View, size: CGSize = defaultSize) async -> UIImage {
        let controller = UIHostingController(rootView: view)
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.overrideUserInterfaceStyle = .light

        let window = UIWindow(frame: controller.view.frame)
        window.rootViewController = controller
        window.makeKeyAndVisible()

        for _ in 0..<20 {
            try? await Task.sleep(nanoseconds: 30_000_000) // 30ms
            controller.view.setNeedsLayout()
            controller.view.layoutIfNeeded()
        }

        let image = UIGraphicsImageRenderer(bounds: controller.view.bounds).image { _ in
            controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true)
        }

        window.isHidden = true
        window.rootViewController = nil
        return image
    }

    /// Stand-in photo returned for any file name the caller didn't supply.
    private static let fallbackPhoto: Data = {
        let size = CGSize(width: 1200, height: 1200)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.systemGray4.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }.jpegData(compressionQuality: 0.9) ?? Data()
    }()

    /// A JPEG-encoded, solid-hued reference photo with a border and diagonals, so aspect-fill crops
    /// are obvious in the snapshot.
    private static func photo(width: Int, height: Int, hue: Double) -> Data {
        let size = CGSize(width: width, height: height)
        return UIGraphicsImageRenderer(size: size).image { context in
            let cg = context.cgContext
            UIColor(hue: CGFloat(hue), saturation: 0.55, brightness: 0.9, alpha: 1).setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            UIColor.white.withAlphaComponent(0.7).setStroke()
            cg.setLineWidth(CGFloat(min(width, height)) * 0.03)
            cg.stroke(CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 20))
            cg.move(to: .zero); cg.addLine(to: CGPoint(x: width, y: height))
            cg.move(to: CGPoint(x: width, y: 0)); cg.addLine(to: CGPoint(x: 0, y: height))
            cg.strokePath()
        }.jpegData(compressionQuality: 0.9) ?? Data()
    }

    /// A deterministic UUID for the sample catalogue entries.
    private static func gridID(_ value: Int) -> UUID {
        UUID(uuidString: "00000000-0000-0000-0000-\(String(format: "%012x", value))")!
    }
}
#endif
