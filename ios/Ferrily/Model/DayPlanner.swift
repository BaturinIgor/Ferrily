import Foundation

/// Something the user has at about the same time every day.
struct Habit: Codable, Equatable, Identifiable {
    var id = UUID()
    var item: AvoidItem
    /// Minutes after midnight.
    var minute: Int
}

/// Finds the times of day that keep the user's own gaps to everything they usually have.
/// It only does the arithmetic: which time suits a medicine is up to its label.
struct DayPlanner: Equatable {
    struct Slot: Equatable {
        let from: Int
        let to: Int
        var length: Int { to - from }
    }

    static let step = 15

    let slots: [Slot]
    /// When nothing fits: items that would open a slot if that one habit moved or went.
    let blockers: [AvoidItem]

    /// The widest slot, the earlier one when two are equal.
    var best: Slot? {
        slots.max { ($0.length, -$0.from) < ($1.length, -$1.from) }
    }

    /// `wake` and `sleep` are minutes after midnight; `sleep` past midnight is a smaller number than `wake`.
    static func make(habits: [Habit], rules: [GapRule], wake: Int, sleep: Int) -> DayPlanner {
        let slots = free(habits, rules, wake, sleep)
        guard slots.isEmpty else { return DayPlanner(slots: slots, blockers: []) }
        let blockers = habits.filter { habit in
            !free(habits.filter { $0.id != habit.id }, rules, wake, sleep).isEmpty
        }.map(\.item)
        return DayPlanner(slots: [], blockers: AvoidItem.allCases.filter(blockers.contains))
    }

    /// Minutes in a slot can pass 1440 for someone who goes to bed after midnight.
    private static func free(_ habits: [Habit], _ rules: [GapRule], _ wake: Int, _ sleep: Int) -> [Slot] {
        let end = sleep > wake ? sleep : sleep + 1440
        let gaps = Dictionary(rules.filter(\.isActive).map { ($0.item, $0.minutes) }, uniquingKeysWith: max)
        func isFree(_ minute: Int) -> Bool {
            habits.allSatisfy { habit in
                guard let gap = gaps[habit.item] else { return true }
                let apart = abs(minute % 1440 - habit.minute)
                return min(apart, 1440 - apart) >= gap
            }
        }
        var slots: [Slot] = []
        var start: Int?
        var last = 0
        for minute in stride(from: wake, through: end, by: step) {
            if isFree(minute) {
                if start == nil { start = minute }
                last = minute
            } else if let from = start {
                slots.append(Slot(from: from, to: last))
                start = nil
            }
        }
        if let from = start { slots.append(Slot(from: from, to: last)) }
        return slots
    }
}
