import Foundation

enum BloodMarker: String, Codable, CaseIterable, Identifiable {
    case ferritin, hemoglobin, saturation, iron, tibc, crp
    var id: String { rawValue }

    /// The first unit is the one offered first.
    var units: [BloodUnit] {
        switch self {
        case .ferritin: return [.ngPerML, .ugPerL]
        case .hemoglobin: return [.gPerDL, .gPerL, .mmolPerL]
        case .saturation: return [.percent]
        case .iron, .tibc: return [.ugPerDL, .umolPerL]
        case .crp: return [.mgPerL, .mgPerDL]
        }
    }
}

enum BloodUnit: String, Codable, CaseIterable, Identifiable {
    case ngPerML = "ng/mL", ugPerL = "µg/L"
    case gPerDL = "g/dL", gPerL = "g/L", mmolPerL = "mmol/L"
    case percent = "%"
    case ugPerDL = "µg/dL", umolPerL = "µmol/L"
    case mgPerL = "mg/L", mgPerDL = "mg/dL"
    var id: String { rawValue }

    /// How many of this unit make one of the marker's first unit.
    private var perBase: Double {
        switch self {
        case .ngPerML, .ugPerL, .gPerDL, .percent, .ugPerDL, .mgPerL: return 1
        case .gPerL: return 10
        case .mmolPerL: return 0.6206
        case .umolPerL: return 0.1791
        case .mgPerDL: return 0.1
        }
    }

    /// Results from different labs go on one chart, so they are converted to one unit.
    func convert(_ value: Double, to other: BloodUnit) -> Double {
        value / perBase * other.perBase
    }
}

struct TestRecord: Codable, Equatable {
    var marker: BloodMarker
    var value: Double
    var unit: BloodUnit
    var at: Date
}

/// Reads a number typed with a comma or a point.
enum LabNumber {
    static func parse(_ text: String) -> Double? {
        let clean = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(clean), value.isFinite, value > 0 else { return nil }
        return value
    }
}
