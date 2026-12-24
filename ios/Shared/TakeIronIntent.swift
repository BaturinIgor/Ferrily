import AppIntents
import Foundation

/// "I took it" from a widget or the Control Center. A `LiveActivityIntent` runs in the app's process,
/// so the app logs the dose in its own store. In the widget extension `handler` stays nil.
struct TakeIronIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "I took my iron"
    static let description = IntentDescription("Logs the iron that is due today.")
    static let isDiscoverable = false
    static let openAppWhenRun = false

    /// Set by the app at launch.
    @MainActor static var handler: (() async -> Void)?

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        await Self.handler?()
        return .result()
    }
}
