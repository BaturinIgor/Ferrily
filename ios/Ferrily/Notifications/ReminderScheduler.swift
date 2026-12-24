import Foundation
import SwiftData
import UserNotifications

/// Replaces pending reminders with the current plan. Safe to call often.
@MainActor
enum ReminderScheduler {
    static let doseCategory = "ferrily.dose"
    nonisolated static let tookIt = "ferrily.tookIt"
    nonisolated static let routeKey = "route"
    nonisolated static let doseKey = "dose"

    /// Asked only when the user turns reminders on or finishes setting up a plan with reminders.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func options(_ journal: Journal, plan: Plan) -> ReminderPlan.Options {
        ReminderPlan.Options(
            dose: plan.remindDose, windowOver: plan.remindWindow, lastCall: plan.remindLastCall, refill: plan.remindRefill,
            tabletsLeft: plan.tabletsLeft, tabletsPerDose: plan.tabletsPerDose, nextBloodTest: plan.nextBloodTest,
            checkIn: plan.remindCheckIn,
            lastCheckIn: journal.rows(CheckIn.self).map(\.at).max() ?? plan.createdAt)
    }

    static func sync(_ journal: Journal, plan: Plan, now: Date = Date()) async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        let reminders = ReminderPlan.make(timeline: plan.timeline, rules: plan.rules, doses: journal.doses,
                                          options: options(journal, plan: plan), now: now, calendar: .current)
        // A newer sync has started: leave the list to it.
        guard !Task.isCancelled else { return }
        // Ferrily schedules nothing else, so everything pending belongs to the old plan.
        center.removeAllPendingNotificationRequests()
        for item in once(reminders.items, now: now) {
            guard !Task.isCancelled else { return }
            let content = UNMutableNotificationContent()
            let text = Self.text(item.kind, medicine: plan.title)
            content.title = text.title
            content.body = text.body
            content.sound = .default
            if item.kind == .dose {
                content.categoryIdentifier = doseCategory
                if let dose = item.dose {
                    content.userInfo = [doseKey: [dose.day, String(dose.slot), String(dose.at.timeIntervalSince1970)]]
                }
            }
            if item.kind == .checkIn || item.kind == .bloodTest { content.userInfo = [routeKey: AppRouter.Tab.course.rawValue] }
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: item.at)
            try? await center.add(UNNotificationRequest(
                identifier: item.id, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }

    /// The refill notice comes once, at the time first chosen for it, until the count is above the line again.
    private static func once(_ items: [ReminderPlan.Item], now: Date) -> [ReminderPlan.Item] {
        let key = "refillNoticeAt"
        let defaults = UserDefaults.standard
        guard let refill = items.first(where: { $0.kind == .refill }) else {
            defaults.removeObject(forKey: key)
            return items
        }
        var rest = items.filter { $0.kind != .refill }
        if let first = defaults.object(forKey: key) as? Date {
            if first > now { rest.append(ReminderPlan.Item(id: refill.id, kind: .refill, at: first)) }
        } else {
            defaults.set(refill.at, forKey: key)
            rest.append(refill)
        }
        return rest
    }

    /// The dose a reminder was about, from its `userInfo`.
    nonisolated static func dose(from info: [AnyHashable: Any]) -> PlannedDose? {
        guard let parts = info[doseKey] as? [String], parts.count == 3, let slot = Int(parts[1]),
              let at = TimeInterval(parts[2]) else { return nil }
        return PlannedDose(day: parts[0], slot: slot, at: Date(timeIntervalSince1970: at))
    }

    static func text(_ kind: ReminderPlan.Kind, medicine: String) -> (title: String, body: String) {
        switch kind {
        case .dose:
            return (String(localized: "Time for your iron"), String(localized: "\(medicine), as planned. Tap and hold to log it."))
        case .windowOver:
            return (String(localized: "Your iron gap is over"), String(localized: "The gaps you set for food and drink have passed."))
        case .lastCall:
            return (String(localized: "Your iron gap starts soon"),
                    String(localized: "In 15 minutes coffee, tea or dairy would fall inside the gap before your next iron."))
        case .refill:
            return (String(localized: "Running low on iron"), String(localized: "About a week of your iron is left."))
        case .bloodTest:
            return (String(localized: "Blood test tomorrow"), String(localized: "Your summary and your questions are ready in Ferrily."))
        case .checkIn:
            return (String(localized: "How was your week?"), String(localized: "A 10-second check-in, and your week in numbers."))
        }
    }
}

/// The "I took it" button on the dose reminder, banners while the app is open, and where a tap leads.
final class NotificationActions: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationActions()

    @MainActor
    func register() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let took = UNNotificationAction(identifier: ReminderScheduler.tookIt, title: String(localized: "I took it"), options: [])
        center.setNotificationCategories([UNNotificationCategory(identifier: ReminderScheduler.doseCategory, actions: [took],
                                                                 intentIdentifiers: [], options: [])])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        let info = response.notification.request.content.userInfo
        let route = info[ReminderScheduler.routeKey] as? String
        let dose = ReminderScheduler.dose(from: info)
        if action == ReminderScheduler.tookIt {
            await MainActor.run { _ = AppHub.takeNow(dose) }
            await AppHub.refresh()
            return
        }
        await MainActor.run {
            if let route, let tab = AppRouter.Tab(rawValue: route) { AppRouter.shared.tab = tab }
        }
    }
}
