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
        }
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
