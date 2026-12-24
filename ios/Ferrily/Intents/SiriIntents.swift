import AppIntents
import Foundation

/// "Log my iron in Ferrily": logs the dose that is due today and says when the gap ends.
struct LogIronIntent: AppIntent {
    static let title: LocalizedStringResource = "Log my iron"
    static let description = IntentDescription("Logs the iron that is due today and tells you when your gap ends.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        switch AppHub.takeNow() {
        case .logged(let gapEnds?):
            return .result(dialog: "Logged. Your gap ends at \(gapEnds.clock).")
        case .logged(nil):
            return .result(dialog: "Logged.")
        case .alreadyLogged:
            return .result(dialog: "Today's iron is already logged.")
        case .nothingDue:
            return .result(dialog: "There is no iron in your plan today.")
        case .notSetUp:
            return .result(dialog: "Open Ferrily first to set up your plan.")
        }
    }
}

/// "When does my iron gap end?"
struct GapStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "When does my gap end?"
    static let description = IntentDescription("Tells you when the gap you set around your iron ends, or when your next iron is.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let container = AppHub.container, let plan = Journal(context: container.mainContext).plan else {
            return .result(dialog: "Open Ferrily first to set up your plan.")
        }
        let now = Date()
        let glance = AppHub.glance(Journal(context: container.mainContext), plan: plan, now: now)
        switch GlanceState.make(glance, now: now, calendar: .current) {
        case .window(_, let until):
            return .result(dialog: "The gap you set ends at \(until.clock).")
        case .blocked(let until):
            return .result(dialog: "Your iron is due. The gap you set ends at \(until.clock).")
        case .takeNow:
            return .result(dialog: "Your iron is due now.")
        case .next(let date):
            return .result(dialog: "No gap is running. Your next iron is at \(date.clock(from: now)).")
        case .nothingPlanned:
            return .result(dialog: "No gap is running and there is no iron in your plan today.")
        }
    }
}

struct FerrilyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogIronIntent(),
                    phrases: ["Log my iron in \(.applicationName)", "I took my iron in \(.applicationName)"],
                    shortTitle: "Log my iron", systemImageName: "checkmark.circle")
        AppShortcut(intent: GapStatusIntent(),
                    phrases: ["When does my gap end in \(.applicationName)", "Ask \(.applicationName) when my gap ends"],
                    shortTitle: "When does my gap end?", systemImageName: "cup.and.saucer")
    }
}
