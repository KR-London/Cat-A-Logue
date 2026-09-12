import SwiftUI

/// Read-only display of an animal's four Top-Trumps stats as labelled bars.
struct StatBarsView: View {
    let stats: AnimalStats
    let catalogueKind: CatalogueKind
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 8) {
            ForEach(AnimalStats.Attribute.allCases) { attribute in
                StatBar(
                    attribute: attribute,
                    value: stats[attribute],
                    catalogueKind: catalogueKind,
                    compact: compact
                )
            }
        }
    }
}

/// A single labelled stat bar (icon + title + fill proportional to value).
private struct StatBar: View {
    let attribute: AnimalStats.Attribute
    let value: Int
    let catalogueKind: CatalogueKind
    var compact: Bool

    private var fraction: Double {
        Double(value) / Double(AnimalStats.range.upperBound)
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: attribute.symbolName(for: catalogueKind))
                .font(compact ? .caption2 : .footnote)
                .foregroundStyle(Theme.accent)
                .frame(width: compact ? 14 : 18)

            if !compact {
                Text(attribute.title(for: catalogueKind))
                    .font(.catalogueFootnote)
                    .frame(width: 96, alignment: .leading)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.statTrack)
                    Capsule().fill(Theme.statFill).frame(width: proxy.size.width * fraction)
                }
            }
            .frame(height: compact ? 6 : 10)

            if !compact {
                Text("\(value)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 24, alignment: .trailing)
            }
        }
    }
}

/// Editable sliders for an animal's four stats.
struct StatEditorView: View {
    @Binding var stats: AnimalStats
    let catalogueKind: CatalogueKind

    var body: some View {
        VStack(spacing: 12) {
            ForEach(AnimalStats.Attribute.allCases) { attribute in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Label(
                            attribute.title(for: catalogueKind),
                            systemImage: attribute.symbolName(for: catalogueKind)
                        )
                        .font(.catalogueSubheadline)
                        Spacer()
                        Text("\(stats[attribute])")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(stats[attribute]) },
                            set: { stats[attribute] = Int($0.rounded()) }
                        ),
                        in: Double(AnimalStats.range.lowerBound)...Double(AnimalStats.range.upperBound),
                        step: 1
                    )
                }
            }
        }
    }
}
