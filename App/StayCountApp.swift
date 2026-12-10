import StayCore
import SwiftUI

@main
struct StayCountApp: App {
    @State private var store: TripStore
    @State private var purchases = Purchases()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let store = TripStore()
        #if DEBUG
        if CommandLine.arguments.contains("-demo") { DemoData.load(into: store) }
        #endif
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

#if DEBUG
/// Sample data for simulator screenshots: launch with `-demo -onboarded YES -tab N`.
enum DemoData {
    static var isActive: Bool { CommandLine.arguments.contains("-demo") }

    @MainActor static func load(into store: TripStore) {
        let t = Day.today()
        store.rules = [.schengen(), .taxResidency(country: "PT"), .usSubstantialPresence()]
        store.trips = [
            Trip(country: "US", entry: Day(year: t.year - 1, month: 3, day: 2), exit: Day(year: t.year - 1, month: 5, day: 20), note: "Conference + family"),
            Trip(country: "PT", entry: t.advanced(by: -170), exit: t.advanced(by: -150), note: "Lisbon apartment"),
            Trip(country: "ES", entry: t.advanced(by: -150), exit: t.advanced(by: -140)),
            Trip(country: "GB", entry: t.advanced(by: -140), exit: t.advanced(by: -34), note: "Reset in London"),
            Trip(country: "FR", entry: t.advanced(by: -34), note: "Paris"),
            Trip(country: "GR", entry: t.advanced(by: 40), exit: t.advanced(by: 54), note: "Planned"),
        ]
        Shared.isPro = true
    }
}
#endif
