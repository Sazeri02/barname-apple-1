import Foundation
import Observation
import StayCore
import WidgetKit

@MainActor @Observable
final class TripStore {
    var trips: [Trip] { didSet { persist() } }
    var rules: [StayRule] { didSet { persist() } }

    init() {
        let data = AppData.load()
        trips = data.trips
        rules = data.rules
    }

    var engine: StayEngine { StayEngine(trips: trips) }

    var sortedTrips: [Trip] { trips.sorted { $0.entry > $1.entry } }

    var currentTrip: Trip? { trips.filter { $0.isOngoing && $0.entry <= .today() }.max { $0.entry < $1.entry } }

    func upsert(_ trip: Trip) {
        if let i = trips.firstIndex(where: { $0.id == trip.id }) { trips[i] = trip } else { trips.append(trip) }
    }

    func delete(_ trip: Trip) { trips.removeAll { $0.id == trip.id } }

    func upsert(_ rule: StayRule) {
        if let i = rules.firstIndex(where: { $0.id == rule.id }) { rules[i] = rule } else { rules.append(rule) }
    }

    func record(country: String, on day: Day) {
        var t = trips
        t.record(country: country, on: day)
        if t != trips { trips = t }
    }

    private func persist() {
        AppData(trips: trips, rules: rules).save()
        WidgetCenter.shared.reloadAllTimelines()
        Alerts.reschedule(engine: engine, rules: rules)
    }
}
