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
}
#endif
