import SwiftUI

/// A Top-Trumps style card summarising one cat: cover photo, name, sighting count, and stat bars.
struct CatCardView: View {
    let cat: Cat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SightingImage(fileName: cat.coverPhotoFileName)
                .frame(height: 140)
                .clipped()
                .overlay(alignment: .bottomLeading) { nameBanner }
                .overlay(alignment: .topTrailing) { sightingCountBadge }

            StatBarsView(stats: cat.stats, compact: true)
                .padding(10)
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.separator, lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
    }

    private var nameBanner: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(cat.name)
                .font(.headline)
                .foregroundStyle(.white)
            if !cat.breed.isEmpty {
                Text(cat.breed)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
            }
            if let lastSeen = cat.lastSeen {
                Text("Seen \(lastSeen.formatted(.relative(presentation: .named)))")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [.black.opacity(0.6), .clear],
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
