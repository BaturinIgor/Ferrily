import Foundation
import SwiftData
import UserNotifications

/// Replaces pending reminders with the current plan. Safe to call often.
@MainActor
enum ReminderScheduler {
    static func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    static func sync(_ context: ModelContext, now: Date = Date()) async {
        guard let plan = try? context.fetch(FetchDescriptor<Plan>(sortBy: [SortDescriptor(\.createdAt)])).first,
              let logs = try? context.fetch(FetchDescriptor<DoseLog>()) else { return }
        let reminders = ReminderPlan.make(schedule: plan.schedule, rules: plan.rules, doses: logs.map(\.record),
                                          remindDose: plan.remindDose, remindWindow: plan.remindWindow,
                                          now: now, calendar: .current)
        let center = UNUserNotificationCenter.current()
        // Ferrily schedules nothing else, so everything pending belongs to the old plan.
        center.removeAllPendingNotificationRequests()
        for item in reminders.items {
            let content = UNMutableNotificationContent()
            switch item.kind {
            case .dose:
                content.title = String(localized: "Time for your iron")
                content.body = String(localized: "Open Ferrily to check that your window is clear.")
            case .windowOver:
                content.title = String(localized: "Your iron window is over")
                content.body = String(localized: "Coffee, tea and dairy are fine again.")
            }
            content.sound = .default
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: item.at)
            try? await center.add(UNNotificationRequest(
                identifier: item.id, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}
