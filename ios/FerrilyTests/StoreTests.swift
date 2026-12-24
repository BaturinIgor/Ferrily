#if canImport(SwiftData) && !canImport(FerrilyCore)
import SwiftData
import XCTest
@testable import Ferrily

@MainActor
final class StoreTests: XCTestCase {
    /// A context stops working when its container goes away, so the test keeps them.
    private var containers: [ModelContainer] = []

    private func journal() throws -> Journal {
        let container = try Store.container(inMemory: true)
        containers.append(container)
        return Journal(context: container.mainContext)
    }

    private func dose(_ day: String = "2026-12-24", slot: Int = 0) -> PlannedDose {
        PlannedDose(day: day, slot: slot, at: Date(timeIntervalSince1970: 1_800_000_000))
    }

    func testPlanKeepsItsScheduleAndGaps() throws {
        let journal = try journal()
        let plan = Plan()
        let schedule = Schedule(pattern: .weekdays, times: [480, 1200], weekdays: [2, 4])
        plan.timeline = ScheduleTimeline(schedule)
        var rules = plan.rules
        rules[0].minutes = 90
        plan.rules = rules
        journal.context.insert(plan)
        journal.save()

        let saved = try XCTUnwrap(journal.plan)
        XCTAssertEqual(saved.timeline.current, schedule)
        XCTAssertEqual(saved.rules, rules)
    }

    func testANewPlanStartsWithTheStartingGaps() {
        XCTAssertEqual(Plan().rules, GapRule.starting)
    }

    func testADoseIsLoggedOnceAndCountsTablets() throws {
        let journal = try journal()
        let plan = Plan()
        plan.tabletsLeft = 10
        plan.tabletsPerDose = 2
        journal.context.insert(plan)

        XCTAssertEqual(journal.log(dose(), takenAt: Date()), .logged(total: 1))
        XCTAssertEqual(journal.log(dose(), takenAt: Date()), .alreadyLogged)
        XCTAssertEqual(plan.tabletsLeft, 8)
        XCTAssertEqual(journal.doses.count, 1)
    }

    func testDeletingIsSoftAndCanBeTakenBack() throws {
        let journal = try journal()
        let plan = Plan()
        plan.tabletsLeft = 5
        journal.context.insert(plan)
        journal.log(dose(), takenAt: Date())
        let row = try XCTUnwrap(journal.rows(DoseLog.self).first)

        journal.remove(row)
        XCTAssertTrue(journal.doses.isEmpty)
        XCTAssertEqual(plan.tabletsLeft, 5)
        XCTAssertEqual(try journal.context.fetch(FetchDescriptor<DoseLog>()).count, 1)

        journal.restore(row)
        XCTAssertEqual(journal.doses.count, 1)
        XCTAssertEqual(plan.tabletsLeft, 4)
    }

    func testOldTrashIsEmptiedAfterThirtyDays() throws {
        let journal = try journal()
        journal.logIntake(.coffeeTea, at: Date())
        journal.logIntake(.dairy, at: Date())
        let rows = try journal.context.fetch(FetchDescriptor<IntakeLog>())
        journal.remove(rows[0], now: Date().addingTimeInterval(-31 * 86400))
        journal.remove(rows[1], now: Date().addingTimeInterval(-29 * 86400))

        journal.emptyOldTrash()
        XCTAssertEqual(try journal.context.fetch(FetchDescriptor<IntakeLog>()).count, 1)
    }

    func testASnapshotComesBackTheSame() throws {
        let first = try journal()
        Demo.seed(first.context, now: Date(timeIntervalSince1970: 1_800_000_000))
        let snapshot = first.snapshot()
        XCTAssertFalse(snapshot.isEmpty)

        let second = try journal()
        try second.replaceAll(with: snapshot)
        XCTAssertEqual(sorted(second.snapshot()), sorted(snapshot))

        let file = try BackupFile.decode(BackupFile.encode(snapshot, at: Date()))
        // Times pass through JSON as numbers, so they may differ in the last digits: compare what matters.
        XCTAssertEqual(file.data.plan?.timeline, snapshot.plan?.timeline)
        XCTAssertEqual(file.data.plan?.rules, snapshot.plan?.rules)
        XCTAssertEqual(file.data.plan?.medicine, snapshot.plan?.medicine)
        XCTAssertEqual(Set(file.data.doses.map(\.id)), Set(snapshot.doses.map(\.id)))
        XCTAssertEqual(sorted(file.data).doses.map(\.value.day), sorted(snapshot).doses.map(\.value.day))
        XCTAssertEqual(sorted(file.data).tests.map(\.value.value), sorted(snapshot).tests.map(\.value.value))
        XCTAssertEqual(sorted(file.data).checkIns.map(\.value.scores), sorted(snapshot).checkIns.map(\.value.scores))
        XCTAssertEqual(file.data.effects.count, snapshot.effects.count)
        XCTAssertEqual(file.data.intakes.count, snapshot.intakes.count)
    }

    /// Rows come back from the store in any order.
    private func sorted(_ s: Snapshot) -> Snapshot {
        var s = s
        s.doses.sort { $0.id.uuidString < $1.id.uuidString }
        s.intakes.sort { $0.id.uuidString < $1.id.uuidString }
        s.effects.sort { $0.id.uuidString < $1.id.uuidString }
        s.tests.sort { $0.id.uuidString < $1.id.uuidString }
        s.checkIns.sort { $0.id.uuidString < $1.id.uuidString }
        return s
    }

    func testRestoreKeepsACopyOfWhatWasThere() throws {
        let journal = try journal()
        Demo.seed(journal.context)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let copies = LocalCopies(directory: directory)
        defer { try? FileManager.default.removeItem(at: directory) }

        try DataSafety.restore(Snapshot(), journal: journal, copies: copies)
        XCTAssertNil(journal.plan)
        XCTAssertEqual(copies.list().map(\.reason), [.beforeRestore])
        let kept = try copies.read(try XCTUnwrap(copies.list().first))
        XCTAssertNotNil(kept.plan)
    }

    func testTheReportPDFIsMade() throws {
        let journal = try journal()
        Demo.seed(journal.context)
        let plan = try XCTUnwrap(journal.plan)
        let doses = journal.doses
        let now = Date()
        let visit = VisitReport.make(days: 90, started: plan.createdAt, timeline: plan.timeline, rules: plan.rules, doses: doses,
                                     intakes: journal.intakes, effects: journal.rows(EffectLog.self).compactMap(\.record),
                                     now: now, calendar: .current)
        let tests = journal.rows(BloodTest.self).map(\.record)
        let report = ReportData(visit: visit, days: [.taken, .skipped, .rest, .partly, .missed], tests: tests, allTests: tests,
                                checkIns: journal.rows(CheckIn.self).map(\.record), notes: ["Nausea: after breakfast"])
        let pdf = ReportPDF.render(report, plan: plan)
        XCTAssertTrue(pdf.starts(with: Data("%PDF".utf8)))
        XCTAssertGreaterThan(pdf.count, 3000)
    }
}
#endif
