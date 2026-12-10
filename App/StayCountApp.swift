import StayCore
import SwiftUI

@main
struct StayCountApp: App {
    @State private var store: TripStore
    @State private var purchases = Purchases()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let store = TripStore()
        _store = State(initialValue: store)
        // Set up before the first frame so background relaunches from location events are handled.
        LocationTracker.shared.onCountry = { [weak store] code, day in
            guard Shared.isPro else { return }
            store?.record(country: code, on: day)
        }
        LocationTracker.shared.resumeIfEnabled()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(purchases)
                .tint(.indigo)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            LocationTracker.shared.resumeIfEnabled()
            Task { await purchases.refresh() }
        }
    }
}
