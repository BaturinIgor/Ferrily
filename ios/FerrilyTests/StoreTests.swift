#if canImport(SwiftData) && !canImport(FerrilyCore)
import SwiftData
import XCTest
@testable import Ferrily

@MainActor
final class StoreTests: XCTestCase {
    func testPlanKeepsItsScheduleAndGaps() throws {
        let container = try Store.container(inMemory: true)
        let plan = Plan()
        plan.schedule = Schedule(pattern: .weekdays, times: [480, 1200], weekdays: [2, 4])
        var rules = plan.rules
        rules[0].minutes = 90
        plan.rules = rules
        container.mainContext.insert(plan)
        try container.mainContext.save()

        let saved = try XCTUnwrap(ModelContext(container).fetch(FetchDescriptor<Plan>()).first)
        XCTAssertEqual(saved.schedule, Schedule(pattern: .weekdays, times: [480, 1200], weekdays: [2, 4]))
        XCTAssertEqual(saved.rules, rules)
    }

    func testANewPlanStartsWithTheStartingGaps() {
        XCTAssertEqual(Plan().rules, GapRule.starting)
    }
}
#endif
