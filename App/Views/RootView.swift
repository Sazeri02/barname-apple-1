import SwiftUI

struct RootView: View {
    @Environment(Purchases.self) private var purchases
    @AppStorage("onboarded") private var onboarded = false

    var body: some View {
        @Bindable var purchases = purchases
        TabView {
            StatusView()
                .tabItem { Label("Status", systemImage: "gauge.with.needle") }
            TripsView()
                .tabItem { Label("Trips", systemImage: "airplane") }
            PlannerView()
                .tabItem { Label("Planner", systemImage: "calendar.badge.clock") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) {
            OnboardingView()
        }
        .sheet(isPresented: $purchases.showPaywall) {
            PaywallView()
        }
    }
}
