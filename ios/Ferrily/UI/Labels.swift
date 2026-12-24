import Foundation

// Names shown to the user. Stored values stay as raw values, so a language change never touches data.

extension AvoidItem {
    var label: String {
        switch self {
        case .coffeeTea: return String(localized: "Coffee or tea")
        case .dairy: return String(localized: "Milk and dairy")
        case .calcium: return String(localized: "Calcium, magnesium or zinc")
        case .antacid: return String(localized: "Antacid")
        case .thyroid: return String(localized: "Thyroid tablet")
        case .antibiotic: return String(localized: "Antibiotic")
        }
    }

    var symbol: String {
        switch self {
        case .coffeeTea: return "cup.and.saucer.fill"
        case .dairy: return "drop.fill"
        case .calcium: return "circle.hexagongrid.fill"
        case .antacid: return "flame.fill"
        case .thyroid: return "pills.fill"
        case .antibiotic: return "cross.vial.fill"
        }
    }
}

extension Schedule.Pattern {
    var label: String {
        switch self {
        case .everyDay: return String(localized: "Every day")
        case .everyOtherDay: return String(localized: "Every other day")
        case .weekdays: return String(localized: "Chosen days")
        }
    }
}

extension SideEffect {
    var label: String {
        switch self {
        case .constipation: return String(localized: "Constipation")
        case .nausea: return String(localized: "Nausea")
        case .stomachPain: return String(localized: "Stomach pain")
        case .diarrhea: return String(localized: "Diarrhea")
        case .darkStool: return String(localized: "Dark stools")
        case .metallicTaste: return String(localized: "Metallic taste")
        }
    }
}

enum SeverityLabel {
    static func text(_ severity: Int) -> String {
        switch severity {
        case 1: return String(localized: "Mild")
        case 2: return String(localized: "Moderate")
        default: return String(localized: "Severe")
        }
    }
}

extension BloodMarker {
    var label: String {
        switch self {
        case .ferritin: return String(localized: "Ferritin")
        case .hemoglobin: return String(localized: "Hemoglobin")
        case .saturation: return String(localized: "Transferrin saturation")
        case .iron: return String(localized: "Serum iron")
        case .tibc: return String(localized: "TIBC")
        case .crp: return String(localized: "CRP")
        }
    }
}

extension Feeling {
    var label: String {
        switch self {
        case .energy: return String(localized: "Energy")
        case .breath: return String(localized: "Breathing on stairs")
        case .focus: return String(localized: "Focus")
        case .sleep: return String(localized: "Sleep")
        case .legs: return String(localized: "Restless legs")
        }
    }

    var symbol: String {
        switch self {
        case .energy: return "bolt.fill"
        case .breath: return "lungs.fill"
        case .focus: return "scope"
        case .sleep: return "moon.fill"
        case .legs: return "figure.walk"
        }
    }
}

extension DialTheme {
    var label: String {
        switch self {
        case .ember: return String(localized: "Ember")
        case .berry: return String(localized: "Berry")
        case .forest: return String(localized: "Forest")
        case .ocean: return String(localized: "Ocean")
        }
    }
}

extension DayStatus {
    var label: String {
        switch self {
        case .taken: return String(localized: "Taken")
        case .partly: return String(localized: "Partly taken")
        case .skipped: return String(localized: "Skipped")
        case .missed: return String(localized: "Not logged")
        case .rest: return String(localized: "No iron planned")
        case .open: return String(localized: "Today")
        case .outside: return ""
        }
    }
}

enum MinuteLabel {
    /// Minutes after midnight as a clock time. Slots can run past midnight.
    static func text(_ minute: Int) -> String {
        let m = ((minute % 1440) + 1440) % 1440
        let date = Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
        return date.clock
    }
}

extension Date {
    var clock: String { formatted(date: .omitted, time: .shortened) }

    /// "10:00" today, "Wed 10:00" on another day.
    func clock(from now: Date) -> String {
        Calendar.current.isDate(self, inSameDayAs: now)
            ? clock : formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }
}

enum GapLabel {
    static func text(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}
