import XCTest
@testable import StayCore

final class DayTests: XCTestCase {
    func testEpochAndRoundTrip() {
        XCTAssertEqual(Day(year: 1970, month: 1, day: 1).index, 0)
        for (y, m, d) in [(2024, 2, 29), (2000, 3, 1), (1999, 12, 31), (2026, 12, 10)] {
            let c = Day(year: y, month: m, day: d).civil
            XCTAssertEqual([c.year, c.month, c.day], [y, m, d])
        }
        XCTAssertEqual(Day(year: 2025, month: 3, day: 1).index - Day(year: 2025, month: 2, day: 28).index, 1)
        XCTAssertEqual(Day(year: 2024, month: 3, day: 1).index - Day(year: 2024, month: 2, day: 28).index, 2)
    }

    func testDateConversionAcrossTimeZones() {
        for tz in ["Pacific/Kiritimati", "America/Los_Angeles", "Europe/Berlin"] {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(identifier: tz)!
            let d = Day(year: 2026, month: 3, day: 29)
            XCTAssertEqual(Day(d.date(calendar: cal), calendar: cal), d)
        }
    }

    func testISO() { XCTAssertEqual(Day(year: 2026, month: 1, day: 5).iso, "2026-01-05") }
}

final class SchengenTests: XCTestCase {
    let schengen = StayRule.schengen()
    let jan1 = Day(year: 2025, month: 1, day: 1)
    let mar31 = Day(year: 2025, month: 3, day: 31)

    func testFull90DaysIsLegal() {
        let e = StayEngine(trips: [Trip(country: "FR", entry: jan1, exit: mar31)], today: mar31)
        let s = e.status(schengen)
        XCTAssertEqual(s.used, 90)
        XCTAssertNil(s.firstViolation)
        XCTAssertEqual(s.maxStayFromToday, 1, "today is the 90th and last allowed day")
        XCTAssertEqual(s.mustLeaveBy, mar31)
    }

    func testDay91IsViolation() {
        let e = StayEngine(trips: [Trip(country: "DE", entry: jan1, exit: mar31.advanced(by: 1))], today: jan1)
        XCTAssertEqual(e.firstViolation(schengen), mar31.advanced(by: 1))
    }

    func testFreshEntryGives90() {
        let e = StayEngine(trips: [], today: jan1)
        XCTAssertEqual(e.maxStay(schengen, entering: jan1), 90)
    }

    func testReentryAfter180Days() {
        let e = StayEngine(trips: [Trip(country: "IT", entry: jan1, exit: mar31)], today: mar31)
        let jun30 = jan1.advanced(by: 180)
        XCTAssertEqual(jun30, Day(year: 2025, month: 6, day: 30))
        XCTAssertEqual(e.maxStay(schengen, entering: jun30.advanced(by: -1)), 0)
        XCTAssertEqual(e.maxStay(schengen, entering: jun30), 90)
    }

    func testCountsAcrossMemberStatesAndIgnoresOthers() {
        let trips = [
            Trip(country: "ES", entry: jan1, exit: jan1.advanced(by: 9)),     // 10 days
            Trip(country: "GB", entry: jan1.advanced(by: 9), exit: jan1.advanced(by: 19)), // not Schengen
            Trip(country: "PT", entry: jan1.advanced(by: 19), exit: jan1.advanced(by: 23)), // 5 days
        ]
        let e = StayEngine(trips: trips, today: jan1.advanced(by: 30))
        XCTAssertEqual(e.status(schengen).used, 15)
        XCTAssertEqual(e.status(schengen).maxStayFromToday, 75)
    }

    func testOverlappingTravelDayCountsOnce() {
        let trips = [
            Trip(country: "FR", entry: jan1, exit: jan1.advanced(by: 4)),
            Trip(country: "DE", entry: jan1.advanced(by: 4), exit: jan1.advanced(by: 9)),
        ]
        XCTAssertEqual(StayEngine(trips: trips, today: jan1.advanced(by: 9)).status(schengen).used, 10)
    }

    func testOngoingTripCountsThroughToday() {
        let today = jan1.advanced(by: 29)
        let s = StayEngine(trips: [Trip(country: "NL", entry: jan1)], today: today).status(schengen)
        XCTAssertEqual(s.used, 30)
        XCTAssertTrue(s.isPresent)
        XCTAssertEqual(s.mustLeaveBy, jan1.advanced(by: 89))
    }

    func testPlannedFutureTripViolation() {
        let trips = [
            Trip(country: "FR", entry: jan1, exit: jan1.advanced(by: 59)),                         // 60 days
            Trip(country: "GR", entry: jan1.advanced(by: 100), exit: jan1.advanced(by: 140)),      // 41 planned
        ]
        let e = StayEngine(trips: trips, today: jan1.advanced(by: 70))
        XCTAssertEqual(e.firstViolation(schengen), jan1.advanced(by: 130))
    }
}

final class YearlyAndUSTests: XCTestCase {
    func testTax183Threshold() {
        let rule = StayRule.taxResidency(country: "PT")
        let jan1 = Day(year: 2025, month: 1, day: 1)
        let jul2 = Day(year: 2025, month: 7, day: 2)
        XCTAssertEqual(jan1.distance(to: jul2) + 1, 183)
        let e = StayEngine(trips: [Trip(country: "PT", entry: jan1, exit: jul2)], today: jul2)
        XCTAssertEqual(e.firstViolation(rule), jul2)
        XCTAssertEqual(StayEngine(trips: [Trip(country: "PT", entry: jan1, exit: jul2.advanced(by: -1))], today: jul2)
            .firstViolation(rule), nil)
    }

