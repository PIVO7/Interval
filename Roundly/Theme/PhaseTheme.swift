import SwiftUI

/// A curated work/rest colour pairing for the active workout screen — a Pro
/// feature. Each phase renders a two-stop gradient (`base → deep`).
///
/// Contrast note: white timer numerals and labels sit over these gradients, so
/// every stop has at least 3:1 contrast with white — the WCAG minimum for large
/// text, checked in `PhaseThemeTests`. The smaller text at the top and bottom
/// gets an extra scrim in `ActiveTrainingView`.
///
/// Presets only — no free colour picker — so every combination stays on-brand
/// and within the contrast envelope above. Most pairs follow the "warm = work,
/// cool = rest" exercise convention; `indigo` inverts it for variety.
struct PhaseTheme: Identifiable, Hashable, Sendable {
    let id: String
    /// Display name for the picker; the Dutch name is the String Catalog key.
    let nameKey: String
    var name: String { String(localized: String.LocalizationValue(nameKey)) }
    let workBase: UInt32
    let workDeep: UInt32
    let restBase: UInt32
    let restDeep: UInt32
    /// Bottom stop of the celebration gradient on the finished screen; the top
    /// stop reuses `restDeep` so the finish reads as a deepened "rest".
    let finishedDeep: UInt32

    var workColors: [Color] { [Color(hex: workBase), Color(hex: workDeep)] }
    var restColors: [Color] { [Color(hex: restBase), Color(hex: restDeep)] }
    var finishedColors: [Color] { [Color(hex: restDeep), Color(hex: finishedDeep)] }

    /// Small diagonal swatch gradients for the picker UI.
    var workSwatch: LinearGradient {
        LinearGradient(colors: workColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var restSwatch: LinearGradient {
        LinearGradient(colors: restColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension PhaseTheme {
    /// The default, and the only theme for free users.
    static let coral = PhaseTheme(
        id: "coral", nameKey: "Koraal",
        workBase: 0xD97963, workDeep: 0xC76A48,
        restBase: 0x8A9880, restDeep: 0x5B8071,
        finishedDeep: 0x3D6353
    )

    static let sunset = PhaseTheme(
        id: "sunset", nameKey: "Zonsondergang",
        workBase: 0xD27F4E, workDeep: 0xD06E33,
        restBase: 0x8E7BB5, restDeep: 0x584A86,
        finishedDeep: 0x3C3160
    )

    static let magma = PhaseTheme(
        id: "magma", nameKey: "Magma",
        workBase: 0xEC6A57, workDeep: 0xC8412F,
        restBase: 0x7E93B2, restDeep: 0x4C5F7C,
        finishedDeep: 0x35465E
    )

    static let berry = PhaseTheme(
        id: "berry", nameKey: "Bessen",
        workBase: 0xDF718D, workDeep: 0xBE4A69,
        restBase: 0x54A09A, restDeep: 0x357E79,
        finishedDeep: 0x24524E
    )

    static let amber = PhaseTheme(
        id: "amber", nameKey: "Amber",
        workBase: 0xC08841, workDeep: 0xCC8527,
        restBase: 0x769D7B, restDeep: 0x507F58,
        finishedDeep: 0x345B3D
    )

    static let indigo = PhaseTheme(
        id: "indigo", nameKey: "Indigo",
        workBase: 0x7C88DE, workDeep: 0x4E5BBE,
        restBase: 0xBF8487, restDeep: 0xC06E76,
        finishedDeep: 0x8A4C55
    )

    /// All selectable themes, in picker order. `coral` first as the default.
    static let all: [PhaseTheme] = [coral, sunset, magma, berry, amber, indigo]

    static let `default`: PhaseTheme = coral

    /// Resolve a stored id back to a theme, falling back to the default if the
    /// id is unknown (e.g. a theme removed in a future version).
    static func theme(id: String) -> PhaseTheme {
        all.first { $0.id == id } ?? .default
    }
}
