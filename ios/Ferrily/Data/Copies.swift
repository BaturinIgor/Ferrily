import Foundation
import SwiftData

extension Journal {
    private func all<T: PersistentModel>(_ type: T.Type) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    /// Everything, deleted rows included, as plain values.
    func snapshot() -> Snapshot {
        var s = Snapshot()
        if let p = plan {
            s.plan = .init(createdAt: p.createdAt, medicine: p.medicine, dose: p.dose, timeline: p.timeline, rules: p.rules,
                           habits: p.habits, wake: p.wake, sleep: p.sleep, tabletsLeft: p.tabletsLeft,
                           tabletsPerDose: p.tabletsPerDose, nextBloodTest: p.nextBloodTest, questions: p.questions,
                           notes: p.notes, theme: p.theme,
                           reminders: .init(dose: p.remindDose, windowOver: p.remindWindow, lastCall: p.remindLastCall,
                                            refill: p.remindRefill, checkIn: p.remindCheckIn))
        }
        s.doses = all(DoseLog.self).map {
            .init(id: $0.rowID, value: $0.record, loggedAt: $0.loggedAt, deletedAt: $0.deletedAt)
        }
        s.intakes = all(IntakeLog.self).compactMap { row in
            row.intake.map { .init(id: row.rowID, value: $0, loggedAt: row.at, deletedAt: row.deletedAt) }
        }
        s.effects = all(EffectLog.self).compactMap { row in
            row.record.map { .init(id: row.rowID, value: $0, note: row.note, loggedAt: row.at, deletedAt: row.deletedAt) }
        }
        s.tests = all(BloodTest.self).map {
            .init(id: $0.rowID, value: $0.record, note: $0.note, loggedAt: $0.at, deletedAt: $0.deletedAt)
        }
        s.checkIns = all(CheckIn.self).map {
            .init(id: $0.rowID, value: $0.record, note: $0.note, loggedAt: $0.at, deletedAt: $0.deletedAt)
        }
        return s
    }

    /// Replaces everything with a snapshot in one save. On an error the store is left exactly as it was.
    func replaceAll(with s: Snapshot) throws {
        do {
            // Row by row, not a batch delete: these stay in the context, so a failed save rolls all of it back.
            // The plan is overwritten in place: the screens hold on to it while the restore runs.
            let keep = s.plan == nil ? nil : plan
            all(Plan.self).filter { $0 !== keep }.forEach(context.delete)
            all(DoseLog.self).forEach(context.delete)
            all(IntakeLog.self).forEach(context.delete)
            all(EffectLog.self).forEach(context.delete)
            all(BloodTest.self).forEach(context.delete)
            all(CheckIn.self).forEach(context.delete)
            if let p = s.plan {
                let plan = keep ?? Plan()
                plan.createdAt = p.createdAt
                plan.medicine = p.medicine
                plan.dose = p.dose
                plan.notes = p.notes
                plan.timeline = p.timeline
                plan.rules = p.rules
                plan.habits = p.habits
                plan.wake = p.wake
                plan.sleep = p.sleep
                plan.tabletsLeft = p.tabletsLeft
                plan.tabletsPerDose = p.tabletsPerDose
                plan.nextBloodTest = p.nextBloodTest
                plan.questions = p.questions
                plan.theme = p.theme
                plan.remindDose = p.reminders.dose
                plan.remindWindow = p.reminders.windowOver
                plan.remindLastCall = p.reminders.lastCall
                plan.remindRefill = p.reminders.refill
                plan.remindCheckIn = p.reminders.checkIn
                if plan.modelContext == nil { context.insert(plan) }
            }
            for r in s.doses {
                let row = DoseLog(day: r.value.day, slot: r.value.slot, takenAt: r.value.takenAt)
                row.rowID = r.id; row.loggedAt = r.loggedAt; row.deletedAt = r.deletedAt
                context.insert(row)
            }
            for r in s.intakes {
                let row = IntakeLog(item: r.value.item, at: r.value.at)
                row.rowID = r.id; row.deletedAt = r.deletedAt
                context.insert(row)
            }
            for r in s.effects {
                let row = EffectLog(kind: r.value.kind, severity: r.value.severity, note: r.note, at: r.value.at)
                row.rowID = r.id; row.deletedAt = r.deletedAt
                context.insert(row)
            }
            for r in s.tests {
                let row = BloodTest(marker: r.value.marker, value: r.value.value, unit: r.value.unit, note: r.note, at: r.value.at)
                row.rowID = r.id; row.deletedAt = r.deletedAt
                context.insert(row)
            }
            for r in s.checkIns {
                let row = CheckIn(scores: r.value.scores, note: r.note, at: r.value.at)
                row.rowID = r.id; row.deletedAt = r.deletedAt
                context.insert(row)
            }
            try context.save()
            AppHub.refreshSoon()
        } catch {
            context.rollback()
            throw error
        }
    }
}

