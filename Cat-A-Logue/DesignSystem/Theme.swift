import SwiftUI

/// The app's semantic colour roles.
///
/// Views reference these roles (e.g. `Theme.accent`, `Theme.background`) and never touch a raw
/// swatch, so the entire app can be re-skinned by pointing ``active`` at a different ``Palette``.
///
/// Swapping schemes is deliberately cheap — the app is built to change its look often:
/// ```swift
/// Theme.active = .sage    // ← the current scheme
/// Theme.active = .autumn  // ← the previous look, one line away
/// ```
/// Every role below simply forwards to the active palette, and each palette already handles
/// light/dark adaptation, so nothing else in the codebase has to know which scheme is live.
enum Theme {
    /// The scheme currently driving every colour in the app. Assign a different ``Palette`` to
    /// re-skin the whole UI in one line.
    static var active: Palette = .sage

    // MARK: Accents

    /// Primary brand/accent colour — use for the app tint, selected states, and key actions.
    static var accent: Color { active.accent }
    /// Secondary accent for supporting highlights.
    static var secondaryAccent: Color { active.secondaryAccent }

    // MARK: Backgrounds & surfaces

    /// The main screen background.
    static var background: Color { active.background }
    /// Grouped/secondary background sitting behind cards and sections.
    static var secondaryBackground: Color { active.secondaryBackground }
    /// A raised surface fill — cards, sheets, list rows.
    static var surface: Color { active.surface }

    // MARK: Text

    /// Primary text colour.
    static var primaryText: Color { active.primaryText }
    /// Secondary / subdued text.
    static var secondaryText: Color { active.secondaryText }

    // MARK: Lines & indicators

    /// Hairline separators and borders.
    static var separator: Color { active.separator }
    /// The filled portion of a stat bar / progress indicator.
    static var statFill: Color { active.statFill }
    /// The unfilled track behind a stat bar.
    static var statTrack: Color { active.statTrack }
}

extension Font {
    private static let catalogueFontName = "Catalogue-Regular"

    static func catalogue(size: CGFloat, relativeTo textStyle: Font.TextStyle = .body) -> Font {
        .custom(catalogueFontName, size: size, relativeTo: textStyle)
    }

    static var catalogueLargeTitle: Font { .catalogue(size: 42, relativeTo: .largeTitle) }
    static var catalogueBody: Font { .catalogue(size: 17, relativeTo: .body) }
    static var catalogueTitle: Font { .catalogue(size: 28, relativeTo: .title) }
    static var catalogueHeadline: Font { .catalogue(size: 17, relativeTo: .headline) }
    static var catalogueSubheadline: Font { .catalogue(size: 15, relativeTo: .subheadline) }
    static var catalogueFootnote: Font { .catalogue(size: 13, relativeTo: .footnote) }
    static var catalogueCaption: Font { .catalogue(size: 12, relativeTo: .caption) }
    static var catalogueCaption2: Font { .catalogue(size: 11, relativeTo: .caption2) }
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

/// Renders every semantic role for a given scheme, so palettes can be compared side by side.
private struct ThemePreview: View {
    let title: String
    let palette: Palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(palette.primaryText)
                ThemeSwatch(name: "accent", color: palette.accent)
                ThemeSwatch(name: "secondaryAccent", color: palette.secondaryAccent)
                ThemeSwatch(name: "background", color: palette.background)
                ThemeSwatch(name: "secondaryBackground", color: palette.secondaryBackground)
                ThemeSwatch(name: "surface", color: palette.surface)
                ThemeSwatch(name: "primaryText", color: palette.primaryText)
                ThemeSwatch(name: "secondaryText", color: palette.secondaryText)
                ThemeSwatch(name: "separator", color: palette.separator)
                ThemeSwatch(name: "statFill", color: palette.statFill)
                ThemeSwatch(name: "statTrack", color: palette.statTrack)
            }
            .padding()
        }
        .background(palette.background)
    }
}

#Preview("Sage Theme") {
    ThemePreview(title: "Sage", palette: .sage)
}

#Preview("Autumn Theme") {
    ThemePreview(title: "Autumn", palette: .autumn)
}
#endif
