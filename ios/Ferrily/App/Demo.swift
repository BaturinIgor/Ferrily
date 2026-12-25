import Foundation
import SwiftData

/// Sample data for screenshots and UI tests. Started with the `-demo` launch argument; uses a store in memory,
/// so a real log is never touched.
@MainActor
enum Demo {
    private static let arguments = ProcessInfo.processInfo.arguments

    /// The demo person's own notes, in the language of the screenshots. Never shown outside demo mode.
    private static let notes: [String: (note: String, first: String, second: String)] = [
        "de": ("Mit einem Glas Orangensaft", "Kann ich auf jeden zweiten Tag wechseln?", "Wie lange, bis das Ferritin wieder normal ist?"),
        "fr": ("Avec un verre de jus d'orange", "Puis-je passer à un jour sur deux ?", "Combien de temps pour que la ferritine remonte ?"),
        "es": ("Con un vaso de zumo de naranja", "¿Puedo pasar a días alternos?", "¿Cuánto tarda la ferritina en normalizarse?"),
        "it": ("Con un bicchiere di succo d'arancia", "Posso passare a giorni alterni?", "Quanto ci vuole perché la ferritina torni normale?"),
        "pt-BR": ("Com um copo de suco de laranja", "Posso passar para dias alternados?", "Quanto tempo até a ferritina normalizar?"),
        "pt-PT": ("Com um copo de sumo de laranja", "Posso passar para dias alternados?", "Quanto tempo até a ferritina normalizar?"),
        "nl": ("Met een glas sinaasappelsap", "Mag ik overstappen op om de dag?", "Hoe lang tot mijn ferritine weer normaal is?"),
        "sv": ("Med ett glas apelsinjuice", "Kan jag byta till varannan dag?", "Hur länge tills ferritinet är normalt igen?"),
        "da": ("Med et glas appelsinjuice", "Kan jeg skifte til hver anden dag?", "Hvor længe til ferritin er normalt igen?"),
        "nb": ("Med et glass appelsinjuice", "Kan jeg bytte til annenhver dag?", "Hvor lenge til ferritinet er normalt igjen?"),
        "fi": ("Appelsiinimehulasillisen kanssa", "Voinko siirtyä joka toiseen päivään?", "Kauanko ferritiinin palautuminen kestää?"),
        "pl": ("Ze szklanką soku pomarańczowego", "Czy mogę przejść na co drugi dzień?", "Ile potrwa, zanim ferrytyna wróci do normy?"),
        "ru": ("Со стаканом апельсинового сока", "Можно ли перейти на приём через день?", "Когда ферритин вернётся к норме?"),
        "tr": ("Bir bardak portakal suyuyla", "Gün aşırı kullanıma geçebilir miyim?", "Ferritinin normale dönmesi ne kadar sürer?"),
        "ja": ("オレンジジュースと一緒に", "1日おきに変更できますか?", "フェリチンが正常に戻るまでどのくらい?"),
        "ko": ("오렌지 주스 한 잔과 함께", "격일 복용으로 바꿔도 될까요?", "페리틴이 정상으로 돌아오려면 얼마나 걸리나요?"),
        "zh-Hans": ("配一杯橙汁服用", "可以改成隔天服用吗？", "铁蛋白多久能恢复正常？"),
        "zh-Hant": ("搭配一杯柳橙汁", "可以改成隔天服用嗎？", "鐵蛋白多久能恢復正常？"),
    ]

    private static var ownWords: (note: String, first: String, second: String) {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        return notes[language] ?? ("With a glass of orange juice", "Can I switch to every other day?",
                                   "How long until ferritin is back to normal?")
    }

    static let isOn = arguments.contains("-demo")
    static let isLive = isOn && arguments.contains("-demoLive")
    static let isPlus = isOn && arguments.contains("-demoPlus")
    /// `-demoEmpty` starts without a plan, to show the first-run screens.
    static let isEmpty = isOn && arguments.contains("-demoEmpty")

