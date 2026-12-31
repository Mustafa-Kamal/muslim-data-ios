//
//  NonGregorianCalendarTests.swift
//  MuslimDataTests
//
//  Prayer data is keyed by Gregorian dates. A device whose region uses the Islamic (or Buddhist,
//  or Japanese) calendar must still get the times of the right Gregorian day.
//

@testable import MuslimData
import XCTest

final class NonGregorianCalendarTests: XCTestCase {
    private func gregorian(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    private let malmo = Location(id: 0, name: "Malmö", latitude: 55.605, longitude: 13.0038, countryCode: "SE",
                                 countryName: "Sweden", hasFixedPrayerTime: false, prayerDependentId: nil)

    private let attributes = PrayerAttribute(method: .mwl, asrMethod: .shafii, adjustAngle: .angleBased,
                                             offsets: [0, 0, 0, 0, 0, 0, 0])

    func testGregorianDeviceCalendarIsGregorianInDeviceTimeZone() {
        XCTAssertEqual(Calendar.gregorianDevice.identifier, .gregorian)
        XCTAssertEqual(Calendar.gregorianDevice.timeZone, TimeZone.current)
    }

    /// 30 Dec 2026 is 20 Rajab 1448. Reading year/month/day with an Islamic calendar gave the
    /// times of "1448-07-20" (July), so Malmö showed Fajr around 01:40 and Maghrib after 20:30.
    func testDefaultCalculationUsesGregorianDay() {
        let utc = gregorian("UTC")
        let date = gregorian("Europe/Stockholm").date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 12))!

        let times = Prayer.getPrayerTimes(location: malmo, date: date, attributes: attributes)
        let explicit = Prayer.getPrayerTimes(location: malmo, date: date, attributes: attributes,
                                             calendar: .gregorianDevice)

        XCTAssertEqual(times?.fajr, explicit?.fajr)
        XCTAssertEqual(times?.maghrib, explicit?.maghrib)
        // Sunset in Malmö at the end of December is about 14:40 UTC.
        XCTAssertEqual(utc.component(.hour, from: times!.maghrib), 14)
        XCTAssertEqual(utc.component(.month, from: times!.maghrib), 12)
    }

    func testIslamicCalendarComponentsWouldGiveTheWrongSeason() {
        // Guards the reasoning above: the Hijri month of this day is 7, which the formulas
        // would read as July.
        var islamic = Calendar(identifier: .islamicUmmAlQura)
        islamic.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let date = gregorian("Europe/Stockholm").date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 12))!
        XCTAssertEqual(islamic.component(.year, from: date), 1448)
        XCTAssertEqual(islamic.component(.month, from: date), 7)
    }

    func testFixedTimetableDateKeyIsGregorian() {
        let date = Calendar.gregorianDevice.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 12))!
        XCTAssertEqual(date.toDBDate(), "12-30")
    }

    func testTimeStringKeepsGregorianDay() {
        let calendar = Calendar.gregorianDevice
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 12))!
        let fajr = "06:17".toDate(date)
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fajr)
        XCTAssertEqual(parts.year, 2026)
        XCTAssertEqual(parts.month, 12)
        XCTAssertEqual(parts.day, 30)
        XCTAssertEqual(parts.hour, 6)
        XCTAssertEqual(parts.minute, 17)
    }
}
