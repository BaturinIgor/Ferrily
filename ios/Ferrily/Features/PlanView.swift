import SwiftData
import SwiftUI
import UserNotifications

/// The plan and everything around it: the iron, schedule, gaps, reminders, tablets, colors, data and sources.
struct PlanView: View {
    @Bindable var plan: Plan

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @State private var store = PlusStore.shared
    @State private var path: [Screen] = Demo.screen.flatMap(Screen.init(rawValue:)).map { [$0] } ?? []

    enum Screen: String, Hashable { case schedule, gaps, planner, reminders, tablets, colors, data, sources }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: Metrics.gap) {
                    ironCard
                    Card {
                        link(.schedule, "Schedule", "calendar.badge.clock", detail: plan.timeline.current.summary)
                        line
                        link(.gaps, "Gaps", "arrow.left.and.right", detail: gapSummary)
                        line
                        link(.planner, "Fit iron into my day", "clock.badge.checkmark", plus: !store.isPlus)
                    }
                    Card {
                        link(.reminders, "Reminders", "bell")
                        line
                        link(.tablets, "Tablets left", "pills", detail: plan.tabletsLeft.map { String($0) })
                        line
                        link(.colors, "Colors", "paintpalette", detail: plan.theme.label)
                    }
                    Card {
                        link(.data, "Your data and backups", "externaldrive")
                        line
                        link(.sources, "Sources and safety", "book")
                    }
                    Card {
                        Button { AppRouter.shared.showPlus(.settings) } label: {
                            row("Ferrily Plus", "sparkles", detail: store.isPlus ? String(localized: "Active") : nil)
                        }
                        line
                        Button { openURL(supportMail) } label: { row("Write to us", "envelope") }
                        line
                        Button { openURL(Plus.privacyPolicy) } label: { row("Privacy Policy", "hand.raised") }
                    }
                    .buttonStyle(.plain)
                    Text("Not a medical device. Ferrily times the gaps you set and keeps your log. Follow your prescriber.")
                        .font(.footnote).foregroundStyle(Palette.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: "Ferrily \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
                .screen()
            }
            .background(Palette.bg)
            .navigationTitle("Plan")
            .navigationDestination(for: Screen.self) { screen in
                switch screen {
                case .schedule: ScheduleScreen(plan: plan)
                case .gaps: GapsScreen(plan: plan)
                case .planner: PlannerView(plan: plan)
                case .reminders: RemindersScreen(plan: plan)
                case .tablets: TabletsScreen(plan: plan)
                case .colors: ColorsScreen(plan: plan)
                case .data: DataView()
                case .sources: SourcesView()
                }
            }
        }
    }

    private var ironCard: some View {
        Card {
            Text("Your iron").font(.headline).foregroundStyle(Palette.ink)
            TextField("Name on the pack", text: $plan.medicine).frame(minHeight: 44)
            line
            TextField("Dose on the label", text: $plan.dose).frame(minHeight: 44)
            line
            TextField("How I take it, for example with orange juice", text: $plan.notes, axis: .vertical)
                .lineLimit(1...3).frame(minHeight: 44)
        }
        .onChange(of: plan.medicine) { save() }
        .onChange(of: plan.dose) { save() }
        .onChange(of: plan.notes) { save() }
    }

    private var line: some View { Divider().overlay(Palette.line) }

    private var gapSummary: String {
        let count = plan.rules.filter(\.isActive).count
        return String(localized: "\(count) on")
    }

    private var supportMail: URL {
        URL(string: "mailto:\(Plus.supportEmail)?subject=Ferrily") ?? Plus.privacyPolicy
    }

    private func link(_ screen: Screen, _ title: LocalizedStringKey, _ symbol: String, detail: String? = nil, plus: Bool = false) -> some View {
        NavigationLink(value: screen) { row(title, symbol, detail: detail, plus: plus) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plan.\(screen.rawValue)")
    }

    private func row(_ title: LocalizedStringKey, _ symbol: String, detail: String? = nil, plus: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Palette.accent).frame(width: 28)
            Text(title).foregroundStyle(Palette.ink)
            if plus { PlusBadge() }
            Spacer(minLength: 8)
            if let detail {
                Text(verbatim: detail).font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.trailing)
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.idle)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func save() { Journal(context: context).save() }
}

/// A settings page: a scrolling column of cards on the app background.
struct SettingsPage<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.gap) { content }.screen()
        }
        .background(Palette.bg)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct Footnote: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text).font(.footnote).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
    }
}

struct ScheduleScreen: View {
    @Bindable var plan: Plan
    @Environment(\.modelContext) private var context
    @State private var schedule = Schedule()
    @State private var loaded = false

    var body: some View {
        SettingsPage(title: "Schedule") {
            Card { ScheduleEditor(schedule: $schedule) }
            Footnote("Copy it from your prescription or the label. A change counts from today, or from tomorrow if today already has a log. The days before keep the schedule they had.")
            if !schedule.hasDays {
                Text("Choose at least one day.").font(.footnote).foregroundStyle(Palette.accent)
            }
        }
        .onAppear {
            guard !loaded else { return }
            schedule = plan.timeline.current
            loaded = true
        }
        .onChange(of: schedule) {
            guard loaded, schedule.hasDays else { return }
            var timeline = plan.timeline
            var next = schedule
            if next.anchorDay.isEmpty { next.anchorDay = DayKey.of(Date(), calendar: .current) }
            // Today keeps its schedule once something is logged, so the log stays on the right dose.
            let today = DayKey.of(Date(), calendar: .current)
            let logged = Journal(context: context).doses.contains { $0.day == today }
            let from = logged ? Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date() : Date()
            timeline.set(next, from: DayKey.of(from, calendar: .current))
            plan.timeline = timeline
            Journal(context: context).save()
        }
    }
}

