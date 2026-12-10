import Foundation

/// A calendar day with no time or time zone, stored as days since 1970-01-01.
/// Day rules count whole calendar days, so this avoids every DST/time-zone pitfall.
public struct Day: Hashable, Comparable, Codable, Strideable, Sendable {
    public let index: Int

    public init(_ index: Int) { self.index = index }

    /// Proleptic Gregorian (Howard Hinnant's days_from_civil).
    public init(year: Int, month: Int, day: Int) {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        index = era * 146097 + doe - 719468
    }

    /// The local calendar day that `date` falls on.
    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    public static func today(calendar: Calendar = .current) -> Day { Day(Date(), calendar: calendar) }

    public var year: Int { civil.year }
    public var month: Int { civil.month }
    public var day: Int { civil.day }

    public var civil: (year: Int, month: Int, day: Int) {
        let z = index + 719468
        let era = (z >= 0 ? z : z - 146096) / 146097
        let doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
    }

    /// Midnight of this day in `calendar`'s time zone.
    public func date(calendar: Calendar = .current) -> Date {
        let c = civil
        return calendar.date(from: DateComponents(year: c.year, month: c.month, day: c.day))!
    }

    public static func < (a: Day, b: Day) -> Bool { a.index < b.index }
    public func advanced(by n: Int) -> Day { Day(index + n) }
    public func distance(to other: Day) -> Int { other.index - index }

    public init(from decoder: Decoder) throws { index = try decoder.singleValueContainer().decode(Int.self) }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(index)
    }

    /// ISO 8601 "yyyy-MM-dd".
    public var iso: String {
        let c = civil
        return String(format: "%04d-%02d-%02d", c.year, c.month, c.day)
    }
}
