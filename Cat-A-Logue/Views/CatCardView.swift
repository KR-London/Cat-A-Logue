import SwiftUI

/// A Top-Trumps style card summarising one cat: cover photo, name, sighting count, and stat bars.
struct CatCardView: View {
    let cat: Cat

    private enum Layout {
        static let cardHeight: CGFloat = 250
        static let imageHeight: CGFloat = 150
        static let cornerRadius: CGFloat = 8
        static let contentPadding: CGFloat = 10
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SightingImage(fileName: cat.coverPhotoFileName)
                .frame(height: Layout.imageHeight)
                .clipped()
                .overlay(alignment: .bottomLeading) { nameBanner }
                .overlay(alignment: .topTrailing) { sightingCountBadge }

            StatBarsView(stats: cat.stats, compact: true)
                .padding(Layout.contentPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Layout.cardHeight, alignment: .top)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous)
                .strokeBorder(.separator, lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.10), radius: 4, y: 2)
    }

    private var nameBanner: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(cat.name)
                .font(.headline)
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)

            if !cat.breed.isEmpty {
                Text(cat.breed)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            if let lastSeen = cat.lastSeen {
                Text("Seen \(lastSeen.formatted(.relative(presentation: .named)))")
                    .font(.caption2)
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
        Label("\(cat.sightingCount)", systemImage: "camera.fill")
            .font(.caption2.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.thinMaterial, in: Capsule())
            .padding(8)
    }
}
