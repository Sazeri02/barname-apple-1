import Foundation

public struct RuleStatus: Hashable, Sendable {
    public let asOf: Day
    /// Days counted in the period ending today (US SPT: weighted score).
    public let used: Double
    /// The rule's limit (rolling: max allowed days; yearly / SPT: threshold that triggers residency).
    public let limit: Double
    public let periodStart: Day
    /// Whether today counts toward this rule (you're in one of its countries).
    public let isPresent: Bool
    /// Days you can be present starting today without breaking the rule (incl. today).
    /// Capped at `StayEngine.horizon`.
    public let maxStayFromToday: Int
    /// Earliest recorded or planned day that breaks the rule.
    public let firstViolation: Day?

    /// Last allowed day if you are present today and stay continuously.
    public var mustLeaveBy: Day? {
        guard isPresent, maxStayFromToday > 0 else { return nil }
        return asOf.advanced(by: maxStayFromToday - 1)
    }

    public var fraction: Double { limit > 0 ? min(1, used / limit) : 0 }
}

/// Pure, deterministic rule evaluation over a set of trips.
public struct StayEngine: Sendable {
    public static let horizon = 730

    public let trips: [Trip]
    public let today: Day

    public init(trips: [Trip], today: Day = .today()) {
        self.trips = trips
        self.today = today
    }

    // MARK: Presence

    /// Sorted unique day indices on which the user is in any of `countries`.
    struct Presence {
        let days: [Int]

        init(_ days: Set<Int>) { self.days = days.sorted() }

        /// First index with days[i] >= x.
        private func lower(_ x: Int) -> Int {
            var lo = 0, hi = days.count
            while lo < hi {
                let mid = (lo + hi) / 2
                if days[mid] < x { lo = mid + 1 } else { hi = mid }
            }
            return lo
        }

        /// Days present in [a, b].
        func count(_ a: Int, _ b: Int) -> Int { a > b ? 0 : lower(b + 1) - lower(a) }

        /// Days present in [a, b] if every day in `extra` were also a presence day.
        func count(_ a: Int, _ b: Int, extra: ClosedRange<Int>?) -> Int {
            guard let extra else { return count(a, b) }
            let lo = max(a, extra.lowerBound), hi = min(b, extra.upperBound)
            guard lo <= hi else { return count(a, b) }
            return count(a, b) + (hi - lo + 1) - count(lo, hi)
        }

        func contains(_ x: Int) -> Bool { count(x, x) == 1 }
    }

    func presence(_ countries: Set<String>) -> Presence {
        var set = Set<Int>()
        for t in trips where countries.contains(t.country) {
            let r = t.days(today: today)
            for i in r.lowerBound.index...r.upperBound.index { set.insert(i) }
        }
        return Presence(set)
    }

    // MARK: Rule math

    public static func periodStart(_ kind: RuleKind, on d: Day) -> Day {
        switch kind {
        case let .rolling(window, _):
            return d.advanced(by: -(window - 1))
        case let .yearly(_, m, day):
            let start = Day(year: d.year, month: m, day: day)
            return d < start ? Day(year: d.year - 1, month: m, day: day) : start
        case .usSubstantialPresence:
            return Day(year: d.year, month: 1, day: 1)
        }
    }

    static func limit(_ kind: RuleKind) -> Double {
        switch kind {
        case let .rolling(_, l), let .yearly(l, _, _): return Double(l)
        case .usSubstantialPresence: return 183
        }
    }

    static func used(_ kind: RuleKind, on d: Day, _ p: Presence, extra: ClosedRange<Int>? = nil) -> Double {
        let start = periodStart(kind, on: d).index
        let cur = Double(p.count(start, d.index, extra: extra))
        guard case .usSubstantialPresence = kind else { return cur }
        func year(_ y: Int) -> Double {
            Double(p.count(Day(year: y, month: 1, day: 1).index, Day(year: y, month: 12, day: 31).index, extra: extra))
        }
        return cur + year(d.year - 1) / 3 + year(d.year - 2) / 6
    }

    static func violates(_ kind: RuleKind, on d: Day, _ p: Presence, extra: ClosedRange<Int>? = nil) -> Bool {
        let u = used(kind, on: d, p, extra: extra)
        switch kind {
        case let .rolling(_, l): return u > Double(l)
        case let .yearly(l, _, _): return u >= Double(l)
        case .usSubstantialPresence:
            let cur = p.count(Day(year: d.year, month: 1, day: 1).index, d.index, extra: extra)
            return cur >= 31 && u >= 183
        }
    }

    // MARK: Public API

    /// How many consecutive days you could be present starting on `entering` (incl. that day)
    /// without breaking `rule`, given all recorded and planned trips. 0 = you can't enter that day.
    public func maxStay(_ rule: StayRule, entering: Day) -> Int {
        let p = presence(rule.countries)
        var n = 0
        while n < Self.horizon {
            let d = entering.advanced(by: n)
            if Self.violates(rule.kind, on: d, p, extra: entering.index...d.index) { break }
            n += 1
        }
        return n
    }

    /// Earliest recorded/planned day that breaks the rule, if any.
    public func firstViolation(_ rule: StayRule) -> Day? {
        let p = presence(rule.countries)
        return p.days.lazy.map(Day.init).first { Self.violates(rule.kind, on: $0, p) }
    }

    public func status(_ rule: StayRule) -> RuleStatus {
        let p = presence(rule.countries)
        return RuleStatus(
            asOf: today,
            used: Self.used(rule.kind, on: today, p),
            limit: Self.limit(rule.kind),
            periodStart: Self.periodStart(rule.kind, on: today),
            isPresent: p.contains(today.index),
            maxStayFromToday: maxStay(rule, entering: today),
            firstViolation: firstViolation(rule)
        )
    }

    /// Days spent in each country within [from, to], most first.
    public func daysPerCountry(from: Day, to: Day) -> [(country: String, days: Int)] {
        var map: [String: Set<Int>] = [:]
        for t in trips {
            let r = t.days(today: today)
            let lo = max(r.lowerBound, from), hi = min(r.upperBound, to)
            guard lo <= hi else { continue }
            for i in lo.index...hi.index { map[t.country, default: []].insert(i) }
        }
        return map.map { ($0.key, $0.value.count) }.sorted { $0.days != $1.days ? $0.days > $1.days : $0.country < $1.country }
    }
}

// MARK: - Recording presence (automatic tracking)

public extension Array where Element == Trip {
    /// Records that the user was in `country` on `day`, merging into the trip timeline:
    /// extends a trip in the same country, or closes the open trip and opens a new one.
    mutating func record(country: String, on day: Day) {
        let country = country.uppercased()
        // Already covered by a trip in this country?
        if contains(where: { $0.country == country && $0.entry <= day && $0.lastDay(today: day) >= day }) { return }

        // Close any ongoing trip elsewhere on this day (exit day counts in both countries).
        for i in indices where self[i].isOngoing && self[i].country != country && self[i].entry <= day {
            self[i].exit = day
        }
        // Extend a trip in the same country that ended within the last day.
        if let i = lastIndex(where: { $0.country == country && $0.exit != nil && $0.exit! >= day.advanced(by: -1) && $0.exit! < day }) {
            self[i].exit = nil
            return
        }
        append(Trip(country: country, entry: day))
    }
}
