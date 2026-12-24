import SwiftData
import SwiftUI

struct AddEffectView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind = SideEffect.constipation
    @State private var severity = 1
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Picker("What", selection: $kind) {
                    ForEach(SideEffect.allCases) { Text(verbatim: $0.label).tag($0) }
                }
                Picker("How strong", selection: $severity) {
                    ForEach(1...3, id: \.self) { Text(verbatim: SeverityLabel.text($0)).tag($0) }
                }
                .pickerStyle(.segmented)
                TextField("Note for your doctor (optional)", text: $note, axis: .vertical).lineLimit(1...4)
                Section {
                    if kind == .darkStool {
                        Text("Iron leaflets list darker stools as a common effect. If they are tarry, bloody or come with pain, contact a doctor right away.")
                    } else if severity == 3 {
                        Text("Contact your doctor or pharmacist about a severe side effect.")
                    } else {
                        Text("If a side effect bothers you, your pharmacist or doctor can suggest what to change.")
                    }
                }
                .font(.footnote).foregroundStyle(Palette.muted)
            }
            .navigationTitle("Side effect")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        context.insert(EffectLog(kind: kind, severity: severity,
                                                 note: note.trimmingCharacters(in: .whitespacesAndNewlines), at: Date()))
                        Journal(context: context).save()
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// The weekly check-in: five quick ratings in the user's own judgement.
struct CheckInView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var scores: [Feeling: Int] = [:]
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.gap) {
                    Text("How you felt this week, to show your doctor. Skip any line.")
                        .font(.subheadline).foregroundStyle(Palette.muted)
                    ForEach(Feeling.allCases) { feeling in
                        Card {
                            Label(feeling.label, systemImage: feeling.symbol).font(.headline).foregroundStyle(Palette.ink)
                            HStack(spacing: 8) {
                                ForEach(1...5, id: \.self) { value in
                                    scoreButton(feeling, value)
                                }
                            }
                            HStack {
                                Text("Bad week")
                                Spacer()
                                Text("Good week")
                            }
                            .font(.caption).foregroundStyle(Palette.muted)
                        }
                    }
                    Card {
                        TextField("Anything else? (optional)", text: $note, axis: .vertical).lineLimit(1...4)
                    }
                    Button("Save") { save() }
                        .buttonStyle(FilledButton())
                        .disabled(scores.isEmpty)
                }
                .screen()
            }
            .background(Palette.bg)
            .navigationTitle("Your week")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Not now") { dismiss() } }
            }
        }
    }

    private func scoreButton(_ feeling: Feeling, _ value: Int) -> some View {
        let on = scores[feeling] == value
        return Button {
            scores[feeling] = on ? nil : value
        } label: {
            Text(verbatim: "\(value)")
                .font(.headline)
                .foregroundStyle(on ? .white : Palette.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(on ? Palette.fill : Palette.bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(feeling.label): \(value) of 5"))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func save() {
        let raw = Dictionary(uniqueKeysWithValues: scores.map { ($0.key.rawValue, $0.value) })
        context.insert(CheckIn(scores: raw, note: note.trimmingCharacters(in: .whitespacesAndNewlines), at: Date()))
        Journal(context: context).save()
        dismiss()
    }
}

struct WidgetHelpView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("widgetTipDone") private var widgetTipDone = false

    private let steps: [LocalizedStringKey] = [
        "Touch and hold an empty spot on your Home Screen until the apps jiggle.",
        "Tap Edit, then Add Widget, and search for Ferrily.",
        "Pick a size and tap Add Widget.",
        "For the Lock Screen: touch and hold it, tap Customize, then add Ferrily under the clock.",
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.gap) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 14) {
                            Text(verbatim: "\(index + 1)")
                                .font(.headline).foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Palette.fill, in: Circle())
                            Text(step).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text("After you log your iron, the gap also counts down on your Lock Screen by itself.")
                        .font(.subheadline).foregroundStyle(Palette.muted)
                    Button("Got it") {
                        widgetTipDone = true
                        dismiss()
                    }
                    .buttonStyle(FilledButton())
                }
                .screen()
            }
            .background(Palette.bg)
            .navigationTitle("Add the widget")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}
