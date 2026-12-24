import SwiftData
import SwiftUI

@main
struct FerrilyApp: App {
    private let container: Result<ModelContainer, Error>

    init() {
        container = Result {
            let container = try Store.container(inMemory: Demo.isOn)
            if Demo.isOn { Demo.seed(container.mainContext) }
            AppHub.start(container)
            return container
        }
    }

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
    @Environment(\.scenePhase) private var phase
    @Query(sort: \Plan.createdAt) private var plans: [Plan]
    @State private var router = AppRouter.shared
    @State private var store = PlusStore.shared

    var body: some View {
        Group {
            if let plan = plans.first {
                tabs(plan)
            } else {
                OnboardingView()
            }
        }
        .tint(Palette.accent)
        .preferredColorScheme(Demo.isDark ? .dark : nil)
        .task { await store.load() }
        .onOpenURL { router.open($0) }
        .onChange(of: phase) { _, phase in
            if phase == .active {
                AppHub.refreshSoon()
                Task { await store.refresh() }
            }
        }
    }

    private func tabs(_ plan: Plan) -> some View {
        TabView(selection: $router.tab) {
            TodayView(plan: plan)
                .tabItem { Label("Today", systemImage: "circle.dashed") }
                .tag(AppRouter.Tab.today)
            CourseView(plan: plan)
                .tabItem { Label("Course", systemImage: "calendar") }
                .tag(AppRouter.Tab.course)
            DoctorView(plan: plan)
                .tabItem { Label("Doctor", systemImage: "stethoscope") }
                .tag(AppRouter.Tab.doctor)
            PlanView(plan: plan)
                .tabItem { Label("Plan", systemImage: "slider.horizontal.3") }
                .tag(AppRouter.Tab.plan)
        }
        .sheet(isPresented: $router.showsPlus) { PaywallView(source: router.plusSource) }
    }
}
