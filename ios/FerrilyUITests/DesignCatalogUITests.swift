import XCTest

/// A picture of every screen from the demo data, light and dark. Each picture is its own launch.
/// Runs only when DESIGN_DIR is set (the iOS workflow); skipped in every other test run.
final class DesignCatalogUITests: XCTestCase {
    private struct Shot {
        let name: String
        var args: [String] = []
    }

    private static let shots: [Shot] = [
        Shot(name: "01-today"),
        Shot(name: "02-course", args: ["-demoTab", "course"]),
        Shot(name: "03-doctor", args: ["-demoTab", "doctor"]),
        Shot(name: "04-plan", args: ["-demoTab", "plan"]),
        Shot(name: "05-course-plus", args: ["-demoTab", "course", "-demoPlus"]),
        Shot(name: "06-doctor-plus", args: ["-demoTab", "doctor", "-demoPlus"]),
        Shot(name: "07-welcome", args: ["-demoEmpty"]),
        Shot(name: "08-setup-schedule", args: ["-demoEmpty", "-demoStep", "1"]),
        Shot(name: "09-setup-gaps", args: ["-demoEmpty", "-demoStep", "2"]),
        Shot(name: "10-setup-name", args: ["-demoEmpty", "-demoStep", "3"]),
        Shot(name: "11-paywall", args: ["-demoScreen", "paywall"]),
        Shot(name: "12-check-in", args: ["-demoScreen", "checkIn"]),
        Shot(name: "13-side-effect", args: ["-demoScreen", "effect"]),
        Shot(name: "14-widget-help", args: ["-demoScreen", "widgetHelp"]),
        Shot(name: "15-blood-test", args: ["-demoTab", "course", "-demoScreen", "test"]),
        Shot(name: "16-schedule", args: ["-demoTab", "plan", "-demoScreen", "schedule"]),
        Shot(name: "17-gaps", args: ["-demoTab", "plan", "-demoScreen", "gaps"]),
        Shot(name: "18-planner-locked", args: ["-demoTab", "plan", "-demoScreen", "planner"]),
        Shot(name: "19-planner", args: ["-demoTab", "plan", "-demoScreen", "planner", "-demoPlus"]),
        Shot(name: "20-reminders", args: ["-demoTab", "plan", "-demoScreen", "reminders"]),
        Shot(name: "21-tablets", args: ["-demoTab", "plan", "-demoScreen", "tablets"]),
        Shot(name: "22-colors", args: ["-demoTab", "plan", "-demoScreen", "colors", "-demoPlus"]),
        Shot(name: "23-data", args: ["-demoTab", "plan", "-demoScreen", "data"]),
        Shot(name: "24-sources", args: ["-demoTab", "plan", "-demoScreen", "sources"]),
    ]

    private static var outputDir: URL? {
        guard let path = ProcessInfo.processInfo.environment["DESIGN_DIR"], !path.isEmpty else { return nil }
        let url = URL(fileURLWithPath: path)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func testLight() throws { try run(dark: false) }

    /// The Lock Screen with the countdown, for the App Store set. Only when DESIGN_LOCK is 1.
    func testLockScreen() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = Self.outputDir, env["DESIGN_LOCK"] == "1" else {
            throw XCTSkip("DESIGN_LOCK is not set")
        }
        let language = env["DESIGN_LANG"].flatMap { $0.isEmpty ? nil : $0 } ?? "en"
        let locale = env["DESIGN_LOCALE"].flatMap { $0.isEmpty ? nil : $0 } ?? "en_US"
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoLive", "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 20)
        sleep(5)
        let lock = NSSelectorFromString("pressLockButton")
        guard XCUIDevice.shared.responds(to: lock) else { throw XCTSkip("This Xcode cannot press the lock button") }
        XCUIDevice.shared.perform(lock)
        sleep(3)
        XCUIDevice.shared.perform(lock)
        sleep(4)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent("00-lock-light.png"))
        XCUIDevice.shared.press(.home)
    }
    func testDark() throws { try run(dark: true) }

    private func run(dark: Bool) throws {
        guard let dir = Self.outputDir else {
            throw XCTSkip("DESIGN_DIR is not set: design screenshots are taken only by the iOS workflow")
        }
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        let language = env["DESIGN_LANG"].flatMap { $0.isEmpty ? nil : $0 } ?? "en"
        let locale = env["DESIGN_LOCALE"].flatMap { $0.isEmpty ? nil : $0 } ?? "en_US"
        let theme = dark ? "dark" : "light"
        // DESIGN_ONLY: a comma list of shot names, for the App Store set in every language.
        let only = env["DESIGN_ONLY"].map { Set($0.split(separator: ",").map(String.init)) } ?? []
        for shot in Self.shots where only.isEmpty || only.contains(shot.name) {
            let app = XCUIApplication()
            app.launchArguments = ["-demo", "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
                + (dark ? ["-demoDark"] : []) + shot.args
            app.launch()
            _ = app.wait(for: .runningForeground, timeout: 20)
            sleep(3)
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent("\(shot.name)-\(theme).png"))
            if shot.name == "01-today" || shot.name == "02-course" {
                // The lower half of the two long screens.
                app.swipeUp()
                sleep(1)
                try? XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent("\(shot.name)-b-\(theme).png"))
            }
            app.terminate()
        }
    }
}
