import Foundation
import SwiftData

/// All writes go through here, so the rules for duplicates, undo and saving live in one place.
@MainActor
struct Journal {
    let context: ModelContext

    static let keepDeletedDays = 30

    // MARK: Reading

    /// The one plan. If two ever exist, the oldest wins and the others are left untouched.
    var plan: Plan? {
        (try? context.fetch(FetchDescriptor<Plan>(sortBy: [SortDescriptor(\.createdAt)])))?.first
    }

    func rows<T: Trashable>(_ type: T.Type) -> [T] {
        ((try? context.fetch(FetchDescriptor<T>())) ?? []).filter { $0.deletedAt == nil }
    }

    var doses: [DoseRecord] { DoseRecord.merged(rows(DoseLog.self).map(\.record)) }
    var intakes: [Intake] { rows(IntakeLog.self).compactMap(\.intake) }

    // MARK: Writing

    enum DoseResult: Equatable {
        case logged(total: Int)
        case alreadyLogged
    }

    /// Logs a planned dose once: a second tap from a widget or a notification changes nothing.
    @discardableResult
    func log(_ dose: PlannedDose, takenAt: Date?) -> DoseResult {
        guard !rows(DoseLog.self).contains(where: { $0.day == dose.day && $0.slot == dose.slot }) else { return .alreadyLogged }
        context.insert(DoseLog(day: dose.day, slot: dose.slot, takenAt: takenAt))
        if takenAt != nil { countTablets(-1) }
        save()
        return .logged(total: doses.filter { $0.takenAt != nil }.count)
    }

    /// Iron taken outside the schedule.
    func logExtra(at date: Date, calendar: Calendar = .current) {
        context.insert(DoseLog(day: DayKey.of(date, calendar: calendar), slot: DoseRecord.extraSlot, takenAt: date))
        countTablets(-1)
        save()
    }

    func logIntake(_ item: AvoidItem, at date: Date) {
        context.insert(IntakeLog(item: item, at: date))
        save()
    }

    /// Takes a row back. It stays in "Recently deleted" for 30 days.
    func remove<T: Trashable>(_ row: T, now: Date = Date()) {
        guard row.deletedAt == nil else { return }
        row.deletedAt = now
        if let dose = row as? DoseLog, dose.takenAt != nil { countTablets(1) }
        save()
    }

    func restore<T: Trashable>(_ row: T) {
        guard row.deletedAt != nil else { return }
        row.deletedAt = nil
        if let dose = row as? DoseLog, dose.takenAt != nil { countTablets(-1) }
        save()
    }

    /// Rows deleted more than 30 days ago go for good. Called once at launch.
    func emptyOldTrash(now: Date = Date()) {
        let limit = now.addingTimeInterval(TimeInterval(-Self.keepDeletedDays * 86400))
        func purge<T: Trashable>(_ type: T.Type) {
            for row in (try? context.fetch(FetchDescriptor<T>())) ?? [] {
                if let deleted = row.deletedAt, deleted < limit { context.delete(row) }
            }
        }
        purge(DoseLog.self); purge(IntakeLog.self); purge(EffectLog.self); purge(BloodTest.self); purge(CheckIn.self)
        save()
    }

    private func countTablets(_ doses: Int) {
        guard let plan, let left = plan.tabletsLeft else { return }
        plan.tabletsLeft = max(0, left + doses * max(1, plan.tabletsPerDose))
    }

    /// Saves now. A failure keeps the changes in memory, so the next save tries again.
    func save() {
        guard context.hasChanges else { return }
        do { try context.save() } catch { assertionFailure("Save failed: \(error)") }
    }
}
