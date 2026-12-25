import StoreKit
import SwiftUI

/// Ferrily Plus. Price, period, renewal terms, Restore, Terms and Privacy are all on this one screen,
/// and the close button is there from the first frame.
struct PaywallView: View {
    let source: Plus.Source

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var store = PlusStore.shared
    @State private var choice = Plus.Plan.yearly
    @State private var busy = false
    @State private var failed = false

    private var features: [Plus.Feature] {
        // The one the user just asked for comes first.
        let first: Plus.Feature? = switch source {
        case .planner: .planner
        case .report: .report
        case .patterns: .patterns
        case .themes: .themes
        case .onboarding, .settings, .link: nil
        }
        return (first.map { [$0] } ?? []) + Plus.Feature.allCases.filter { $0 != first }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    ForEach(features) { feature in row(feature) }
                    Text("Logging, reminders, widgets, the calendar, blood tests, check-ins and backups stay free.")
                        .font(.footnote).foregroundStyle(Palette.muted)
                    if store.isPlus {
                        Card(tint: Palette.goodSoft) {
                            Label("You have Ferrily Plus. Thank you!", systemImage: "checkmark.seal.fill")
                                .font(.headline).foregroundStyle(Palette.good)
                        }
                    } else {
                        plans
                    }
                    if store.isPlus { legal }
                }
                .screen()
            }
            .background(Palette.bg)
            .safeAreaInset(edge: .bottom) { if !store.isPlus { buyBar } }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text("Close"))
                        .accessibilityIdentifier("closePaywall")
                }
            }
            .alert("The purchase didn't go through", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("You were not charged. Please try again.")
            }
            .task { if store.products.isEmpty { await store.load() } }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: "Ferrily Plus").font(.title.weight(.heavy)).foregroundStyle(Palette.ink)
            Text("More from the log you already keep.").font(.headline).foregroundStyle(Palette.muted)
        }
    }

    private func row(_ feature: Plus.Feature) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: feature.symbol)
                .font(.title3).foregroundStyle(Palette.accent)
                .frame(width: 40, height: 40)
                .background(Palette.accentSoft, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: feature.title).font(.headline).foregroundStyle(Palette.ink)
                Text(verbatim: feature.summary).font(.footnote).foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var plans: some View {
        if store.products.isEmpty {
            Card {
                if store.loadFailed {
                    Text("The App Store can't be reached right now.").foregroundStyle(Palette.ink)
                    Button("Try again") { Task { await store.load() } }.buttonStyle(QuietButton())
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
        } else {
            VStack(spacing: 8) {
                // Both subscriptions first: they are what the terms under the button talk about.
                ForEach([Plus.Plan.yearly, .monthly, .lifetime], id: \.self) { plan in
                    if let product = store.product(for: plan) { option(plan, product) }
                }
            }
        }
    }

    private func option(_ plan: Plus.Plan, _ product: Product) -> some View {
        let selected = choice == plan
        return Button { choice = plan } label: {
            HStack(spacing: 12) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.title3).foregroundStyle(selected ? Palette.accent : Palette.idle)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(verbatim: title(plan)).font(.headline).foregroundStyle(Palette.ink)
                        if let badge = badge(plan) {
                            Text(verbatim: badge).font(.caption.weight(.bold)).foregroundStyle(Palette.accent)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Palette.accentSoft, in: Capsule())
                        }
                    }
                    Text(verbatim: detail(plan, product)).font(.subheadline).foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(selected ? Palette.accent : Palette.line, lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func title(_ plan: Plus.Plan) -> String {
        switch plan {
        case .yearly: return String(localized: "Yearly")
        case .monthly: return String(localized: "Monthly")
        case .lifetime: return String(localized: "Once, for good")
        }
    }

    private func badge(_ plan: Plus.Plan) -> String? {
        guard plan == .yearly, let monthly = store.product(for: .monthly), let yearly = store.product(for: .yearly) else { return nil }
        let saving = Plus.yearlySaving(monthly: monthly.price, yearly: yearly.price)
        return saving >= 5 ? String(localized: "Save \(saving)%") : nil
    }

    private var trial: Product.SubscriptionOffer? {
        guard store.trialEligible, let offer = store.product(for: .yearly)?.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        return offer
    }

    private func detail(_ plan: Plus.Plan, _ product: Product) -> String {
        switch plan {
        case .yearly:
            if let trial {
                let length = trial.period.formatted(product.subscriptionPeriodFormatStyle)
                return String(localized: "\(length) free, then \(product.displayPrice) a year")
            }
            return String(localized: "\(product.displayPrice) a year")
        case .monthly:
            return String(localized: "\(product.displayPrice) a month")
        case .lifetime:
            return String(localized: "\(product.displayPrice), one payment, no subscription")
        }
    }

    private var buyBar: some View {
        VStack(spacing: 8) {
            Button {
                Task { await buy() }
            } label: {
                if busy {
                    ProgressView().tint(.white)
                } else if choice == .yearly, trial != nil {
                    Text("Try it free")
                } else {
                    Text("Continue")
                }
            }
            .buttonStyle(FilledButton())
            .disabled(busy || store.product(for: choice) == nil)
            .accessibilityIdentifier("buyPlus")
            Text(verbatim: terms).font(.caption).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            // Always on screen, whatever the scroll position.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { legalButtons }
                // Long languages: one row still, a little smaller, so that the plans keep their room.
                HStack(spacing: 10) { legalButtons }.minimumScaleFactor(0.65)
            }
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .buttonStyle(LinkRow(height: 30))
        }
        .padding(.horizontal, Metrics.edge).padding(.top, 12).padding(.bottom, 0)
        .background(.bar)
    }

    private var terms: String {
        switch choice {
        case .lifetime:
            return String(localized: "One payment. Plus stays yours on this Apple Account.")
        case .yearly where trial != nil:
            return String(localized: "Free trial, then the subscription renews every year until you cancel. Cancel any time in Settings, at least a day before it renews.")
        case .yearly:
            return String(localized: "The subscription renews every year until you cancel. Cancel any time in Settings, at least a day before it renews.")
        case .monthly:
            return String(localized: "The subscription renews every month until you cancel. Cancel any time in Settings, at least a day before it renews.")
        }
    }

    @ViewBuilder
    private var legalButtons: some View {
        Button("Restore purchases") { Task { busy = true; await store.restore(); busy = false } }
        Button("Terms of Use") { openURL(Plus.termsOfUse) }
        Button("Privacy Policy") { openURL(Plus.privacyPolicy) }
    }

    private var legal: some View {
        VStack(alignment: .leading, spacing: 0) { legalButtons }
        .font(.footnote.weight(.semibold))
        .buttonStyle(LinkRow())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func buy() async {
        guard let product = store.product(for: choice) else { return }
        busy = true
        let before = store.isPlus
        let bought = await store.buy(product)
        busy = false
        if bought { dismiss() } else if !before, store.lastPurchaseFailed { failed = true }
    }
}

/// A text link with a full-height touch target.
private struct LinkRow: ButtonStyle {
    var height: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Palette.accent)
            .frame(minHeight: height)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