struct GapsScreen: View {
    @Bindable var plan: Plan
    @Environment(\.modelContext) private var context

    private var rules: Binding<[GapRule]> {
        Binding(get: { plan.rules }, set: { plan.rules = $0; Journal(context: context).save() })
    }

    var body: some View {
        SettingsPage(title: "Gaps") {
            Card { GapsEditor(rules: rules) }
            Footnote("These numbers start from public leaflets, and leaflets differ. Change them to what your doctor or pharmacist told you.")
            NavigationLink(value: PlanView.Screen.sources) { Text("Where the starting numbers come from") }
                .font(.footnote.weight(.semibold))
        }
    }
}

struct RemindersScreen: View {
    @Bindable var plan: Plan
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @State private var status = UNAuthorizationStatus.notDetermined

    var body: some View {
        SettingsPage(title: "Reminders") {
            if status == .denied {
                Card(tint: Palette.accentSoft) {
                    Text("Notifications are off for Ferrily").font(.headline).foregroundStyle(Palette.ink)
                    Text("Turn them on in Settings to get reminders.").foregroundStyle(Palette.muted)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(QuietButton())
                }
            } else if status == .notDetermined {
                Card(tint: Palette.accentSoft) {
                    Text("Reminders need your OK").font(.headline).foregroundStyle(Palette.ink)
                    Button("Allow notifications") {
                        Task { _ = await ReminderScheduler.requestPermission(); await check(); AppHub.refreshSoon() }
                    }
                    .buttonStyle(FilledButton())
                }
            }
            Card {
                toggle("Time for iron", $plan.remindDose)
                toggle("The gap is over", $plan.remindWindow)
                toggle("Last call before a gap closes the day", $plan.remindLastCall)
                toggle("Tablets are running low", $plan.remindRefill)
                toggle("Weekly check-in", $plan.remindCheckIn)
            }
            Footnote("The \"I took it\" button on a reminder logs the dose without opening the app.")
        }
        .task { await check() }
        .onChange(of: phase) { Task { await check() } }
    }

    private func toggle(_ title: LocalizedStringKey, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) { Text(title).foregroundStyle(Palette.ink) }
            .tint(Palette.fill)
            .frame(minHeight: 44)
            .onChange(of: value.wrappedValue) { Journal(context: context).save() }
    }

    private func check() async {
        status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
}

struct TabletsScreen: View {
    @Bindable var plan: Plan
    @Environment(\.modelContext) private var context

    private var counting: Binding<Bool> {
        Binding(get: { plan.tabletsLeft != nil }, set: { plan.tabletsLeft = $0 ? 30 : nil; save() })
    }

    private var left: Binding<Int> {
        Binding(get: { plan.tabletsLeft ?? 0 }, set: { plan.tabletsLeft = $0; save() })
    }

    private var perDose: Binding<Int> {
        Binding(get: { plan.tabletsPerDose }, set: { plan.tabletsPerDose = $0; save() })
    }

    var body: some View {
        SettingsPage(title: "Tablets left") {
            Card {
                Toggle(isOn: counting) { Text("Count my tablets").foregroundStyle(Palette.ink) }
                    .tint(Palette.fill).frame(minHeight: 44)
                if plan.tabletsLeft != nil {
                    Stepper(value: left, in: 0...999) { Text("Left: \(left.wrappedValue)").foregroundStyle(Palette.ink) }
                        .frame(minHeight: 44)
                    Stepper(value: perDose, in: 1...6) { Text("Per dose: \(perDose.wrappedValue)").foregroundStyle(Palette.ink) }
                        .frame(minHeight: 44)
                }
            }
            Footnote("Every logged dose takes tablets off the count. Ferrily reminds you when about a week is left.")
        }
    }

    private func save() { Journal(context: context).save() }
}

struct ColorsScreen: View {
    @Bindable var plan: Plan
    @Environment(\.modelContext) private var context
    @State private var store = PlusStore.shared

    var body: some View {
        SettingsPage(title: "Colors") {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(DialTheme.allCases) { theme in tile(theme) }
            }
            Footnote("The color of the dial in the app and on your widgets.")
        }
    }

    private func tile(_ theme: DialTheme) -> some View {
        let selected = plan.theme == theme
        let locked = !theme.isFree && !store.isPlus
        return Button {
            if locked { AppRouter.shared.showPlus(.themes); return }
            plan.theme = theme
            Journal(context: context).save()
        } label: {
            VStack(spacing: 10) {
                DialRing(arcs: DialArc.around(minute: 480, gap: 150), doses: [1.0 / 3], now: 0.42, theme: theme, width: 12)
                    .frame(height: 96)
                HStack(spacing: 6) {
                    Text(verbatim: theme.label).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    if locked { PlusBadge() }
                    if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(.white) }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(theme.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(selected ? Palette.ink : .clear, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: theme.label))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
