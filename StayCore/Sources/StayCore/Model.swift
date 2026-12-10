import Foundation

/// A stay in one country. Entry and exit days both count as days present
/// (the Schengen Borders Code rule, also the common tax convention).
public struct Trip: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    /// ISO 3166-1 alpha-2, upper case.
    public var country: String
    public var entry: Day
    /// nil = still there (counts through today).
    public var exit: Day?
    public var note: String

    public init(id: UUID = UUID(), country: String, entry: Day, exit: Day? = nil, note: String = "") {
        self.id = id
        self.country = country.uppercased()
        self.entry = entry
        self.exit = exit
        self.note = note
    }

    public var isOngoing: Bool { exit == nil }

    /// Last day counted. Ongoing trips run through `today`.
    public func lastDay(today: Day) -> Day { exit ?? max(entry, today) }

    public func days(today: Day) -> ClosedRange<Day> { entry...lastDay(today: today) }

    public func length(today: Day) -> Int { entry.distance(to: lastDay(today: today)) + 1 }
}

public enum RuleKind: Codable, Hashable, Sendable {
    /// At most `limit` days in any `window`-day rolling period ending on a given day (Schengen: 90 in 180).
    case rolling(window: Int, limit: Int)
    /// At most `limit` days in a year that starts on `startMonth`/`startDay` (183-day tax tests; UK tax year = 4/6).
    case yearly(limit: Int, startMonth: Int, startDay: Int)
    /// US IRS Substantial Presence Test.
    case usSubstantialPresence
}

public struct StayRule: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var countries: Set<String>
    public var kind: RuleKind

    public init(id: UUID = UUID(), name: String, countries: Set<String>, kind: RuleKind) {
        self.id = id
        self.name = name
        self.countries = Set(countries.map { $0.uppercased() })
        self.kind = kind
    }

    public var isPremium: Bool { !(kind == .rolling(window: 180, limit: 90) && countries == Countries.schengen) }

    public static func schengen() -> StayRule {
        StayRule(name: "Schengen 90/180", countries: Countries.schengen, kind: .rolling(window: 180, limit: 90))
    }

    public static func taxResidency(country: String) -> StayRule {
        StayRule(name: "\(Countries.name(country)) 183-day", countries: [country], kind: .yearly(limit: 183, startMonth: 1, startDay: 1))
    }

    public static func usSubstantialPresence() -> StayRule {
        StayRule(name: "US Substantial Presence", countries: ["US"], kind: .usSubstantialPresence)
    }
}

public enum Countries {
    /// Schengen members (29 incl. Bulgaria & Romania since 2025) plus the microstates with open
    /// borders into the area (Monaco, San Marino, Vatican City), which border guards count the same way.
    public static let schengen: Set<String> = [
        "AT", "BE", "BG", "HR", "CZ", "DK", "EE", "FI", "FR", "DE", "GR", "HU", "IS", "IT", "LV",
        "LI", "LT", "LU", "MT", "NL", "NO", "PL", "PT", "RO", "SK", "SI", "ES", "SE", "CH",
        "MC", "SM", "VA",
    ]

    public static func name(_ code: String, locale: Locale = .current) -> String {
        locale.localizedString(forRegionCode: code) ?? code
    }

    public static func flag(_ code: String) -> String {
        code.uppercased().unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value) }.map(String.init).joined()
    }

    /// All ISO alpha-2 country codes, sorted by localized name.
    public static func all(locale: Locale = .current) -> [String] {
        Locale.Region.isoRegions
            .map(\.identifier)
            .filter { $0.count == 2 && $0.allSatisfy(\.isLetter) }
            .sorted { name($0, locale: locale) < name($1, locale: locale) }
    }
}
