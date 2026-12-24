import SwiftUI
import UIKit

/// Rust and cool paper: warm for iron and its window, blue-grey for everything else.
enum Palette {
    static let bg = pair(0xF1F3F6, 0x12151A)
    static let card = pair(0xFFFFFF, 0x1D222A)
    static let ink = pair(0x1B2230, 0xEBEEF3)
    static let muted = pair(0x566072, 0xA2ACBC)
    static let track = pair(0xDDE2EA, 0x323A46)
    /// Fills behind white text.
    static let rust = pair(0xA63D22, 0xB34A2D)
    /// Text and marks on `card`.
    static let rustText = pair(0x9A3519, 0xF09A7E)
    static let rustSoft = pair(0xF9E4DC, 0x43261D)

    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? uiColor(dark) : uiColor(light) })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct FilledButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Palette.rust.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
    }
}
