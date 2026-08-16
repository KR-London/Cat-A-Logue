import SwiftUI

/// Semantic colour roles for the app, mapped onto the ``AutumnPalette``.
///
/// Views should reference these roles (e.g. `Theme.accent`, `Theme.background`) rather than raw
/// palette swatches, so the app can be re-themed by editing this one file. Every role adapts between
/// light and dark appearance via ``SwiftUI/Color/init(light:dark:)``.
enum Theme {
    // MARK: Accents

    /// Primary brand/accent colour — use for the app tint, selected states, and key actions.
    static let accent = Color(light: AutumnPalette.pumpkin, dark: AutumnPalette.amber)
    /// Secondary accent for supporting highlights.
    static let secondaryAccent = Color(light: AutumnPalette.rust, dark: AutumnPalette.goldenrod)

    // MARK: Backgrounds & surfaces

    /// The main screen background.
    static let background = Color(light: AutumnPalette.cream, dark: AutumnPalette.espresso)
    /// Grouped/secondary background sitting behind cards and sections.
    static let secondaryBackground = Color(light: AutumnPalette.sand, dark: AutumnPalette.chestnut)
    /// A raised surface fill — cards, sheets, list rows.
    static let surface = Color(light: .white, dark: AutumnPalette.cocoa)

    // MARK: Text

    /// Primary text colour.
    static let primaryText = Color(light: AutumnPalette.espresso, dark: AutumnPalette.cream)
    /// Secondary / subdued text.
    static let secondaryText = Color(light: AutumnPalette.chestnut, dark: AutumnPalette.taupe)

    // MARK: Lines & indicators

    /// Hairline separators and borders.
    static let separator = Color(light: AutumnPalette.taupe.opacity(0.5), dark: AutumnPalette.taupe.opacity(0.3))
    /// The filled portion of a stat bar / progress indicator.
    static let statFill = accent
    /// The unfilled track behind a stat bar.
    static let statTrack = Color(light: AutumnPalette.sand, dark: AutumnPalette.chestnut)
}

#if DEBUG
/// A single labelled swatch, used by the theme preview.
private struct ThemeSwatch: View {
    let name: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(color)
                .frame(width: 44, height: 44)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Theme.separator)
                )
            Text(name)
                .font(.subheadline.monospaced())
                .foregroundStyle(Theme.primaryText)
            Spacer()
        }
    }
}

#Preview("Autumn Theme") {
    ScrollView {
        VStack(alignment: .leading, spacing: 10) {
            ThemeSwatch(name: "accent", color: Theme.accent)
            ThemeSwatch(name: "secondaryAccent", color: Theme.secondaryAccent)
            ThemeSwatch(name: "background", color: Theme.background)
            ThemeSwatch(name: "secondaryBackground", color: Theme.secondaryBackground)
            ThemeSwatch(name: "surface", color: Theme.surface)
            ThemeSwatch(name: "primaryText", color: Theme.primaryText)
            ThemeSwatch(name: "secondaryText", color: Theme.secondaryText)
            ThemeSwatch(name: "separator", color: Theme.separator)
            ThemeSwatch(name: "statTrack", color: Theme.statTrack)
        }
        .padding()
    }
    .background(Theme.background)
}
#endif