/// Copies of all data kept on the phone: one a day for a week, plus one before every restore.
struct LocalCopies {
    enum Reason: String { case daily, beforeRestore = "before-restore" }

    struct Copy: Identifiable, Equatable {
        let url: URL
        let reason: Reason
        let takenAt: Date
        var id: URL { url }
    }

    static let keepDaily = 7
    static let keepOther = 5

    let directory: URL

    static var standard: LocalCopies {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return LocalCopies(directory: base.appendingPathComponent("Copies", isDirectory: true))
    }

    func list() -> [Copy] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return urls.compactMap(Self.parse).sorted { $0.takenAt > $1.takenAt }
    }

    @discardableResult
    func save(_ snapshot: Snapshot, reason: Reason, at date: Date) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(reason.rawValue)_\(Int(date.timeIntervalSince1970 * 1000)).json")
        try BackupFile.encode(snapshot, at: date).write(to: url, options: [.atomic, .completeFileProtection])
        for old in Self.toDelete(list()) { try? FileManager.default.removeItem(at: old.url) }
        return url
    }

    func read(_ copy: Copy) throws -> Snapshot {
        try BackupFile.decode(Data(contentsOf: copy.url)).data
    }

    /// Which copies to remove so that only the newest of each kind remain.
    static func toDelete(_ copies: [Copy]) -> [Copy] {
        let sorted = copies.sorted { $0.takenAt > $1.takenAt }
        return Array(sorted.filter { $0.reason == .daily }.dropFirst(keepDaily))
            + Array(sorted.filter { $0.reason != .daily }.dropFirst(keepOther))
    }

    static func parse(_ url: URL) -> Copy? {
        let parts = url.deletingPathExtension().lastPathComponent.split(separator: "_")
        guard url.pathExtension == "json", parts.count == 2, let reason = Reason(rawValue: String(parts[0])),
              let ms = Double(parts[1]) else { return nil }
        return Copy(url: url, reason: reason, takenAt: Date(timeIntervalSince1970: ms / 1000))
    }
}

/// The steps that copy or replace all data, apart from the views so they can be tested.
@MainActor
enum DataSafety {
    /// One copy a day. Returns true when a copy was written.
    @discardableResult
    static func takeDailyCopy(_ journal: Journal, copies: LocalCopies, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        let today = DayKey.of(now, calendar: calendar)
        guard !copies.list().contains(where: { $0.reason == .daily && DayKey.of($0.takenAt, calendar: calendar) == today }) else { return false }
        let snapshot = journal.snapshot()
        guard !snapshot.isEmpty else { return false }
        return (try? copies.save(snapshot, reason: .daily, at: now)) != nil
    }

    /// Replaces all data. The current data is copied first; if that copy fails, nothing is replaced.
    static func restore(_ next: Snapshot, journal: Journal, copies: LocalCopies, now: Date = Date()) throws {
        let current = journal.snapshot()
        if !current.isEmpty { try copies.save(current, reason: .beforeRestore, at: now) }
        try journal.replaceAll(with: next)
    }

    static func exportFile(_ journal: Journal, now: Date = Date()) throws -> URL {
        let url = try folder().appendingPathComponent("ferrily-backup-\(DayKey.of(now, calendar: .current)).json")
        try BackupFile.encode(journal.snapshot(), at: now).write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// The whole log as a spreadsheet, one row per entry.
    static func exportSpreadsheet(_ journal: Journal, now: Date = Date()) throws -> URL {
        let s = journal.snapshot()
        let stamp = Date.ISO8601FormatStyle(timeZone: .current)
        var rows = [["type", "time", "what", "value", "note"]]
        rows += s.doses.filter { $0.deletedAt == nil }.map {
            ["iron", ($0.value.takenAt ?? $0.loggedAt).formatted(stamp), $0.value.takenAt == nil ? "skipped" : "taken", $0.value.day, ""]
        }
        rows += s.intakes.filter { $0.deletedAt == nil }.map { ["had", $0.value.at.formatted(stamp), $0.value.item.rawValue, "", ""] }
        rows += s.effects.filter { $0.deletedAt == nil }.map {
            ["side effect", $0.value.at.formatted(stamp), $0.value.kind.rawValue, String($0.value.severity), $0.note]
        }
        rows += s.tests.filter { $0.deletedAt == nil }.map {
            ["blood test", $0.value.at.formatted(stamp), $0.value.marker.rawValue, "\($0.value.value) \($0.value.unit.rawValue)", $0.note]
        }
        rows += s.checkIns.filter { $0.deletedAt == nil }.map { row in
            let scores = row.value.scores.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: "; ")
            return ["check-in", row.value.at.formatted(stamp), "", scores, row.note]
        }
        let url = try folder().appendingPathComponent("ferrily-log-\(DayKey.of(now, calendar: .current)).csv")
        // The byte-order mark makes Excel read accents and Japanese correctly.
        try Data(("\u{FEFF}" + CSV.file(rows)).utf8).write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    private static func folder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
