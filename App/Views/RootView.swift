import SwiftUI

struct RootView: View {
    @Environment(Purchases.self) private var purchases
    @AppStorage("onboarded") private var onboarded = false
    @AppStorage("tab") private var tab = 0

    var body: some View {
        @Bindable var purchases = purchases
        TabView(selection: $tab) {
            StatusView()
                .tabItem { Label("Status", systemImage: "gauge.with.needle") }.tag(0)
            TripsView()
                .tabItem { Label("Trips", systemImage: "airplane") }.tag(1)
            PlannerView()
                .tabItem { Label("Planner", systemImage: "calendar.badge.clock") }.tag(2)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }.tag(3)
        }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) {
            OnboardingView()
        }
        .sheet(isPresented: $purchases.showPaywall) {
            PaywallView()
        }
        #if DEBUG
        .onAppear { if UserDefaults.standard.bool(forKey: "paywall") { purchases.showPaywall = true } }
        #endif
    }
}