    private static func value(_ name: String) -> String? {
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static let isDark = isOn && arguments.contains("-demoDark")
    /// The first-run question to open on, 0 to 3.
    static var step: Int { isOn ? value("-demoStep").flatMap(Int.init) ?? 0 : 0 }

    static var tab: AppRouter.Tab? { isOn ? value("-demoTab").flatMap(AppRouter.Tab.init(rawValue:)) : nil }
    /// A screen to open on top at launch: `paywall`, `checkIn`, `effect`, `widgetHelp`, `test`, or a Plan screen such as `gaps`.
    static var screen: String? { isOn ? value("-demoScreen") : nil }

    static func seed(_ context: ModelContext, now: Date = Date(), calendar: Calendar = .current) {
        guard !isEmpty else { return }
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }

        // The dose time sits about 95 minutes back, so the hero shows a running gap whenever the shots are taken.
        let taken = max(today.addingTimeInterval(300), now.addingTimeInterval(-95 * 60))
        let minute = calendar.component(.hour, from: taken) * 60 + calendar.component(.minute, from: taken)

        let plan = Plan()
        plan.createdAt = day(-46).addingTimeInterval(8 * 3600)
        plan.medicine = "Ferrous sulfate"
        plan.dose = "200 mg"
        plan.notes = ownWords.note
        plan.timeline = ScheduleTimeline(Schedule(pattern: .everyDay, times: [minute]))
        var rules = GapRule.starting
        if let index = rules.firstIndex(where: { $0.item == .thyroid }) { rules[index].on = true }
        plan.rules = rules
        plan.habits = [Habit(item: .thyroid, minute: 390), Habit(item: .coffeeTea, minute: 540), Habit(item: .dairy, minute: 780),
                       Habit(item: .coffeeTea, minute: 900)]
        plan.tabletsLeft = 18
        plan.nextBloodTest = day(12)
        plan.questions = ownWords.first + "\n" + ownWords.second
        context.insert(plan)

        let skipped: Set<Int> = [-9, -23], unlogged: Set<Int> = [-17]
        for offset in -46...0 where !unlogged.contains(offset) {
            let at = offset == 0 ? taken : day(offset).addingTimeInterval(TimeInterval(minute * 60 + (offset * 7 % 25) * 60))
            context.insert(DoseLog(day: DayKey.of(day(offset), calendar: calendar), slot: 0, takenAt: skipped.contains(offset) ? nil : at))
        }
        context.insert(IntakeLog(item: .coffeeTea, at: taken.addingTimeInterval(-3 * 3600)))
        for offset in [-40, -33, -12, -5] {
            context.insert(IntakeLog(item: .coffeeTea, at: day(offset).addingTimeInterval(TimeInterval(minute * 60 + 2400))))
        }
        let effects: [(Int, SideEffect, Int)] = [(-44, .nausea, 2), (-43, .nausea, 1), (-38, .constipation, 2), (-30, .constipation, 1),
                                                 (-21, .darkStool, 1), (-14, .constipation, 1), (-3, .metallicTaste, 1)]
        for (offset, kind, severity) in effects {
            context.insert(EffectLog(kind: kind, severity: severity, at: day(offset).addingTimeInterval(15 * 3600)))
        }
        let tests: [(Int, BloodMarker, Double, BloodUnit)] = [(-120, .ferritin, 14, .ngPerML), (-48, .ferritin, 9, .ngPerML),
                                                              (-10, .ferritin, 27, .ngPerML), (-48, .hemoglobin, 10.6, .gPerDL),
                                                              (-10, .hemoglobin, 11.9, .gPerDL)]
        for (offset, marker, value, unit) in tests {
            context.insert(BloodTest(marker: marker, value: value, unit: unit, at: day(offset).addingTimeInterval(9 * 3600)))
        }
        let weeks: [[Int]] = [[2, 2, 2, 3, 2], [2, 3, 2, 3, 2], [3, 3, 3, 3, 3], [3, 3, 3, 4, 3], [4, 3, 4, 4, 3], [4, 4, 4, 4, 4]]
        for (index, scores) in weeks.enumerated() {
            let pairs = zip(Feeling.allCases.map(\.rawValue), scores)
            context.insert(CheckIn(scores: Dictionary(uniqueKeysWithValues: pairs), at: day(-39 + index * 7).addingTimeInterval(19 * 3600)))
        }
        try? context.save()
    }
}
