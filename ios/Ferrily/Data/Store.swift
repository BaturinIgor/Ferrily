import Foundation
import SwiftData

/// First stored shape. Once shipped, never edit it: add SchemaV2 and a migration stage.
/// Every property has a default and nothing is unique, so the store can sync through iCloud later.
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [Plan.self, DoseLog.self, IntakeLog.self, EffectLog.self, BloodTest.self]
    }

    @Model
    final class Plan {
        var createdAt: Date = Date()
        /// Name of the medicine, as the user typed it.
        var medicine: String = ""
        /// Dose as printed on the label. Free text: Ferrily never works with it.
        var dose: String = ""
        var scheduleData: Data = Data()
        var rulesData: Data = Data()
        var remindDose: Bool = true
        var remindWindow: Bool = true
        var questions: String = ""

        init() {}
    }

    @Model
    final class DoseLog {
        var day: String = ""
        var slot: Int = 0
        var takenAt: Date? = nil
        var loggedAt: Date = Date()

        init(day: String, slot: Int, takenAt: Date?) {
            self.day = day
            self.slot = slot
            self.takenAt = takenAt
        }
    }

    @Model
    final class IntakeLog {
        var itemRaw: String = AvoidItem.coffeeTea.rawValue
        var at: Date = Date()

        init(item: AvoidItem, at: Date) {
            self.itemRaw = item.rawValue
            self.at = at
        }
    }

    @Model
    final class EffectLog {
        var kindRaw: String = SideEffect.nausea.rawValue
        var severity: Int = 1
        var at: Date = Date()

        init(kind: SideEffect, severity: Int, at: Date) {
            self.kindRaw = kind.rawValue
            self.severity = severity
            self.at = at
        }
    }

    @Model
    final class BloodTest {
        var markerRaw: String = BloodMarker.ferritin.rawValue
        var value: Double = 0
        var unitRaw: String = BloodUnit.ngPerML.rawValue
        var at: Date = Date()

        init(marker: BloodMarker, value: Double, unit: BloodUnit, at: Date) {
            self.markerRaw = marker.rawValue
            self.value = value
            self.unitRaw = unit.rawValue
            self.at = at
        }
    }
}

typealias Plan = SchemaV1.Plan
typealias DoseLog = SchemaV1.DoseLog
typealias IntakeLog = SchemaV1.IntakeLog
typealias EffectLog = SchemaV1.EffectLog
typealias BloodTest = SchemaV1.BloodTest

enum FerrilyMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

enum Store {
    static func container(inMemory: Bool = false) throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: SchemaV1.self), migrationPlan: FerrilyMigrationPlan.self,
                           configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory))
    }
}

extension Plan {
    var schedule: Schedule {
        get { (try? JSONDecoder().decode(Schedule.self, from: scheduleData)) ?? Schedule() }
        set { if let data = try? JSONEncoder().encode(newValue) { scheduleData = data } }
    }

    var rules: [GapRule] {
        get {
            guard let saved = try? JSONDecoder().decode([GapRule].self, from: rulesData) else { return GapRule.starting }
            return GapRule.completed(saved)
        }
        set { if let data = try? JSONEncoder().encode(newValue) { rulesData = data } }
    }
}

extension DoseLog {
    var record: DoseRecord { DoseRecord(day: day, slot: slot, takenAt: takenAt) }
}

extension IntakeLog {
    var intake: Intake? { AvoidItem(rawValue: itemRaw).map { Intake(item: $0, at: at) } }
}

extension EffectLog {
    var record: EffectRecord? { SideEffect(rawValue: kindRaw).map { EffectRecord(kind: $0, severity: severity, at: at) } }
}

extension BloodTest {
    var marker: BloodMarker { BloodMarker(rawValue: markerRaw) ?? .ferritin }
    var unit: BloodUnit { BloodUnit(rawValue: unitRaw) ?? marker.units[0] }
}
