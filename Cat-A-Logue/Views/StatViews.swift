import SwiftUI

/// Read-only display of a cat's four Top-Trumps stats as labelled bars.
struct StatBarsView: View {
    let stats: CatStats
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 8) {
            ForEach(CatStats.Attribute.allCases) { attribute in
                StatBar(attribute: attribute, value: stats[attribute], compact: compact)
            }
        }
    }
}

/// A single labelled stat bar (icon + title + fill proportional to value).
private struct StatBar: View {
    let attribute: CatStats.Attribute
    let value: Int
    var compact: Bool

    private var fraction: Double {
        Double(value) / Double(CatStats.range.upperBound)
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: attribute.symbolName)
                .font(compact ? .caption2 : .footnote)
                .foregroundStyle(.tint)
                .frame(width: compact ? 14 : 18)

            if !compact {
                Text(attribute.title)
                    .font(.footnote)
                    .frame(width: 96, alignment: .leading)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(.tint).frame(width: proxy.size.width * fraction)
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

/// Editable sliders for a cat's four stats.
struct StatEditorView: View {
    @Binding var stats: CatStats

    var body: some View {
        VStack(spacing: 12) {
            ForEach(CatStats.Attribute.allCases) { attribute in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Label(attribute.title, systemImage: attribute.symbolName)
                            .font(.subheadline)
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
                        in: Double(CatStats.range.lowerBound)...Double(CatStats.range.upperBound),
                        step: 1
                    )
                }
            }
        }
    }
}
