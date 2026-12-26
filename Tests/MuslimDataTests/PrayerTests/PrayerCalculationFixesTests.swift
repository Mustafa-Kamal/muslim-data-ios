//
//  PrayerCalculationFixesTests.swift
//  MuslimDataTests
//
//  Regression tests for minute offsets, daylight saving and high-latitude calculation.
//

@testable import MuslimData
import XCTest

final class PrayerCalculationFixesTests: XCTestCase {
    // MARK: - Helpers

    private func calendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, minute: Int = 0,
                      in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func location(_ name: String, _ latitude: Double, _ longitude: Double, _ countryCode: String) -> Location {
        Location(id: 0, name: name, latitude: latitude, longitude: longitude, countryCode: countryCode,
                 countryName: name, hasFixedPrayerTime: false, prayerDependentId: nil)
    }

    private func hourAndMinute(_ date: Date, in calendar: Calendar) -> String {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", components.hour!, components.minute!)
    }

    private let stockholm = (latitude: 59.3293, longitude: 18.0686)

    // MARK: - Offsets

    func testSevenOffsetsSkipSunsetSlot() {
        var prayer = TestUtils.getPrayers()
        // Fajr, Sunrise, Dhuhr, Asr, Sunset, Maghrib, Isha (the layout Prayer calculates in).
        prayer.applyOffsets([1, 2, 3, 4, 99, 5, 6])

        XCTAssertEqual(prayer.fajr, TestUtils.getDate(hour: 5, minute: 1, second: 0))
        XCTAssertEqual(prayer.sunrise, TestUtils.getDate(hour: 7, minute: 2, second: 0))
        XCTAssertEqual(prayer.dhuhr, TestUtils.getDate(hour: 12, minute: 3, second: 0))
        XCTAssertEqual(prayer.asr, TestUtils.getDate(hour: 15, minute: 4, second: 0))
        XCTAssertEqual(prayer.maghrib, TestUtils.getDate(hour: 18, minute: 5, second: 0))
        XCTAssertEqual(prayer.isha, TestUtils.getDate(hour: 19, minute: 6, second: 0))
    }

    func testMaghribOffsetDoesNotMoveIshaWithSevenOffsets() {
        var prayer = TestUtils.getPrayers()
        prayer.applyOffsets([0, 0, 0, 0, 0, 10, 0])

        XCTAssertEqual(prayer.maghrib, TestUtils.getDate(hour: 18, minute: 10, second: 0))
        XCTAssertEqual(prayer.isha, TestUtils.getDate(hour: 19, minute: 0, second: 0))
    }

    func testShortOffsetArrayDoesNotCrash() {
        var prayer = TestUtils.getPrayers()
        prayer.applyOffsets([2])
        XCTAssertEqual(prayer.fajr, TestUtils.getDate(hour: 5, minute: 2, second: 0))
        XCTAssertEqual(prayer.isha, TestUtils.getDate(hour: 19, minute: 0, second: 0))

        prayer.applyOffsets([])
        XCTAssertEqual(prayer.fajr, TestUtils.getDate(hour: 5, minute: 2, second: 0))
    }

    // MARK: - Daylight saving

    func testTimeZoneOffsetComesFromRequestedDate() {
        let sweden = calendar("Europe/Stockholm")
        XCTAssertEqual(Prayer.timeZoneOffsetHours(for: date(2025, 1, 15, in: sweden), calendar: sweden), 1)
        XCTAssertEqual(Prayer.timeZoneOffsetHours(for: date(2025, 7, 15, in: sweden), calendar: sweden), 2)
        // Days of the spring and autumn changes use the offset in force at noon.
        XCTAssertEqual(Prayer.timeZoneOffsetHours(for: date(2025, 3, 30, in: sweden), calendar: sweden), 2)
        XCTAssertEqual(Prayer.timeZoneOffsetHours(for: date(2025, 10, 26, in: sweden), calendar: sweden), 1)
    }

    func testCalculatedTimesUseTheRequestedDaysOffset() {
        let sweden = calendar("Europe/Stockholm")
        let utc = calendar("UTC")
        let attributes = PrayerAttribute(method: .mwl, asrMethod: .shafii, adjustAngle: .angleBased,
                                         offsets: [0, 0, 0, 0, 0, 0, 0])
        let city = location("Stockholm", stockholm.latitude, stockholm.longitude, "SE")

        // Solar noon in Stockholm is about 10:52 UTC in July and 10:51 UTC in January, whatever
        // the offset is on the day the calculation runs.
        let summer = Prayer.getPrayerTimes(location: city, date: date(2025, 7, 1, hour: 9, in: sweden),
                                           attributes: attributes, calendar: sweden)
        let winter = Prayer.getPrayerTimes(location: city, date: date(2025, 1, 1, hour: 9, in: sweden),
                                           attributes: attributes, calendar: sweden)
        XCTAssertEqual(hourAndMinute(summer!.dhuhr, in: utc), "10:52")
        XCTAssertEqual(hourAndMinute(summer!.dhuhr, in: sweden), "12:52")
        XCTAssertEqual(hourAndMinute(winter!.dhuhr, in: utc), "10:51")
        XCTAssertEqual(hourAndMinute(winter!.dhuhr, in: sweden), "11:51")
    }

