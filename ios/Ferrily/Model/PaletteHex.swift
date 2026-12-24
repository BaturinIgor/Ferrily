import Foundation

/// Every color of the app as numbers, so tests can check contrast in both themes.
enum PaletteHex {
    struct Pair { let light: UInt32; let dark: UInt32 }

    static let bg = Pair(light: 0xF6F1EC, dark: 0x120E0D)
    static let card = Pair(light: 0xFFFFFF, dark: 0x201A18)
    static let ink = Pair(light: 0x2A1A15, dark: 0xF6EDE8)
    static let muted = Pair(light: 0x6D5A52, dark: 0xB8A59C)
    static let line = Pair(light: 0xEADFD7, dark: 0x3A302C)
    static let accent = Pair(light: 0xA8391A, dark: 0xFF9A73)
    static let accentSoft = Pair(light: 0xFBE6DC, dark: 0x3D231A)
    /// Behind white text.
    static let fill = Pair(light: 0xA8391A, dark: 0xB4421F)
    static let good = Pair(light: 0x3A6B45, dark: 0x8FCB9B)
    static let goodSoft = Pair(light: 0xE3F0E5, dark: 0x1E3224)
    static let idle = Pair(light: 0xB9A99F, dark: 0x6E5F58)
}

/// Colors of the hero at the top of Today. White text sits on all of them.
enum DialTheme: String, CaseIterable, Identifiable, Codable {
    case ember, berry, forest, ocean
    var id: String { rawValue }

    /// Dark top, middle and warm bottom of the background.
    var colors: [UInt32] {
        switch self {
        case .ember: return [0x3B100E, 0x7E2415, 0xB8461F]
        case .berry: return [0x2C0F2B, 0x6B1F4E, 0xA83A5E]
        case .forest: return [0x0E2420, 0x1F4A3A, 0x3F7350]
        case .ocean: return [0x0C1C33, 0x1C4468, 0x2F6F8F]
        }
    }

    /// The part of the ring to keep clear, bright on the background.
    var glow: [UInt32] {
        switch self {
        case .ember: return [0xFFB36B, 0xFF7A45]
        case .berry: return [0xFFC0D0, 0xFF7FA6]
        case .forest: return [0xE3EFA0, 0x9BD37A]
        case .ocean: return [0xC9F2F5, 0x73C8E6]
        }
    }

    /// Ember is free; the rest come with Plus.
    var isFree: Bool { self == .ember }
}

/// WCAG contrast ratio of two sRGB colors.
enum Contrast {
    static func ratio(_ a: UInt32, _ b: UInt32) -> Double {
        let x = luminance(a), y = luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    private static func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let c = Double((hex >> shift) & 0xFF) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }
}