    func testYearResetsOnStartDate() {
        let uk = StayRule(name: "UK tax", countries: ["GB"], kind: .yearly(limit: 183, startMonth: 4, startDay: 6))
        XCTAssertEqual(StayEngine.periodStart(uk.kind, on: Day(year: 2026, month: 4, day: 5)), Day(year: 2025, month: 4, day: 6))
        XCTAssertEqual(StayEngine.periodStart(uk.kind, on: Day(year: 2026, month: 4, day: 6)), Day(year: 2026, month: 4, day: 6))
        // Present since Jan 1, 2026: on Apr 6 the count restarts.
        let e = StayEngine(trips: [Trip(country: "GB", entry: Day(year: 2026, month: 1, day: 1))], today: Day(year: 2026, month: 4, day: 10))
        XCTAssertEqual(e.status(uk).used, 5)
    }

    func testUSSubstantialPresence() {
        let rule = StayRule.usSubstantialPresence()
        func trips(_ cur: Int) -> [Trip] {
            [
                Trip(country: "US", entry: Day(year: 2023, month: 1, day: 1), exit: Day(year: 2023, month: 1, day: 1).advanced(by: 119)),
                Trip(country: "US", entry: Day(year: 2024, month: 1, day: 1), exit: Day(year: 2024, month: 1, day: 1).advanced(by: 119)),
                Trip(country: "US", entry: Day(year: 2025, month: 1, day: 1), exit: Day(year: 2025, month: 1, day: 1).advanced(by: cur - 1)),
            ]
        }
        let end = Day(year: 2025, month: 12, day: 31)
        // 120 + 40 + 20 = 180 → not met
        XCTAssertNil(StayEngine(trips: trips(120), today: end).firstViolation(rule))
        XCTAssertEqual(StayEngine(trips: trips(120), today: end).status(rule).used, 180, accuracy: 0.001)
        // 123 + 40 + 20 = 183 → met on the 123rd day
        XCTAssertEqual(StayEngine(trips: trips(123), today: end).firstViolation(rule), Day(year: 2025, month: 1, day: 1).advanced(by: 122))
    }

    func testSPTNeeds31CurrentYearDays() {
        let rule = StayRule.usSubstantialPresence()
        // 365 in 2024 → 121.67, 365 in 2023 → 60.83 → 182.5 + 1 day in 2025 → would exceed 183 but < 31 days.
        let trips = [Trip(country: "US", entry: Day(year: 2023, month: 1, day: 1), exit: Day(year: 2024, month: 12, day: 31)),
                     Trip(country: "US", entry: Day(year: 2025, month: 1, day: 1), exit: Day(year: 2025, month: 1, day: 30))]
        let e = StayEngine(trips: trips, today: Day(year: 2025, month: 2, day: 1))
        let p = e.presence(rule.countries)
        XCTAssertGreaterThan(StayEngine.used(rule.kind, on: Day(year: 2025, month: 1, day: 30), p), 183)
        XCTAssertFalse(StayEngine.violates(rule.kind, on: Day(year: 2025, month: 1, day: 30), p))
        XCTAssertTrue(StayEngine.violates(rule.kind, on: Day(year: 2025, month: 1, day: 31), p, extra: Day(year: 2025, month: 1, day: 31).index...Day(year: 2025, month: 1, day: 31).index))
    }
}

final class RecordTests: XCTestCase {
    let d = Day(year: 2026, month: 5, day: 1)

    func testOpensTripThenSwitchesCountry() {
        var trips: [Trip] = []
        trips.record(country: "fr", on: d)
        XCTAssertEqual(trips.count, 1)
        XCTAssertTrue(trips[0].isOngoing)
        trips.record(country: "FR", on: d.advanced(by: 3))
        XCTAssertEqual(trips.count, 1)
        trips.record(country: "DE", on: d.advanced(by: 5))
        XCTAssertEqual(trips.count, 2)
        XCTAssertEqual(trips[0].exit, d.advanced(by: 5))
        XCTAssertEqual(trips[1].country, "DE")
        XCTAssertTrue(trips[1].isOngoing)
    }

    func testExtendsTripEndedYesterday() {
        var trips = [Trip(country: "ES", entry: d, exit: d.advanced(by: 2))]
        trips.record(country: "ES", on: d.advanced(by: 3))
        XCTAssertEqual(trips.count, 1)
        XCTAssertTrue(trips[0].isOngoing)
    }

    func testDaysPerCountry() {
        let trips = [Trip(country: "ES", entry: d, exit: d.advanced(by: 9)), Trip(country: "FR", entry: d.advanced(by: 9), exit: d.advanced(by: 11))]
        let r = StayEngine(trips: trips, today: d.advanced(by: 20)).daysPerCountry(from: d, to: d.advanced(by: 30))
        XCTAssertEqual(r.map(\.country), ["ES", "FR"])
        XCTAssertEqual(r.map(\.days), [10, 3])
    }
}
