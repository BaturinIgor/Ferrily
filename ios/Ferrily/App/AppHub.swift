import ActivityKit
import Foundation
import SwiftData
import WidgetKit

/// Keeps everything outside the app's own screens in step with the log: reminders, widgets, the Lock Screen
/// countdown. Also where widgets, Siri and notification buttons log a dose.
@MainActor
enum AppHub {
    static var container: ModelContainer?
    private static var pending: Task<Void, Never>?

    /// No reminders, widgets or copies while tests or the screenshot demo run.
    static var isSandboxed: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil || Demo.isOn
    }

    static func start(_ container: ModelContainer) {
        self.container = container
        guard !isSandboxed else { return }
        let journal = Journal(context: container.mainContext)
        journal.emptyOldTrash()
        DataSafety.takeDailyCopy(journal, copies: .standard)
        NotificationActions.shared.register()
        TakeIronIntent.handler = {
            _ = takeNow()
            // Before the system suspends the app again: the widget and the reminders must already be right.
            await refresh()
        }
        refreshSoon()
    }

    /// Several saves in a row refresh once.
    static func refreshSoon() {
        guard !isSandboxed else { return }
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await refresh()
        }
    }

    static func refresh(now: Date = Date()) async {
        guard !isSandboxed, let container else { return }
        let journal = Journal(context: container.mainContext)
        guard let plan = journal.plan else { return }
        let glance = glance(journal, plan: plan, now: now)
        if GlanceStore.save(glance) {
            WidgetCenter.shared.reloadAllTimelines()
            if #available(iOS 18.0, *) { ControlCenter.shared.reloadAllControls() }
        }
        GapActivityController.reconcile(GlanceState.make(glance, now: now, calendar: .current), now: now)
        await ReminderScheduler.sync(journal, plan: plan, now: now)
    }

    static func glance(_ journal: Journal, plan: Plan, now: Date) -> GlanceData {
        let recent = now.addingTimeInterval(-2 * 86400)
        let from = DayKey.of(recent, calendar: .current)
        return GlanceData(timeline: plan.timeline, rules: plan.rules, doses: journal.doses.filter { $0.day >= from },
                          intakes: journal.intakes.filter { $0.at >= recent }, theme: plan.theme)
    }

    enum TakeResult: Equatable {
        case logged(gapEnds: Date?)
        case alreadyLogged
        case nothingDue
        case notSetUp
    }

    /// Logs `dose`, or the first dose of today that is not logged yet.
    static func takeNow(_ dose: PlannedDose? = nil, now: Date = Date()) -> TakeResult {
        guard let container else { return .notSetUp }
        let journal = Journal(context: container.mainContext)
        guard let plan = journal.plan else { return .notSetUp }
        let today = plan.timeline.doses(on: now, calendar: .current)
        guard dose != nil || !today.isEmpty else { return .nothingDue }
        let logged = Set(journal.doses.map(\.id))
        let wanted = dose ?? today.first { !logged.contains($0.id) }
        guard let dose = wanted, !logged.contains(dose.id) else { return .alreadyLogged }
        journal.log(dose, takenAt: now)
        let gap = plan.rules.filter { $0.isActive && !$0.item.isMedicine }.map(\.seconds).max()
        return .logged(gapEnds: gap.map { now.addingTimeInterval($0) })
    }
}

/// Starts and ends the Lock Screen countdown so that it matches the log.
@MainActor
enum GapActivityController {
    static func reconcile(_ state: GlanceState, now: Date) {
        guard case .window(let taken, let until) = state, ActivityAuthorizationInfo().areActivitiesEnabled else {
            endAll()
            return
        }
        let wanted = GapAttributes.ContentState(taken: taken, until: until)
        let running = Activity<GapAttributes>.activities
        if running.contains(where: { $0.content.state == wanted }) { return }
        endAll()
        // The system takes it off the Lock Screen by itself a little after the gap ends.
        // It can only start while the app is on screen; from a widget or a reminder it starts at the next open.
        let content = ActivityContent(state: wanted, staleDate: until)
        _ = try? Activity.request(attributes: GapAttributes(), content: content, pushType: nil)
    }

    static func endAll() {
        for activity in Activity<GapAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
