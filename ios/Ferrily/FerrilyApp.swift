import SwiftData
import SwiftUI

@main
struct FerrilyApp: App {
    private let container = Result { try Store.container() }

    var body: some Scene {
        WindowGroup {
            switch container {
            case .success(let container):
                RootView().modelContainer(container)
            case .failure:
                // The file stays untouched: an update can still open it.
                ContentUnavailableView("Your data can't be opened", systemImage: "externaldrive.badge.exclamationmark",
                                       description: Text("Nothing was deleted. Restart your iPhone or update Ferrily, then try again."))
            }
        }
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @Query(sort: \Plan.createdAt) private var plans: [Plan]

    var body: some View {
        Group {
            if let plan = plans.first {
                TabView {
                    TodayView(plan: plan).tabItem { Label("Today", systemImage: "circle.dashed") }
                    BloodTestsView().tabItem { Label("Blood tests", systemImage: "chart.xyaxis.line") }
                    ReportView(plan: plan).tabItem { Label("For my doctor", systemImage: "doc.text") }
                    PlanView(plan: plan).tabItem { Label("Plan", systemImage: "slider.horizontal.3") }
                }
            } else {
                OnboardingView()
            }
        }
        .tint(Palette.rustText)
        .onChange(of: phase) { _, phase in
            if phase == .active { Task { await ReminderScheduler.sync(context) } }
        }
    }
}
