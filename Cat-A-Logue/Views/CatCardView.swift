import SwiftUI

#if DEBUG
import ComposableArchitecture
import UIKit
#endif

@MainActor
/// A Top-Trumps style card summarising one animal: cover photo, name, sighting count, and stat bars.
struct AnimalCardView: View {
    let animal: Animal
    let catalogueKind: CatalogueKind

    /// A randomly chosen sighting photo used for the cover. Picked once when the card appears so it
    /// stays stable across SwiftUI's re-renders instead of flickering; falls back to the most recent
    /// sighting when there is nothing to pick from.
    @State private var displayedPhotoFileName: String?

    private enum Layout {
        static let imageHeight: CGFloat = 154
        static let cornerRadius: CGFloat = 8
        static let contentPadding: CGFloat = 10
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Fixed-size container with the photo as an overlay: this pins the cover to exactly
            // `imageHeight` so a non-square (e.g. landscape) photo aspect-fills and crops without its
            // intrinsic size leaking into — and overflowing — the card's height.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Layout.imageHeight)
                .overlay { SightingImage(fileName: displayedPhotoFileName ?? animal.coverPhotoFileName) }
                .clipped()
                .overlay(alignment: .bottomLeading) { nameBanner }
                .overlay(alignment: .topTrailing) { sightingCountBadge }
                .onAppear {
                    if displayedPhotoFileName == nil {
                        displayedPhotoFileName = animal.sightings.randomElement()?.photoFileName
                    }
                }

            StatBarsView(stats: animal.stats, catalogueKind: catalogueKind, compact: true)
                .padding(Layout.contentPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous)
                .strokeBorder(Theme.separator, lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.10), radius: 4, y: 2)
    }

    private var nameBanner: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(animal.name)
                .font(.catalogueHeadline)
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)

            if !animal.breed.isEmpty {
                Text(animal.breed)
                    .font(.catalogueCaption)
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            if let lastSeen = animal.lastSeen {
                Text("Seen \(lastSeen.formatted(.relative(presentation: .named)))")
                    .font(.catalogueCaption2)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [.black.opacity(0.65), .clear],
                startPoint: .bottom,
                endPoint: .top
            )
        )
    }

    private var sightingCountBadge: some View {
        Label("\(animal.sightingCount)", systemImage: "camera.fill")
            .font(.catalogueCaption2.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.thinMaterial, in: Capsule())
            .padding(8)
    }
}

#if DEBUG
//@MainActor
///// Renders a wide (16:9) reference photo so the cover's aspect-fill/crop can be eyeballed.
//private func landscapeCoverData() -> Data {
//    let size = CGSize(width: 1600, height: 900)
//    let renderer = UIGraphicsImageRenderer(size: size)
//    let image = renderer.image { context in
//        let cg = context.cgContext
//        UIColor.systemTeal.setFill()
//        cg.fill(CGRect(origin: .zero, size: size))
//        UIColor.white.withAlphaComponent(0.8).setStroke()
//        cg.setLineWidth(24)
//        cg.stroke(CGRect(origin: .zero, size: size).insetBy(dx: 40, dy: 40))
//        cg.move(to: .zero)
//        cg.addLine(to: CGPoint(x: 1600, y: 900))
//        cg.move(to: CGPoint(x: 1600, y: 0))
//        cg.addLine(to: CGPoint(x: 0, y: 900))
//        cg.strokePath()
//    }
//    return image.jpegData(compressionQuality: 0.9) ?? Data()
//}

//#Preview("Card – landscape cover") {
//    prepareDependencies { $0.animalStore.loadImage = { _ in landscapeCoverData() } }
//    let animal = Animal(
//        id: UUID(uuidString: "00000000-0000-0000-0000-0000000000AA")!,
//        name: "Whiskers",
//        breed: "Tabby",
//        stats: AnimalStats(cuteness: 9, shyness: 3, huntingSkill: 7, grumpiness: 4),
//        sightings: [
//            Sighting(id: UUID(uuidString: "00000000-0000-0000-0001-0000000000AA")!, date: Date(), photoFileName: "cover.jpg")
//        ]
//    )
//    return AnimalCardView(animal: animal, catalogueKind: .cats)
//        .frame(width: 180)
//        .padding()
//        .background(Color(.systemGroupedBackground))
//}
#endif