    func testFixedTimesDaylightSavingUsesRequestedDate() {
        let sweden = TimeZone(identifier: "Europe/Stockholm")!
        let swedenCalendar = calendar("Europe/Stockholm")
        let base = TestUtils.getPrayers()

        var winter = base
        winter.applyDST(for: date(2025, 1, 15, in: swedenCalendar), timeZone: sweden)
        XCTAssertEqual(winter.fajr, base.fajr)

        var summer = base
        summer.applyDST(for: date(2025, 7, 15, in: swedenCalendar), timeZone: sweden)
        XCTAssertEqual(summer.fajr, base.fajr.addHours(1))
        XCTAssertEqual(summer.isha, base.isha.addHours(1))
    }

    // MARK: - High latitudes

    func testNoHighLatitudeRuleInSummerGivesTimesInsteadOfCrashing() {
        let sweden = calendar("Europe/Stockholm")
        let attributes = PrayerAttribute(method: .mwl, asrMethod: .shafii, adjustAngle: .none,
                                         offsets: [0, 0, 0, 0, 0, 0, 0])
        let city = location("Stockholm", stockholm.latitude, stockholm.longitude, "SE")

        let prayer = Prayer.getPrayerTimes(location: city, date: date(2025, 6, 21, hour: 9, in: sweden),
                                           attributes: attributes, calendar: sweden)

        XCTAssertNotNil(prayer)
        XCTAssertLessThan(prayer!.fajr, prayer!.sunrise)
        XCTAssertLessThan(prayer!.sunrise, prayer!.dhuhr)
        XCTAssertLessThan(prayer!.maghrib, prayer!.isha)
    }

    func testNoHighLatitudeRuleKeepsTimesThatCanBeComputed() {
        let sweden = calendar("Europe/Stockholm")
        let city = location("Stockholm", stockholm.latitude, stockholm.longitude, "SE")
        let day = date(2025, 1, 15, hour: 9, in: sweden)
        let none = Prayer.getPrayerTimes(location: city, date: day,
                                         attributes: PrayerAttribute(method: .mwl, asrMethod: .shafii,
                                                                     adjustAngle: .none, offsets: []),
                                         calendar: sweden)
        let angle = Prayer.getPrayerTimes(location: city, date: day,
                                          attributes: PrayerAttribute(method: .mwl, asrMethod: .shafii,
                                                                      adjustAngle: .angleBased, offsets: []),
                                          calendar: sweden)
        // In January the sun gets 18 degrees below the horizon, so "None" keeps the plain angle times.
        XCTAssertNotNil(none)
        XCTAssertEqual(none!.dhuhr, angle!.dhuhr)
        XCTAssertLessThanOrEqual(none!.fajr, angle!.fajr)
    }

    func testStringApiDoesNotCrashAtHighLatitude() {
        let prayer = Prayer(method: .mwl, asrJuristic: .shafii, adjustHighLats: .none, timeFormat: .time24)
        let times = prayer.getPrayerTimes(TestUtils.getDate(year: 2025, month: 6, day: 21),
                                          latitude: stockholm.latitude, longitude: stockholm.longitude)
        XCTAssertEqual(times.count, 7)
        XCTAssertNotEqual(times["Fajr"], Prayer.PrayerName.InvalidTime.rawValue)
        XCTAssertNotEqual(times["Isha"], Prayer.PrayerName.InvalidTime.rawValue)
    }

    func testPolarNightReturnsNilInsteadOfCrashing() {
        let norway = calendar("Europe/Oslo")
        let tromso = location("Tromsø", 69.6492, 18.9553, "NO")
        for rule in [Prayer.AdjustingMethods.none, .angleBased, .midNight, .oneSeventh] {
            let attributes = PrayerAttribute(method: .mwl, asrMethod: .shafii, adjustAngle: rule, offsets: [])
            XCTAssertNil(Prayer.getPrayerTimes(location: tromso, date: date(2025, 12, 21, hour: 9, in: norway),
                                               attributes: attributes, calendar: norway))
        }
    }

    func testIshaAfterMidnightIsDatedTheNextDay() {
        let norway = calendar("Europe/Oslo")
        let oslo = location("Oslo", 59.9139, 10.7522, "NO")
        let attributes = PrayerAttribute(method: .mwl, asrMethod: .shafii, adjustAngle: .midNight, offsets: [])
        let day = date(2025, 6, 21, hour: 9, in: norway)

        let prayer = Prayer.getPrayerTimes(location: oslo, date: day, attributes: attributes, calendar: norway)

        XCTAssertNotNil(prayer)
        XCTAssertLessThan(prayer!.maghrib, prayer!.isha)
        XCTAssertEqual(norway.component(.day, from: prayer!.isha), 22)
        XCTAssertEqual(norway.component(.day, from: prayer!.fajr), 21)
    }
}
