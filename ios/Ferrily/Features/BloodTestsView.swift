import Charts
import SwiftData
import SwiftUI

struct BloodTestsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BloodTest.at, order: .reverse) private var tests: [BloodTest]
    @State private var marker = BloodMarker.ferritin
    @State private var adding = false

    private var shown: [BloodTest] { tests.filter { $0.marker == marker } }

    var body: some View {
        NavigationStack {
            List {
                Picker("Test", selection: $marker) {
                    ForEach(BloodMarker.allCases) { Text(verbatim: $0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                if shown.isEmpty {
                    ContentUnavailableView("No results yet", systemImage: "drop",
                                           description: Text("Copy them from your lab report to see how they change."))
                } else {
                    chart.frame(height: 220).padding(.vertical, 8)
                    Section {
                        ForEach(shown) { test in
                            LabeledContent {
                                Text(verbatim: "\(test.value.formatted()) \(test.unitRaw)")
                            } label: {
                                Text(test.at, format: .dateTime.day().month().year())
                            }
                        }
                        .onDelete { offsets in
                            offsets.map { shown[$0] }.forEach(context.delete)
                            try? context.save()
                        }
                    } footer: {
                        Text("Normal ranges differ between labs. Your doctor can tell you what your result means.")
                    }
                }
            }
            .navigationTitle("Blood tests")
            .toolbar { Button("Add", systemImage: "plus") { adding = true } }
            .sheet(isPresented: $adding) { AddBloodTestView(marker: marker, unit: shown.first?.unit) }
        }
    }

    private var chart: some View {
        // The unit of the latest result; older results in other units are converted to it.
        let unit = shown.first?.unit ?? marker.units[0]
        return Chart(shown) { test in
            let value = test.unit.convert(test.value, to: unit)
            LineMark(x: .value("Date", test.at), y: .value(marker.label, value))
                .foregroundStyle(Palette.rustText)
            PointMark(x: .value("Date", test.at), y: .value(marker.label, value))
                .foregroundStyle(Palette.rustText)
        }
        .chartYAxisLabel(unit.rawValue)
    }
}

struct AddBloodTestView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var marker: BloodMarker
    @State private var unit: BloodUnit
    @State private var text = ""
    @State private var date = Date()

    init(marker: BloodMarker, unit: BloodUnit?) {
        _marker = State(initialValue: marker)
        _unit = State(initialValue: unit ?? marker.units[0])
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Test", selection: $marker) {
                    ForEach(BloodMarker.allCases) { Text(verbatim: $0.label).tag($0) }
                }
                .onChange(of: marker) { unit = marker.units[0] }
                TextField("Result", text: $text).keyboardType(.decimalPad)
                Picker("Unit", selection: $unit) {
                    ForEach(marker.units) { Text(verbatim: $0.rawValue).tag($0) }
                }
                DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
            }
            .navigationTitle("Add a result")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let value = LabNumber.parse(text) else { return }
                        context.insert(BloodTest(marker: marker, value: value, unit: unit, at: date))
                        try? context.save()
                        dismiss()
                    }
                    .disabled(LabNumber.parse(text) == nil)
                }
            }
        }
    }
}
