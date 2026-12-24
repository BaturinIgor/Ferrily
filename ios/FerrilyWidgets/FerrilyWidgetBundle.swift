import AppIntents
import SwiftUI
import WidgetKit

@main
struct FerrilyWidgetBundle: WidgetBundle {
    var body: some Widget {
        GapWidget()
        GapLiveActivity()
        if #available(iOS 18.0, *) { TakeIronControl() }
    }
}

/// "I took my iron" in the Control Center, on the Lock Screen or on the Action button.
@available(iOS 18.0, *)
struct TakeIronControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.ferrily.app.take") {
            ControlWidgetButton(action: TakeIronIntent()) {
                Label("I took my iron", systemImage: "checkmark.circle.fill")
            }
        }
        .displayName("I took my iron")
        .description("Logs the iron that is due today.")
    }
}
