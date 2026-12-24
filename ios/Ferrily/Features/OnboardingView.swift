import SwiftData
import SwiftUI

/// Three questions, then the dial. No account, no diagnosis, no permission prompts before there is something to see.
struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @State private var step = Demo.step
    @State private var medicine = ""
    @State private var dose = ""
    @State private var schedule = Schedule(times: [480], anchorDay: DayKey.of(Date(), calendar: .current))
    @State private var rules = GapRule.starting

    private let last = 3

    var body: some View {
        if step == 0 { welcome } else { questions }
    }

    // MARK: Welcome

    private var welcome: some View {
        let theme = DialTheme.ember
        return ZStack {
            theme.background.ignoresSafeArea()
            VStack(spacing: 24) {
                Spacer(minLength: 0)
                ZStack {
                    DialRing(arcs: DialArc.around(minute: 480, gap: 120), doses: [480.0 / 1440], now: 9.5 / 24, theme: theme, width: 20)
                    VStack(spacing: 2) {
                        Text("Coffee from").font(.subheadline).foregroundStyle(.white.opacity(0.75))
                        Text(verbatim: MinuteLabel.text(600)).font(.system(size: 44, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                    }
                }
                .frame(maxWidth: 260)
                .accessibilityHidden(true)
                VStack(spacing: 10) {
                    Text("Iron on one side, coffee on the other")
                        .font(.largeTitle.weight(.heavy)).foregroundStyle(.white).multilineTextAlignment(.center)
                    Text("Ferrily times the gaps you were told to keep and reminds you when they end.")
                        .font(.body).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                VStack(spacing: 12) {
                    Button("Set up my plan") { withAnimation { step = 1 } }
                        .buttonStyle(HeroButton(theme: theme))
                        .accessibilityIdentifier("startSetup")
                    Text("Not a medical device. Ferrily doesn't tell you whether you need iron or how much. Follow your prescriber.")
                        .font(.footnote).foregroundStyle(.white.opacity(0.75)).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
        }
    }

    // MARK: Questions

    private var questions: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { withAnimation { step -= 1 } } label: {
                    Image(systemName: "chevron.left").font(.headline).frame(width: 44, height: 44)
                }
                .accessibilityLabel(Text("Back"))
                ProgressView(value: Double(step), total: Double(last)).tint(Palette.fill)
                Text(verbatim: "\(step)/\(last)").font(.footnote.monospacedDigit()).foregroundStyle(Palette.muted)
            }
            .padding(.horizontal, Metrics.edge)
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.gap) {
                    switch step {
                    case 1: scheduleStep
                    case 2: gapsStep
                    default: nameStep
                    }
                }
                .screen()
            }
            Button {
                if step < last { withAnimation { step += 1 } } else { finish() }
            } label: {
                step < last ? Text("Next") : Text("Show my day")
            }
            .buttonStyle(FilledButton())
            .disabled(!schedule.hasDays)
            .accessibilityIdentifier("next")
            .padding(.horizontal, Metrics.edge).padding(.vertical, 12)
        }
        .background(Palette.bg)
        .tint(Palette.accent)
    }

    private func heading(_ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.title.weight(.heavy)).foregroundStyle(Palette.ink)
            Text(detail).foregroundStyle(Palette.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var scheduleStep: some View {
        heading("When do you take your iron?", "Copy it from your prescription or the label. You can change it any time.")
        Card { ScheduleEditor(schedule: $schedule) }
    }

    @ViewBuilder
    private var gapsStep: some View {
        heading("What should stay away from it?", "Switch on what applies to you.")
        Card { GapsEditor(rules: $rules) }
        Text("The gaps start from public leaflets, and leaflets differ. Change them to what your doctor or pharmacist told you.")
            .font(.footnote).foregroundStyle(Palette.muted)
    }

    @ViewBuilder
    private var nameStep: some View {
        heading("What's on the pack?", "Optional. It shows up in reminders and in the summary for your doctor.")
        Card {
            TextField("Name, for example Ferrous sulfate", text: $medicine).frame(minHeight: 44)
            Divider().overlay(Palette.line)
            TextField("Dose on the label, for example 200 mg", text: $dose).frame(minHeight: 44)
        }
        Text("Everything stays on this iPhone. There is no account.")
            .font(.footnote).foregroundStyle(Palette.muted)
    }

    private func finish() {
        let plan = Plan()
        plan.medicine = medicine.trimmingCharacters(in: .whitespaces)
        plan.dose = dose.trimmingCharacters(in: .whitespaces)
        plan.timeline = ScheduleTimeline(schedule)
        plan.rules = rules
        context.insert(plan)
        Journal(context: context).save()
    }
}
