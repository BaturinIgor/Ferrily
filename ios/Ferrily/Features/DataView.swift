import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Backups, the spreadsheet, restoring, and what was deleted in the last 30 days.
struct DataView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<DoseLog> { $0.deletedAt != nil }) private var doses: [DoseLog]
    @Query(filter: #Predicate<IntakeLog> { $0.deletedAt != nil }) private var intakes: [IntakeLog]
    @Query(filter: #Predicate<EffectLog> { $0.deletedAt != nil }) private var effects: [EffectLog]
    @Query(filter: #Predicate<BloodTest> { $0.deletedAt != nil }) private var tests: [BloodTest]
    @Query(filter: #Predicate<CheckIn> { $0.deletedAt != nil }) private var checkIns: [CheckIn]

    @State private var backup: URL?
    @State private var sheet: URL?
    @State private var copies: [LocalCopies.Copy] = []
    @State private var importing = false
    @State private var pending: Pending?
    @State private var message: String?

    /// A restore waiting for the user's yes.
    private struct Pending: Identifiable {
        let id = UUID()
        let snapshot: Snapshot
        let date: Date
    }

    private var journal: Journal { Journal(context: context) }

    var body: some View {
        SettingsPage(title: "Your data") {
            Card {
                Text("Where your data lives").font(.headline).foregroundStyle(Palette.ink)
                Text("Only on this iPhone. There is no account and no server, and nothing is sent anywhere unless you share it yourself. Your iPhone backup includes it.")
                    .foregroundStyle(Palette.muted)
            }
            Card {
                Text("Take it with you").font(.headline).foregroundStyle(Palette.ink)
                if let backup {
                    ShareLink(item: backup) { Label("Save a backup file", systemImage: "square.and.arrow.up") }
                        .buttonStyle(QuietButton())
                }
                if let sheet {
                    ShareLink(item: sheet) { Label("Export a spreadsheet", systemImage: "tablecells") }
                        .buttonStyle(QuietButton())
                }
                Button { importing = true } label: { Label("Restore from a backup file", systemImage: "arrow.down.doc") }
                    .buttonStyle(QuietButton())
                Footnote("A backup file brings everything back on a new iPhone. Restoring replaces what is here, after a copy of it is kept below.")
            }
            if !copies.isEmpty { copiesCard }
            deletedCard
        }
        .task { reload() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result { read(url) }
        }
        .confirmationDialog("Replace everything on this iPhone?", isPresented: restoring, titleVisibility: .visible, presenting: pending) { pending in
            Button("Replace with the copy from \(pending.date.formatted(date: .abbreviated, time: .shortened))", role: .destructive) {
                restore(pending)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("What is here now is kept as a copy first, so you can come back to it.")
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private var restoring: Binding<Bool> {
        Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })
    }

    private var copiesCard: some View {
        Card {
            Text("Copies on this iPhone").font(.headline).foregroundStyle(Palette.ink)
            Footnote("Ferrily keeps one copy a day for a week, and one before every restore.")
            ForEach(copies) { copy in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: copy.takenAt.formatted(date: .abbreviated, time: .shortened)).foregroundStyle(Palette.ink)
                        copy.reason == .daily ? Text("Daily copy") : Text("Kept before a restore")
                    }
                    .font(.subheadline)
                    Spacer(minLength: 8)
                    Button("Restore") {
                        if let snapshot = try? LocalCopies.standard.read(copy) {
                            pending = Pending(snapshot: snapshot, date: copy.takenAt)
                        } else {
                            message = String(localized: "This copy can't be read.")
                        }
                    }
                    .buttonStyle(QuietButton())
                }
                .frame(minHeight: 44)
                .foregroundStyle(Palette.muted)
            }
        }
    }

    private struct Deleted: Identifiable {
        let id: UUID
        let title: String
        let at: Date
        let deletedAt: Date
        let restore: () -> Void
    }

    private var deleted: [Deleted] {
        let journal = journal
        var rows: [Deleted] = []
        rows += doses.map { row in
            Deleted(id: row.rowID, title: String(localized: "Iron"), at: row.takenAt ?? row.loggedAt, deletedAt: row.deletedAt ?? .now) { journal.restore(row) }
        }
        rows += intakes.map { row in
            Deleted(id: row.rowID, title: row.intake?.item.label ?? "", at: row.at, deletedAt: row.deletedAt ?? .now) { journal.restore(row) }
        }
        rows += effects.map { row in
            Deleted(id: row.rowID, title: row.record?.kind.label ?? "", at: row.at, deletedAt: row.deletedAt ?? .now) { journal.restore(row) }
        }
        rows += tests.map { row in
            Deleted(id: row.rowID, title: "\(row.marker.label) \(row.value.formatted()) \(row.unit.rawValue)", at: row.at,
                    deletedAt: row.deletedAt ?? .now) { journal.restore(row) }
        }
        rows += checkIns.map { row in
            Deleted(id: row.rowID, title: String(localized: "Weekly check-in"), at: row.at, deletedAt: row.deletedAt ?? .now) { journal.restore(row) }
        }
        return rows.sorted { $0.deletedAt > $1.deletedAt }
    }

    private var deletedCard: some View {
        Card {
            Text("Recently deleted").font(.headline).foregroundStyle(Palette.ink)
            let rows = deleted
            if rows.isEmpty {
                Text("Nothing. What you delete stays here for 30 days.").foregroundStyle(Palette.muted)
            }
            ForEach(rows) { row in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: row.title).foregroundStyle(Palette.ink)
                        Text(verbatim: row.at.formatted(date: .abbreviated, time: .shortened)).font(.subheadline).foregroundStyle(Palette.muted)
                    }
                    Spacer(minLength: 8)
                    Button("Put back") { row.restore() }.buttonStyle(QuietButton())
                }
                .frame(minHeight: 44)
            }
        }
    }

    private func reload() {
        backup = try? DataSafety.exportFile(journal)
        sheet = try? DataSafety.exportSpreadsheet(journal)
        copies = LocalCopies.standard.list().sorted { $0.takenAt > $1.takenAt }
    }

    private func read(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let file = try BackupFile.decode(Data(contentsOf: url))
            pending = Pending(snapshot: file.data, date: file.exportedAt)
        } catch BackupFile.ReadError.newerVersion {
            message = String(localized: "This backup was made by a newer Ferrily. Update the app, then try again.")
        } catch BackupFile.ReadError.damaged {
            message = String(localized: "This backup file is damaged. Nothing was changed.")
        } catch {
            message = String(localized: "This isn't a Ferrily backup file. Nothing was changed.")
        }
    }

    private func restore(_ pending: Pending) {
        do {
            try DataSafety.restore(pending.snapshot, journal: journal, copies: .standard)
            message = String(localized: "Restored.")
        } catch {
            message = String(localized: "The restore didn't work. Nothing was changed.")
        }
        reload()
    }
}
