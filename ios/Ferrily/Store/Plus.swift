import Foundation

/// Ferrily Plus: what is paid. Logging, reminders, the dial, the calendar, blood tests, check-ins, backups and
/// the spreadsheet stay free for good.
enum Plus {
    static let monthlyID = "com.ferrily.app.plus.monthly"
    static let yearlyID = "com.ferrily.app.plus.yearly"
    /// One payment, Plus for good. A non-consumable, so it restores like the subscriptions.
    static let lifetimeID = "com.ferrily.app.plus.lifetime"
    static let productIDs = [monthlyID, yearlyID, lifetimeID]

    enum Plan: CaseIterable {
        case yearly, lifetime, monthly

        var productID: String {
            switch self {
            case .yearly: return Plus.yearlyID
            case .monthly: return Plus.monthlyID
            case .lifetime: return Plus.lifetimeID
            }
        }
    }

    /// Apple's standard licence. Guideline 3.1.2 asks for it and the privacy policy on the paywall.
    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyPolicy = URL(string: "https://baturinigor.github.io/Ferrily/privacy")!
    static let supportEmail = "dawnwell.app+ferrily@gmail.com"

    enum Feature: CaseIterable, Identifiable {
        case planner, report, patterns, themes
        var id: Self { self }

        var symbol: String {
            switch self {
            case .planner: return "clock.badge.checkmark"
            case .report: return "doc.richtext"
            case .patterns: return "chart.dots.scatter"
            case .themes: return "paintpalette"
            }
        }

        var title: String {
            switch self {
            case .planner: return String(localized: "Fit iron into your day")
            case .report: return String(localized: "A report for your doctor")
            case .patterns: return String(localized: "Patterns in your log")
            case .themes: return String(localized: "Your colors")
            }
        }

        var summary: String {
            switch self {
            case .planner: return String(localized: "Enter when you usually have coffee, breakfast or other medicines and see the times that keep every gap you set.")
            case .report: return String(localized: "A PDF with your doses, blood tests, side effects and weekly check-ins, for 90 days or since your last visit.")
            case .patterns: return String(localized: "Your own numbers side by side: side effects on iron days and other days, doses kept apart, weekends, ferritin over time.")
            case .themes: return String(localized: "Three more colors for the dial, in the app and on your widgets.")
            }
        }
    }

    /// Where the paywall was opened from.
    enum Source: String, Identifiable {
        case onboarding, planner, report, patterns, themes, settings, link
        var id: String { rawValue }
    }

    /// How much cheaper a year is than 12 months, in whole percent.
    static func yearlySaving(monthly: Decimal, yearly: Decimal) -> Int {
        let fullYear = monthly * 12
        guard fullYear > 0, yearly < fullYear else { return 0 }
        return Int((NSDecimalNumber(decimal: (fullYear - yearly) / fullYear).doubleValue * 100).rounded(.down))
    }
}
