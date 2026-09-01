import SwiftUI

/// A complete, swappable colour scheme.
///
/// A `Palette` fully defines every semantic role the UI needs, already adapted for light and dark
/// appearance. Because a scheme is just a value, re-skinning the whole app is a one-liner — assign a
/// different palette to ``Theme/active``. To add a new look, declare another `static let` below and
/// map the raw swatches onto the roles; no view or `Theme` code needs to change.
///
/// Views should never read a `Palette` directly — they go through the semantic roles on ``Theme``.
struct Palette {
    // MARK: Accents

    /// Primary brand/accent colour — app tint, selected states, key actions.
    let accent: Color
    /// Secondary accent for supporting highlights.
    let secondaryAccent: Color

    // MARK: Backgrounds & surfaces

    /// The main screen background.
    let background: Color
    /// Grouped/secondary background behind cards and sections.
    let secondaryBackground: Color
    /// A raised surface fill — cards, sheets, list rows.
    let surface: Color

    // MARK: Text

    /// Primary text colour.
    let primaryText: Color
    /// Secondary / subdued text.
    let secondaryText: Color

    // MARK: Lines & indicators

    /// Hairline separators and borders.
    let separator: Color
    /// The filled portion of a stat bar / progress indicator.
    let statFill: Color
    /// The unfilled track behind a stat bar.
    let statTrack: Color
}

// MARK: - Sage scheme

/// Raw swatches for the **Sage** palette — a calm, botanical set of four brand hues, plus a handful
/// of derived deeps needed for readable text and a convincing dark mode.
private enum SageSwatches {
    // The four brand colours.

    /// Warm off-white — the page.
    static let paper = Color(hex: "#F7F4ED")
    /// Pale sage — soft, cool surfaces.
    static let mist = Color(hex: "#C7D3C0")
    /// Sage green — the botanical identity hue.
    static let sage = Color(hex: "#8FA28A")
    /// Warm gold / camel — the one warm note, used to make things pop.
    ///
    /// Deepened well past the original pale camel (#C8A96B, ~0.46 luminance) so it stays legible even
    /// as *button text* on white: because ``Theme/accent`` is the app-wide `.tint`, this colour draws
    /// confirmation-dialog and toolbar button labels, which sit on near-white material and therefore
    /// need WCAG's 4.5:1 text-contrast — not just the 3:1 asked of the stat-bar fill. A warm gold only
    /// clears 4.5:1 on white once it's this dark; this deep amber reads at ~5.9:1 on white, ~5.3:1 on
    /// the paper background, while keeping the "one warm note" identity.
    static let camel = Color(hex: "#8A5A00")

    // Derived deeps (not brand colours, but built from the same family so the scheme reads as one).

    /// Near-black pine — primary text on light surfaces.
    static let pine = Color(hex: "#223026")
    /// Muted deep sage — secondary text on light surfaces.
    static let sageDeep = Color(hex: "#55684F")
    /// Softly lifted near-white — raised surfaces in light mode.
    static let linen = Color(hex: "#FDFCF8")
    /// Pale sage — the unfilled stat-bar track in light mode. Kept much lighter than ``mist`` so the
    /// deepened ``camel`` fill separates from it at ≥3:1 (mist itself sat too close to the gold fill).
    static let trackLight = Color(hex: "#E4EADD")

    /// Darkest forest — the dark-mode page.
    static let forest = Color(hex: "#1B231D")
    /// Dark moss — grouped background in dark mode.
    static let moss = Color(hex: "#26332A")
    /// Lifted fern — raised surfaces in dark mode.
    static let fern = Color(hex: "#2F3E2E")
    /// Dark stat-bar track.
    static let track = Color(hex: "#384A39")

    /// Brightened camel — accent in dark mode, where the light gold would read as muddy.
    static let camelBright = Color(hex: "#D6B87C")
    /// Brightened sage — secondary accent in dark mode.
    static let sageBright = Color(hex: "#A8BAA2")
}

extension Palette {
    /// **Sage** — cool botanical greens with a single warm gold accent.
    ///
    /// The attitude here: the app is green, so the *obvious* move would be a green accent. Instead the
    /// lone warm hue — camel gold — takes the accent role and does the pointing, popping against the
    /// cool sage surfaces. Sage green steps back to a supporting/identity role, pale mist carries the
    /// surfaces, and warm paper is the page. Warmth leads; green frames.
    static let sage = Palette(
        // Camel gold leads. Sage green supports.
        accent: Color(light: SageSwatches.camel, dark: SageSwatches.camelBright),
        secondaryAccent: Color(light: SageSwatches.sage, dark: SageSwatches.sageBright),

        // Paper page, misty surfaces — cool and quiet so the gold has room to shout.
        background: Color(light: SageSwatches.paper, dark: SageSwatches.forest),
        secondaryBackground: Color(light: SageSwatches.mist, dark: SageSwatches.moss),
        surface: Color(light: SageSwatches.linen, dark: SageSwatches.fern),

        // Text is deep pine, not neutral black — it keeps the whole screen in the green family.
        primaryText: Color(light: SageSwatches.pine, dark: SageSwatches.paper),
        secondaryText: Color(light: SageSwatches.sageDeep, dark: SageSwatches.mist),

        separator: Color(light: SageSwatches.sage.opacity(0.45), dark: SageSwatches.sage.opacity(0.3)),
        statFill: Color(light: SageSwatches.camel, dark: SageSwatches.camelBright),
        statTrack: Color(light: SageSwatches.trackLight, dark: SageSwatches.track)
    )
}

// MARK: - Autumn scheme

/// Raw swatches for the **Autumn** palette — warm, seasonal hues (the app's original look), kept as a
/// second scheme so switching back is a one-liner.
private enum AutumnSwatches {
    static let pumpkin = Color(hex: "#D2691E")
    static let rust = Color(hex: "#B7410E")
    static let amber = Color(hex: "#E8A33D")
    static let goldenrod = Color(hex: "#C9962B")
    static let olive = Color(hex: "#6B6438")
    static let chestnut = Color(hex: "#5A3A22")
    static let espresso = Color(hex: "#2E2016")
    static let cocoa = Color(hex: "#3A2A1D")
    static let cream = Color(hex: "#FBF3E4")
    static let sand = Color(hex: "#EFE2CA")
    static let taupe = Color(hex: "#B9A88C")
}

extension Palette {
    /// **Autumn** — the original warm, seasonal look. Kept for easy switching.
    static let autumn = Palette(
        accent: Color(light: AutumnSwatches.pumpkin, dark: AutumnSwatches.amber),
        secondaryAccent: Color(light: AutumnSwatches.rust, dark: AutumnSwatches.goldenrod),
        background: Color(light: AutumnSwatches.cream, dark: AutumnSwatches.espresso),
        secondaryBackground: Color(light: AutumnSwatches.sand, dark: AutumnSwatches.chestnut),
        surface: Color(light: .white, dark: AutumnSwatches.cocoa),
        primaryText: Color(light: AutumnSwatches.espresso, dark: AutumnSwatches.cream),
        secondaryText: Color(light: AutumnSwatches.chestnut, dark: AutumnSwatches.taupe),
        separator: Color(light: AutumnSwatches.taupe.opacity(0.5), dark: AutumnSwatches.taupe.opacity(0.3)),
        statFill: Color(light: AutumnSwatches.pumpkin, dark: AutumnSwatches.amber),
        statTrack: Color(light: AutumnSwatches.sand, dark: AutumnSwatches.chestnut)
    )
}
