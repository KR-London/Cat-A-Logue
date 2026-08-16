import SwiftUI

/// The raw **Autumn** colour palette — warm, seasonal swatches the app's theme is built from.
///
/// These are literal hues. Prefer the semantic roles in ``Theme`` (e.g. `Theme.accent`,
/// `Theme.background`) at call sites, so a screen's meaning stays independent of the exact colour and
/// the whole look can be retuned in one place.
enum AutumnPalette {
    // MARK: Warm core

    /// Burnt orange — the signature autumn hue.
    static let pumpkin = Color(hex: "#D2691E")
    /// Terracotta / rust.
    static let rust = Color(hex: "#B7410E")
    /// Bright amber.
    static let amber = Color(hex: "#E8A33D")
    /// Deep gold.
    static let goldenrod = Color(hex: "#C9962B")
    /// Wine / oxblood red.
    static let maroon = Color(hex: "#7B2D26")

    // MARK: Earthy neutrals

    /// Moss / olive green.
    static let olive = Color(hex: "#6B6438")
    /// Chestnut brown.
    static let chestnut = Color(hex: "#5A3A22")
    /// Near-black roasted brown, for dark surfaces.
    static let espresso = Color(hex: "#2E2016")
    /// A slightly lifted espresso, for raised surfaces in dark mode.
    static let cocoa = Color(hex: "#3A2A1D")

    // MARK: Parchment neutrals (light surfaces)

    /// Parchment — the primary light background.
    static let cream = Color(hex: "#FBF3E4")
    /// Warm sand — grouped/secondary light background.
    static let sand = Color(hex: "#EFE2CA")
    /// Muted taupe — borders and subdued elements.
    static let taupe = Color(hex: "#B9A88C")
}
