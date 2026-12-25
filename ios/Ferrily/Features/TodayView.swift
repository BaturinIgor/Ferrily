import StoreKit
import SwiftData
import SwiftUI
import UserNotifications

struct TodayView: View {
    let plan: Plan

    @Environment(\.modelContext) private var context
    @Environment(\.requestReview) private var requestReview
    @Query(filter: #Predicate<DoseLog> { $0.deletedAt == nil }, sort: \DoseLog.loggedAt, order: .reverse)
    private var doseLogs: [DoseLog]
    @Query(filter: #Predicate<IntakeLog> { $0.deletedAt == nil }, sort: \IntakeLog.at, order: .reverse)
    private var intakeLogs: [IntakeLog]
    @Query(filter: #Predicate<EffectLog> { $0.deletedAt == nil }, sort: \EffectLog.at, order: .reverse)
    private var effectLogs: [EffectLog]
    @Query(filter: #Predicate<BloodTest> { $0.deletedAt == nil }) private var tests: [BloodTest]
    @Query(filter: #Predicate<CheckIn> { $0.deletedAt == nil }) private var checkIns: [CheckIn]

    @AppStorage("widgetTipDone") private var widgetTipDone = false
    @State private var sheet: Sheet? = Demo.screen.flatMap(Sheet.init(rawValue:))
    @State private var confirmingEarly = false
    @State private var milestone: CourseStats.Milestone?
    @State private var canAskForReminders = false
    @State private var editing: TimeEdit?

    private enum Sheet: String, Identifiable {
        case effect, checkIn, widgetHelp
        var id: String { rawValue }
    }

    private var journal: Journal { Journal(context: context) }
    private var calendar: Calendar { .current }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            content(now: timeline.date)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .effect: AddEffectView()
            case .checkIn: CheckInView()
            case .widgetHelp: WidgetHelpView()
            }
        }
        .sheet(item: $editing) { TimeEditSheet(edit: $0) }
        .sensoryFeedback(.success, trigger: doseLogs.count)
        .task {
            if Demo.isLive {
                // The Lock Screen picture for the App Store: the same countdown the demo dial shows.
                let now = Date()
                GapActivityController.reconcile(.window(taken: now.addingTimeInterval(-35 * 60), until: now.addingTimeInterval(25 * 60)), now: now)
            }
            guard !Demo.isOn else { return }
            canAskForReminders = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined
        }
    }

    private func content(now: Date) -> some View {
        let doses = DoseRecord.merged(doseLogs.map(\.record))
        let glance = GlanceData(timeline: plan.timeline, rules: plan.rules, doses: doses,
                                intakes: intakeLogs.compactMap(\.intake), theme: plan.theme)
        let day = IronDay.make(timeline: glance.timeline, rules: glance.rules, doses: doses, intakes: glance.intakes,
                               now: now, calendar: calendar)
        let state = GlanceState.make(glance, now: now, calendar: calendar)
        let course = CourseStats.make(started: plan.createdAt, doses: doses, tests: tests.map(\.record),
                                      checkIns: checkIns.map(\.record), nextTest: plan.nextBloodTest, now: now, calendar: calendar)
        return ZStack(alignment: .top) {
            Palette.bg.ignoresSafeArea()
            Color(hex: plan.theme.colors[0]).frame(height: 360).ignoresSafeArea(edges: .top)
            ScrollView {
                VStack(spacing: Metrics.gap) {
                    hero(glance, day: day, state: state, course: course, now: now)
                    VStack(spacing: Metrics.gap) {
                        if let milestone { milestoneCard(milestone) }
                        if canAskForReminders { remindersCard }
                        if course.checkInDue { checkInCard }
                        gapsCard(day, rules: glance.rules.filter(\.isActive), now: now)
                        courseCard(course)
                        if !widgetTipDone && course.dosesTaken > 0 { widgetCard }
                        logCard(now: now)
                    }
                    .padding(.horizontal, Metrics.edge)
                    .padding(.bottom, Metrics.gap)
                }
            }
            // Scrolled rows must not show through the status bar: a background reaches up into the safe area.
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(Color(hex: plan.theme.colors[0]))
            }
        }
    }

    // MARK: Hero

    private func hero(_ glance: GlanceData, day: IronDay, state: GlanceState, course: CourseStats, now: Date) -> some View {
        let ring = glance.ring(now: now, calendar: calendar)
        return VStack(spacing: 18) {
            HStack {
                Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                Spacer()
                Text("Day \(course.day)")
                    .font(.footnote.weight(.bold)).foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .glassPill()
            }
            DialRing(arcs: ring.arcs, doses: ring.doses, now: ring.now, theme: plan.theme)
                .overlay { answer(state, day: day, now: now).padding(54) }
                .frame(maxWidth: 330)
                .animation(.spring(duration: 0.6), value: ring.arcs)
                .accessibilityElement(children: .combine)
                .accessibilityHint(Text("The ring shows 24 hours. The bright part is the gap you set around iron."))
            if let dose = day.pending.first {
                VStack(spacing: 4) {
                    Button {
                        if day.block == nil { log(dose, takenAt: now) } else { confirmingEarly = true }
                    } label: {
                        Text("I took it")
                    }
                    .buttonStyle(HeroButton(theme: plan.theme))
                    .accessibilityIdentifier("take")
                    .confirmationDialog("A gap you set hasn't passed yet", isPresented: $confirmingEarly, titleVisibility: .visible) {
                        Button("I already took it") { log(dose, takenAt: now) }
                        Button("Not yet", role: .cancel) {}
                    }
                    Button("Skip this one") { log(dose, takenAt: nil) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                        .frame(minHeight: 44)
                }
            }
        }
        .padding(.horizontal, Metrics.edge)
        .padding(.top, 8)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity)
        .background {
            plan.theme.background
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 36, bottomTrailingRadius: 36, style: .continuous))
                .ignoresSafeArea(edges: .top)
        }
    }

    /// The one answer for right now, in the middle of the ring.
    private func answer(_ state: GlanceState, day: IronDay, now: Date) -> some View {
        VStack(spacing: 4) {
            switch state {
            case .takeNow:
                Text("Your gaps are clear").font(.subheadline.weight(.semibold)).opacity(0.85)
                Text("Iron time").font(.system(size: 38, weight: .bold, design: .rounded))
                if let dose = day.pending.first { Text(verbatim: dose.at.clock).font(.subheadline).opacity(0.85) }
            case .blocked(let until):
                Text("Gap ends").font(.subheadline.weight(.semibold)).opacity(0.85)
                Text(verbatim: until.clock(from: now)).font(.system(size: 46, weight: .bold, design: .rounded))
                if let item = day.block?.item { Text(verbatim: item.label).font(.subheadline).opacity(0.85) }
            case .window(_, let until):
                Text("Gap after iron ends").font(.subheadline.weight(.semibold)).opacity(0.85)
                Text(verbatim: until.clock(from: now)).font(.system(size: 46, weight: .bold, design: .rounded))
                Text(timerInterval: now...max(now, until), countsDown: true)
                    .font(.subheadline.monospacedDigit()).opacity(0.85)
            case .next(let date):
                (day.hasDosesToday ? Text("Next iron") : Text("No iron today")).font(.subheadline.weight(.semibold)).opacity(0.85)
                Text(verbatim: date.clock).font(.system(size: 46, weight: .bold, design: .rounded))
                if !calendar.isDate(date, inSameDayAs: now) {
                    Text(date, format: .dateTime.weekday(.wide)).font(.subheadline).opacity(0.85)
                }
            case .nothingPlanned:
                Text("No iron planned").font(.system(size: 28, weight: .bold, design: .rounded))
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.5)
    }

    // MARK: Cards

    private func gapsCard(_ day: IronDay, rules: [GapRule], now: Date) -> some View {
        Card {
            Text("Your gaps").font(.headline).foregroundStyle(Palette.ink)
            ForEach(rules) { rule in
                gapRow(rule, answer: day.answers[rule.item] ?? .clear, now: now)
                if rule.id != rules.last?.id { Divider() }
            }
            if rules.isEmpty {
                Text("No gaps are turned on. You can set them in Plan.").foregroundStyle(Palette.muted)
            }
            Text("Timed from the gaps you set. Follow the leaflets of your other medicines too.")
                .font(.footnote).foregroundStyle(Palette.muted)
        }
    }

    private func gapRow(_ rule: GapRule, answer: IronDay.Answer, now: Date) -> some View {
        HStack(spacing: 12) {
            Image(systemName: rule.item.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(answer == .clear ? Palette.good : Palette.accent)
                .frame(width: 40, height: 40)
                .background(answer == .clear ? Palette.goodSoft : Palette.accentSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: rule.item.label).font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
                gapText(answer, now: now)
                    .font(.subheadline)
                    .foregroundStyle(answer == .clear ? Palette.good : Palette.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button("Log") { journal.logIntake(rule.item, at: Date()) }
                .buttonStyle(QuietButton())
                .accessibilityLabel(Text("Log: \(rule.item.label)"))
        }
        .frame(minHeight: 52)
    }

    @ViewBuilder
    private func gapText(_ answer: IronDay.Answer, now: Date) -> some View {
        switch answer {
        case .clear:
            Text("Clear of your iron gap")
        case .wait(let until):
            Text("Gap ends \(until.clock(from: now))")
        case .delaysDose(let from, let to):
            Text("Now would put your \(from.clock(from: now)) iron inside the gap until \(to.clock(from: now))")
        }
    }

    private func courseCard(_ course: CourseStats) -> some View {
        Button { AppRouter.shared.tab = .course } label: {
            Card {
                HStack(alignment: .top, spacing: 12) {
                    Stat(value: "\(course.dosesTaken)", caption: "Doses taken")
                    if let since = course.sinceLastTest {
                        Stat(value: "\(since)", caption: "Doses since last test")
                    }
                    if let days = course.daysToNextTest {
                        Stat(value: "\(days)", caption: "Days to next test")
                    }
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Palette.muted)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Opens your course"))
    }

    private var checkInCard: some View {
        Card(tint: Palette.accentSoft) {
            Text("How was your week?").font(.headline).foregroundStyle(Palette.ink)
            Text("Ten seconds, once a week. It becomes a line you can show your doctor.")
                .font(.subheadline).foregroundStyle(Palette.muted)
            Button("Check in") { sheet = .checkIn }.buttonStyle(FilledButton())
        }
    }

    private var widgetCard: some View {
        Card {
            HStack(alignment: .top) {
                Text("See it without opening the app").font(.headline).foregroundStyle(Palette.ink)
                Spacer()
                Button { widgetTipDone = true } label: {
                    Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(Palette.muted)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(Text("Dismiss"))
            }
            Text("Add the Ferrily widget to your Home or Lock Screen to see when your gap ends.")
                .font(.subheadline).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            Button("Show me how") { sheet = .widgetHelp }.buttonStyle(QuietButton())
        }
    }

    private var remindersCard: some View {
        Card(tint: Palette.accentSoft) {
            Text("Want a nudge?").font(.headline).foregroundStyle(Palette.ink)
            Text("Ferrily can remind you when it's time for iron and when your gap is over.")
                .font(.subheadline).foregroundStyle(Palette.muted)
            HStack(spacing: 10) {
                Button("Turn on reminders") {
                    Task {
                        _ = await ReminderScheduler.requestPermission()
                        canAskForReminders = false
                        AppHub.refreshSoon()
                    }
                }
                .buttonStyle(FilledButton())
                Button("Not now") { canAskForReminders = false }.buttonStyle(QuietButton())
            }
        }
    }

    private func milestoneCard(_ milestone: CourseStats.Milestone) -> some View {
        Card(tint: Palette.goodSoft) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill").font(.title2).foregroundStyle(Palette.good).accessibilityHidden(true)
                Group {
                    switch milestone {
                    case .firstDose: Text("First dose logged. You're set.")
                    case .doses(let count): Text("\(count) doses logged on this course.")
                    }
                }
                .font(.headline).foregroundStyle(Palette.ink)
            }
        }
    }

    private func logCard(now: Date) -> some View {
        let today = DayKey.of(now, calendar: calendar)
        let doses = doseLogs.filter { $0.day == today }
        let intakes = intakeLogs.filter { calendar.isDate($0.at, inSameDayAs: now) }
        let effects = effectLogs.filter { calendar.isDate($0.at, inSameDayAs: now) }
        return Card {
            Text("Logged today").font(.headline).foregroundStyle(Palette.ink)
            ForEach(doses) { log in
                logRow(log.takenAt.map { String(localized: "Iron, \($0.clock)") } ?? String(localized: "Iron skipped"),
                       edit: log.takenAt.map { taken in
                           TimeEdit(title: String(localized: "Iron"), date: taken) { log.takenAt = $0; journal.save() }
                       }) {
                    journal.remove(log)
                }
            }
            ForEach(intakes) { log in
                logRow("\(log.intake?.item.label ?? ""), \(log.at.clock)",
                       edit: TimeEdit(title: log.intake?.item.label ?? "", date: log.at) { log.at = $0; journal.save() }) {
                    journal.remove(log)
                }
            }
            ForEach(effects) { log in
                logRow("\(log.record?.kind.label ?? ""), \(SeverityLabel.text(log.severity))", edit: nil) { journal.remove(log) }
            }
            if doses.isEmpty && intakes.isEmpty && effects.isEmpty {
                Text("Nothing yet").foregroundStyle(Palette.muted)
            }
            HStack(spacing: 10) {
                Button("Side effect") { sheet = .effect }.buttonStyle(QuietButton())
                Button("Extra iron") { journal.logExtra(at: Date()) }.buttonStyle(QuietButton())
            }
        }
    }

    private func logRow(_ text: String, edit: TimeEdit?, undo: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: text).foregroundStyle(Palette.ink)
            Spacer()
            if let edit {
                Button { editing = edit } label: {
                    Image(systemName: "clock.arrow.circlepath").foregroundStyle(Palette.accent).frame(width: 44, height: 44)
                }
                .accessibilityLabel(Text("Change the time: \(text)"))
            }
            Button("Undo", action: undo)
                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel(Text("Undo: \(text)"))
        }
    }

    private func log(_ dose: PlannedDose, takenAt: Date?) {
        // The real clock, not the screenshot clock.
        let result = journal.log(dose, takenAt: takenAt == nil ? nil : Date())
        if case .logged(let total) = result, takenAt != nil {
            withAnimation { milestone = CourseStats.milestone(afterDose: total) }
            // Asked at a good moment, after two weeks and after two months of doses. iOS decides whether to show it.
            if (total == 14 || total == 60), !Demo.isOn {
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    requestReview()
                }
            }
        }
    }
}
