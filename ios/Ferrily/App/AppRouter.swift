import Foundation
import Observation

/// Which tab is showing. Notifications and links set it; the tab bar follows.
@MainActor
@Observable
final class AppRouter {
    enum Tab: String, Hashable { case today, course, doctor, plan }

    static let shared = AppRouter()

    var tab: Tab = Demo.tab ?? .today
    /// Set by `ferrily://plus` to open the paywall.
    var showsPlus = Demo.screen == "paywall"
    var plusSource: Plus.Source = .link

    func showPlus(_ source: Plus.Source) {
        plusSource = source
        showsPlus = true
    }

    func open(_ url: URL) {
        guard url.scheme == "ferrily" else { return }
        if url.host == "plus" { showsPlus = true }
        if let host = url.host, let tab = Tab(rawValue: host) { self.tab = tab }
    }
}
