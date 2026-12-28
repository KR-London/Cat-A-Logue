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

    /// The animal detail screen — cover photo, editable profile, the stat editor, and the sightings
    /// list — inside a navigation stack, rendered to an image.
    static func animalDetail(
        animal: Animal,
        catalogueKind: CatalogueKind,
        images: [String: Data]
    ) async -> UIImage {
        await withSnapshotDependencies(images: images) {
            let store = Store(
                initialState: AnimalDetailFeature.State(animal: animal, catalogueKind: catalogueKind)
            ) {
                AnimalDetailFeature()
            }
            return await render(NavigationStack { AnimalDetailView(store: store) })
        }
    }

    /// The "New Sighting" capture sheet, after its analysis effect settles, rendered to an image.
    static func capture(
        imageData: Data,
        animals: IdentifiedArrayOf<Animal>,
        catalogueKind: CatalogueKind,
        images: [String: Data]
    ) async -> UIImage {
        await withSnapshotDependencies(images: images) {
            let store = Store(
                initialState: CaptureFeature.State(imageData: imageData, animals: animals, catalogueKind: catalogueKind)
            ) {
                CaptureFeature()
            }
            return await render(CaptureView(store: store))
        }
    }

    /// One sample catalogue entry. `coverWidth`/`coverHeight` deliberately span several aspect ratios
    /// (landscape, portrait, square, panorama, tall) so the grid exercises the cards' aspect-fill and
    /// cropping across differently-shaped source photos.
    private struct GridSpec {
        let name: String
        let breed: String
        let hue: Double
        let daysAgo: Int
        let coverWidth: Int
        let coverHeight: Int
        let stats: AnimalStats
    }

    /// The catalogue grid — several animal cards (cover photo, name/breed, "seen" label, sighting-count
    /// badge, and stat bars) laid out in the adaptive grid — inside a navigation stack, rendered at
    /// `size` (pass an iPhone or iPad size to see the adaptive column count change).
    static func catalogue(catalogueKind: CatalogueKind = .cats, size: CGSize = defaultSize) async -> UIImage {
        // Each entry's cover shape/hue, "seen" recency (whole days before now), and stats. The
        // sighting date is a FIXED delta before the current date, so the card's relative "Seen N days
        // ago" label renders identically on every run instead of drifting as real time passes.
        let specs: [GridSpec] = [
            GridSpec(name: "Whiskers", breed: "Tabby", hue: 0.08, daysAgo: 2, coverWidth: 1600, coverHeight: 900, stats: AnimalStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 4)),
            GridSpec(name: "Mr. Fluffington the Third", breed: "Maine Coon", hue: 0.55, daysAgo: 3, coverWidth: 900, coverHeight: 1600, stats: AnimalStats(cuteness: 8, shyness: 6, huntingSkill: 5, grumpiness: 8)),
            GridSpec(name: "Cleo", breed: "", hue: 0.33, daysAgo: 4, coverWidth: 1200, coverHeight: 1200, stats: AnimalStats(cuteness: 6, shyness: 9, huntingSkill: 8, grumpiness: 2)),
            GridSpec(name: "Salem", breed: "British Shorthair", hue: 0.78, daysAgo: 5, coverWidth: 2400, coverHeight: 700, stats: AnimalStats(cuteness: 7, shyness: 4, huntingSkill: 6, grumpiness: 9)),
            GridSpec(name: "Biscuit", breed: "Ragdoll", hue: 0.95, daysAgo: 6, coverWidth: 700, coverHeight: 1900, stats: AnimalStats(cuteness: 10, shyness: 5, huntingSkill: 3, grumpiness: 1)),
        ]

        var images: [String: Data] = [:]
        var animals: [Animal] = []
        for (index, spec) in specs.enumerated() {
            let fileName = "grid-\(index).jpg"
            images[fileName] = photo(width: spec.coverWidth, height: spec.coverHeight, hue: spec.hue)
            animals.append(
                Animal(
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
        let catalogueAnimals = IdentifiedArray(uniqueElements: animals)

        // Render the real `AppView`, not `CatalogueGridView` in a bare `NavigationStack`: the cards'
        // `NavigationLink(state:)` are only "presentable" inside the store-powered navigation stack
        // that `AppView` owns. Seeding the state (and stubbing `animalStore.load`) means the grid is
        // populated immediately and stays populated after `AppView`'s `.task` reloads it.
        var state = AppFeature.State()
        state.selectedCatalogueKind = catalogueKind
        state.animals = catalogueAnimals
        state.isLoading = false

        return await withDependencies {
            $0.animalStore.loadImage = { name in images[name] ?? fallbackPhoto }
            $0.animalStore.load = { _ in animals }
            $0.animalStore.loadEntryCount = { 0 }
            $0.purchases = .previewValue
        } operation: {
            let store = Store(initialState: state) { AppFeature() }
            return await render(AppView(store: store), size: size)
        }
    }

    /// The milestone gallery ceremony, already in its "walking" phase. The reducer only transitions
    /// out of `.intro` after a timed delay (`MilestoneGalleryFeature`'s `.task` case) that's longer
    /// than `render`'s settle window, so a freshly-constructed `.intro` state would never reach the
    /// interesting wall in time — starting pre-transitioned keeps the render deterministic instead of
    /// racing a timer. Two exhibits (grouped by animal) exercise the placard's "Spotted in…" flourish
    /// at two different place-name counts, plus the framed-painting/statue photo treatment.
    static func milestoneGallery() async -> UIImage {
        let images: [String: Data] = [
            "gallery-0.jpg": photo(width: 1200, height: 1500, hue: 0.08),
            "gallery-1.jpg": photo(width: 1500, height: 1200, hue: 0.15),
            "gallery-2.jpg": photo(width: 1200, height: 1200, hue: 0.55),
        ]
        let exhibits: [MilestoneGalleryFeature.State.Exhibit] = [
            MilestoneGalleryFeature.State.Exhibit(
                id: gridID(200),
                name: "Whiskers",
                photoFileNames: ["gallery-0.jpg", "gallery-1.jpg"],
                placeNames: ["Regent's Park", "Camden Lock"]
            ),
            MilestoneGalleryFeature.State.Exhibit(
                id: gridID(201),
                name: "Cleo",
                photoFileNames: ["gallery-2.jpg"],
                placeNames: []
            ),
        ]

        return await withSnapshotDependencies(images: images) {
            let store = Store(
                initialState: MilestoneGalleryFeature.State(
                    catalogueKind: .cats,
                    milestone: 10,
                    exhibits: exhibits,
                    phase: .walking
                )
            ) {
                MilestoneGalleryFeature()
            }
            return await render(MilestoneGalleryView(store: store))
        }
    }

    // MARK: - Internals

    /// Runs `body` with the deterministic dependencies the screens reach for: an in-memory photo
    /// store plus stubbed image-analysis and location clients so the capture flow settles to a fixed
    /// state. `@Dependency` captures the current values when each view is initialised, so building
    /// the views inside this scope is what makes the overrides stick.
    private static func withSnapshotDependencies<T>(images: [String: Data], _ body: () async -> T) async -> T {
        await withDependencies {
            $0.animalStore.loadImage = { name in images[name] ?? fallbackPhoto }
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
        // Apply the app-wide tint here so screens hosted in isolation (detail, capture) match how
        // they look in the running app, where they inherit `AppView`'s tint.
        let controller = UIHostingController(rootView: view.tint(Theme.accent))
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.overrideUserInterfaceStyle = .light

        let window = UIWindow(frame: controller.view.frame)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()

        // Let async work run *without* churning layout: repeatedly forcing layout recycles lazy
        // container cells (e.g. `LazyVGrid` in the catalogue), which cancels their `.task` photo
        // loads before they finish and leaves placeholder paws. Awaiting yields the main thread so
        // the `.task`s and store effects complete on the run loop; we lay out once more at the end.
        for _ in 0..<10 {
            try? await Task.sleep(nanoseconds: 120_000_000) // 120ms × 10 ≈ 1.2s
        }
        controller.view.layoutIfNeeded()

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
