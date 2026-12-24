import Foundation

/// Things that iron leaflets ask people to keep apart from iron.
enum AvoidItem: String, Codable, CaseIterable, Identifiable {
    case coffeeTea, dairy, calcium, antacid, thyroid, antibiotic

    var id: String { rawValue }

    /// Food and drink can be suggested up front. Medicines are off until the user turns them on.
    var isMedicine: Bool {
        switch self {
        case .coffeeTea, .dairy, .calcium: return false
        case .antacid, .thyroid, .antibiotic: return true
        }
    }

    /// Starting gap in minutes, always editable. Sources are in docs/leaflet-rules.md.
    /// `nil` means leaflets differ too much by medicine: the user has to enter the gap they were given.
    var startingGap: Int? {
        switch self {
        case .coffeeTea, .dairy, .calcium, .antacid: return 120
        case .thyroid: return 240
        case .antibiotic: return nil
        }
    }
}

/// How long to keep one item apart from iron, in both directions.
struct GapRule: Codable, Equatable, Identifiable {
    var item: AvoidItem
    var minutes: Int
    var on: Bool

    var id: String { item.rawValue }

    static let allowedMinutes = 30...720

    /// A rule counts only when it is on and has a gap.
    var isActive: Bool { on && minutes > 0 }

    static let starting: [GapRule] = AvoidItem.allCases.map {
        GapRule(item: $0, minutes: $0.startingGap ?? 0, on: !$0.isMedicine)
    }

    /// Adds rules for items that a saved list doesn't know yet, keeping the user's own values.
    static func completed(_ saved: [GapRule]) -> [GapRule] {
        AvoidItem.allCases.map { item in
            saved.first { $0.item == item } ?? GapRule(item: item, minutes: item.startingGap ?? 0, on: false)
        }
    }
}
