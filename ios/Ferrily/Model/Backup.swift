import Foundation

/// Everything the user has logged, as plain values: for backup files and for the daily copies on the phone.
struct Snapshot: Codable, Equatable {
    struct PlanData: Codable, Equatable {
        var createdAt: Date
        var medicine: String
        var dose: String
        var timeline: ScheduleTimeline
        var rules: [GapRule]
        var habits: [Habit]
        var wake: Int
        var sleep: Int
        var tabletsLeft: Int?
        var tabletsPerDose: Int
        var nextBloodTest: Date?
        var questions: String
        /// What the user takes their iron with, in their own words.
        var notes: String = ""
        var theme: DialTheme = .ember
        var reminders: Reminders = Reminders()
    }

    struct Reminders: Codable, Equatable {
        var dose = true
        var windowOver = true
        var lastCall = true
        var refill = true
        var checkIn = true
    }

    /// One row of any kind. `deletedAt` travels along, so a restore keeps "Recently deleted".
    struct Row<Value: Codable & Equatable>: Codable, Equatable {
        var id: UUID
        var value: Value
        var note: String = ""
        var loggedAt: Date
        var deletedAt: Date? = nil
    }

    var plan: PlanData?
    var doses: [Row<DoseRecord>] = []
    var intakes: [Row<Intake>] = []
    var effects: [Row<EffectRecord>] = []
    var tests: [Row<TestRecord>] = []
    var checkIns: [Row<CheckInRecord>] = []

    var isEmpty: Bool {
        plan == nil && doses.isEmpty && intakes.isEmpty && effects.isEmpty && tests.isEmpty && checkIns.isEmpty
    }
}

struct BackupFile: Codable {
    static let mark = "ferrily-backup"
    static let currentVersion = 1

    enum ReadError: Error, Equatable { case notABackup, newerVersion, damaged }

    var format = BackupFile.mark
    var formatVersion = BackupFile.currentVersion
    var exportedAt: Date
    var data: Snapshot

    static func encode(_ snapshot: Snapshot, at date: Date) throws -> Data {
        let encoder = JSONEncoder()
        // Seconds as a number keep the exact time; an ISO date would round it.
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(BackupFile(exportedAt: date, data: snapshot))
    }

    static func decode(_ data: Data) throws -> BackupFile {
        struct Header: Decodable { var format: String?; var formatVersion: Int? }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let header = try? decoder.decode(Header.self, from: data), header.format == mark else { throw ReadError.notABackup }
        if (header.formatVersion ?? 0) > currentVersion { throw ReadError.newerVersion }
        do { return try decoder.decode(BackupFile.self, from: data) } catch { throw ReadError.damaged }
    }
}

/// A spreadsheet of the log. Values are quoted, and text that a spreadsheet would run as a formula is defused.
enum CSV {
    static func field(_ text: String) -> String {
        let safe = text.first.map { "=+-@\t\r".contains($0) } == true ? "'" + text : text
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func file(_ rows: [[String]]) -> String {
        rows.map { $0.map(field).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }
}
