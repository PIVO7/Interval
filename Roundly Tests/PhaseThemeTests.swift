import Testing
import Foundation
@testable import Roundly

@Suite("Phase themes")
struct PhaseThemeTests {
    /// WCAG contrast of white on a colour.
    private func whiteContrast(_ hex: UInt32) -> Double {
        let channels = [hex >> 16, hex >> 8, hex].map { channel in
            let value = Double(channel & 0xFF) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 1.05 / (0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2] + 0.05)
    }

    @Test("White timer text is readable on every theme", arguments: PhaseTheme.all)
    func contrast(theme: PhaseTheme) {
        for hex in [theme.workBase, theme.workDeep, theme.restBase, theme.restDeep, theme.finishedDeep] {
            #expect(whiteContrast(hex) >= 3, "\(theme.id): \(String(hex, radix: 16))")
        }
    }
}
