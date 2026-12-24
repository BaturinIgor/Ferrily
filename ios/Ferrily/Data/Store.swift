import Foundation
import SwiftData

/// First stored shape. Once shipped, never edit it: add SchemaV2 and a migration stage.
/// Every property has a default, nothing is unique and there are no relationships, so the store can later
/// sync through the user's own iCloud and a damaged row never takes others with it.
/// Rows are never hard-deleted by the user: "Undo" and "Delete" set `deletedAt`.
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [Plan.self, DoseLog.self, IntakeLog.self, EffectLog.self, BloodTest.self, CheckIn.self]
    }

    @Model
    final class Plan {
        var createdAt: Date = Date()
        /// Name of the medicine and its dose as printed on the label. Free text: Ferrily never works with them.
        var medicine: String = ""
        var dose: String = ""
        /// What the user takes it with, in their own words.
        var notes: String = ""
        var timelineData: Data = Data()
        var rulesData: Data = Data()
        var habitsData: Data = Data()
        var wake: Int = 420
        var sleep: Int = 1380
        var tabletsLeft: Int? = nil
        var tabletsPerDose: Int = 1
        var nextBloodTest: Date? = nil
        var questions: String = ""
        var themeRaw: String = DialTheme.ember.rawValue
        var remindDose: Bool = true
        var remindWindow: Bool = true
        var remindLastCall: Bool = true
        var remindRefill: Bool = true
        var remindCheckIn: Bool = true

        init() {}
    }

    @Model
    final class DoseLog {
        var rowID: UUID = UUID()
        var day: String = ""
        var slot: Int = 0
        var takenAt: Date? = nil
        var loggedAt: Date = Date()
        var deletedAt: Date? = nil
        /// Tablets this entry took off the count, given back on undo.
        var tablets: Int = 0

        init(day: String, slot: Int, takenAt: Date?) {
            self.day = day
            self.slot = slot
            self.takenAt = takenAt
        }
    }

    @Model
    final class IntakeLog {
        var rowID: UUID = UUID()
        var itemRaw: String = AvoidItem.coffeeTea.rawValue
        var at: Date = Date()
        var deletedAt: Date? = nil

        init(item: AvoidItem, at: Date) {
            self.itemRaw = item.rawValue
            self.at = at
        }
    }

    @Model
    final class EffectLog {
        var rowID: UUID = UUID()
        var kindRaw: String = SideEffect.nausea.rawValue
        var severity: Int = 1
        var note: String = ""
        var at: Date = Date()
        var deletedAt: Date? = nil

        init(kind: SideEffect, severity: Int, note: String = "", at: Date) {
            self.kindRaw = kind.rawValue
            self.severity = severity
            self.note = note
            self.at = at
        }
    }

    @Model
    final class BloodTest {
        var rowID: UUID = UUID()
        var markerRaw: String = BloodMarker.ferritin.rawValue
        var value: Double = 0
        var unitRaw: String = BloodUnit.ngPerML.rawValue
        var note: String = ""
        var at: Date = Date()
        var deletedAt: Date? = nil

        init(marker: BloodMarker, value: Double, unit: BloodUnit, note: String = "", at: Date) {
            self.markerRaw = marker.rawValue
            self.value = value
            self.unitRaw = unit.rawValue
            self.note = note
            self.at = at
        }
    }

    @Model
    final class CheckIn {
        var rowID: UUID = UUID()
        var scoresData: Data = Data()
        var note: String = ""
        var at: Date = Date()
        var deletedAt: Date? = nil

        init(scores: [String: Int], note: String = "", at: Date) {
            self.scoresData = (try? JSONEncoder().encode(scores)) ?? Data()
            self.note = note
            self.at = at
        }
    }
}

typealias Plan = SchemaV1.Plan
typealias DoseLog = SchemaV1.DoseLog
typealias IntakeLog = SchemaV1.IntakeLog
typealias EffectLog = SchemaV1.EffectLog
typealias BloodTest = SchemaV1.BloodTest
typealias CheckIn = SchemaV1.CheckIn

enum FerrilyMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

enum Store {
    /// Opens the store. Throws instead of ever deleting or recreating a store it can't open.
    static func container(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let configuration = ModelConfiguration("Ferrily", schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, migrationPlan: FerrilyMigrationPlan.self, configurations: [configuration])
    }
}

/// A row the user can take back.
protocol Trashable: PersistentModel {
    var deletedAt: Date? { get set }
}

extension DoseLog: Trashable {}
extension IntakeLog: Trashable {}
extension EffectLog: Trashable {}
extension BloodTest: Trashable {}
extension CheckIn: Trashable {}

private func decode<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
    try? JSONDecoder().decode(type, from: data)
}

private func encode<T: Encodable>(_ value: T) -> Data {
    (try? JSONEncoder().encode(value)) ?? Data()
}

extension Plan {
    var timeline: ScheduleTimeline {
        get { decode(ScheduleTimeline.self, timelineData) ?? ScheduleTimeline() }
        set { timelineData = encode(newValue) }
    }

    var rules: [GapRule] {
        get { decode([GapRule].self, rulesData).map(GapRule.completed) ?? GapRule.starting }
        set { rulesData = encode(newValue) }
    }

    var habits: [Habit] {
        get { decode([Habit].self, habitsData) ?? [] }
        set { habitsData = encode(newValue) }
    }

    var theme: DialTheme {
        get { DialTheme(rawValue: themeRaw) ?? .ember }
        set { themeRaw = newValue.rawValue }
    }

    var title: String { medicine.isEmpty ? String(localized: "Iron") : medicine }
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
    var record: TestRecord { TestRecord(marker: marker, value: value, unit: unit, at: at) }
}

extension CheckIn {
    var record: CheckInRecord { CheckInRecord(scores: decode([String: Int].self, scoresData) ?? [:], at: at) }
}
