import Foundation

enum BloodMarker: String, Codable, CaseIterable, Identifiable {
    case ferritin, hemoglobin
    var id: String { rawValue }

    var units: [BloodUnit] {
        switch self {
        case .ferritin: return [.ngPerML, .ugPerL]
        case .hemoglobin: return [.gPerDL, .gPerL, .mmolPerL]
        }
    }
}

enum BloodUnit: String, Codable, CaseIterable, Identifiable {
    case ngPerML = "ng/mL", ugPerL = "µg/L"
    case gPerDL = "g/dL", gPerL = "g/L", mmolPerL = "mmol/L"
    var id: String { rawValue }

    /// How many of this unit make one base unit (ng/mL for ferritin, g/dL for hemoglobin).
    private var perBase: Double {
        switch self {
        case .ngPerML, .ugPerL, .gPerDL: return 1
        case .gPerL: return 10
        case .mmolPerL: return 0.6206
        }
    }

    /// Results from different labs go on one chart, so they are converted to one unit.
    func convert(_ value: Double, to other: BloodUnit) -> Double {
        value / perBase * other.perBase
    }
}

/// Reads a number typed with a comma or a point.
enum LabNumber {
    static func parse(_ text: String) -> Double? {
        let clean = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(clean), value.isFinite, value > 0 else { return nil }
        return value
    }
}
