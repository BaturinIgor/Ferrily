import SwiftUI

/// Where the starting gaps come from, with links, and the safety notes every iron leaflet carries.
struct SourcesView: View {
    @Environment(\.openURL) private var openURL

    private struct Source: Identifiable {
        let id: String
        let item: String
        let text: String
        let links: [Link]
    }

    private struct Link: Identifiable {
        let title: String
        let address: String
        var id: String { address }
    }

    private static let nhs = Link(title: "NHS (UK): Ferrous sulfate", address: "https://www.nhs.uk/medicines/ferrous-sulfate/how-and-when-to-take-ferrous-sulfate/")
    private static let smpc = Link(title: "UK product information (emc)", address: "https://www.medicines.org.uk/emc/product/2623/smpc")
    private static let tardyferon = Link(title: "Tardyferon leaflet (Germany)", address: "https://www.apotheken-umschau.de/medikamente/beipackzettel/tardyferon-depot-eisenii-sulfat-80-mg-retardtab-15746892.html")
    private static let goodrx = Link(title: "GoodRx (US): iron interactions", address: "https://www.goodrx.com/classes/iron-supplements/interactions")
    private static let pmda = Link(title: "PMDA (Japan): cefdinir label", address: "https://www.pmda.go.jp/PmdaSearch/iyakuDetail/ResultDataSetPDF/530258_3222013D1059_3_03")

    private var sources: [Source] {
        [
            Source(id: "coffee", item: AvoidItem.coffeeTea.label,
                   text: String(localized: "Starts at 2 hours. The NHS and the German Tardyferon leaflet both name 2 hours."),
                   links: [Self.nhs, Self.tardyferon]),
            Source(id: "dairy", item: AvoidItem.dairy.label,
                   text: String(localized: "Starts at 2 hours, as the NHS says. The Tardyferon leaflet names 2 to 4 hours."),
                   links: [Self.nhs, Self.tardyferon]),
            Source(id: "calcium", item: AvoidItem.calcium.label,
                   text: String(localized: "Starts at 2 hours. UK product information: at least 2 hours from mineral supplements."),
                   links: [Self.smpc]),
            Source(id: "antacid", item: AvoidItem.antacid.label,
                   text: String(localized: "Starts at 2 hours. UK product information: at least 2 hours."),
                   links: [Self.smpc]),
            Source(id: "thyroid", item: AvoidItem.thyroid.label,
                   text: String(localized: "Starts at 4 hours. UK product information says at least 2 hours, US sources at least 4. Ferrily starts with the longer one."),
                   links: [Self.smpc, Self.goodrx]),
            Source(id: "antibiotic", item: AvoidItem.antibiotic.label,
                   text: String(localized: "No starting number: it depends on the antibiotic, from 2 to 3 hours or more. Ask your pharmacist and set it yourself."),
                   links: [Self.smpc, Self.pmda]),
        ]
    }

    var body: some View {
        SettingsPage(title: "Sources and safety") {
            Card(tint: Palette.accentSoft) {
                Text("Ferrily is not a medical device").font(.headline).foregroundStyle(Palette.ink)
                Text("It times the gaps you set and keeps your log. It doesn't tell you whether to take iron, how much, or which gap is right for you. Your doctor, your pharmacist and the leaflet in your pack do.")
                    .foregroundStyle(Palette.ink)
            }
            Card {
                Text("Where the starting gaps come from").font(.headline).foregroundStyle(Palette.ink)
                Footnote("Leaflets differ between countries and products. Read on 24 December 2026.")
                ForEach(sources) { source in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: source.item).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        Text(verbatim: source.text).font(.subheadline).foregroundStyle(Palette.muted)
                        ForEach(source.links) { link in
                            Button { if let url = URL(string: link.address) { openURL(url) } } label: {
                                Text(verbatim: link.title).font(.footnote.weight(.semibold)).frame(minHeight: 32)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            Card {
                Text("From every iron leaflet").font(.headline).foregroundStyle(Palette.ink)
                bullet("Keep iron out of the sight and reach of children. Too much is dangerous for a child: get medical help right away, even if there are no symptoms.")
                bullet("Forgot a dose? Many leaflets say to take it when you remember, unless the next one is nearly due, and never two at once. Check your own leaflet.")
                bullet("Black, tarry or bloody stools, strong stomach pain or an allergic reaction need a doctor right away.")
                bullet("Other medicines can also need a gap from iron. Leaflets name some for bones, Parkinson's and HIV, among others. Ask your pharmacist about yours.")
            }
        }
    }

    private func bullet(_ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "•").foregroundStyle(Palette.accent)
            Text(text).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}
