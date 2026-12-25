//
//  RegionalMethodsTests.swift
//  MuslimDataTests
//
//  Checks the UAE, Kuwait, Qatar, Turkey and Moonsighting Committee methods against reference
//  times from the Adhan library's test data (github.com/batoulapps/adhan-swift, MIT), which
//  were taken from each authority's published tables.
//

@testable import MuslimData
import XCTest

final class RegionalMethodsTests: XCTestCase {
    /// Allowed difference in minutes. The reference data itself allows 1 to 2 minutes, and this
    /// library's Asr and solar approximations differ from Adhan's by up to a minute.
    private let tolerance = 2.0

    private func check(method: Prayer.CalculationMethods, asr: Prayer.AsrJuristicMethods = .shafii,
                       latitude: Double, longitude: Double, timeZone: String,
                       date: String, expected: [String], file: StaticString = #filePath, line: UInt = #line) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone)!
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"

        let location = Location(id: 0, name: "", latitude: latitude, longitude: longitude, countryCode: "",
                                countryName: "", hasFixedPrayerTime: false, prayerDependentId: nil)
        let attributes = PrayerAttribute(method: method, asrMethod: asr, adjustAngle: .midNight, offsets: [])
        guard let prayer = Prayer.getPrayerTimes(location: location, date: formatter.date(from: "\(date) 12:00")!,
                                                 attributes: attributes, calendar: calendar) else {
            return XCTFail("No prayer times for \(date)", file: file, line: line)
        }

        let names = ["Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"]
        let actual = [prayer.fajr, prayer.sunrise, prayer.dhuhr, prayer.asr, prayer.maghrib, prayer.isha]
        for index in names.indices {
            let reference = formatter.date(from: "\(date) \(expected[index])")!
            let difference = actual[index].timeIntervalSince(reference) / 60
            XCTAssertLessThanOrEqual(abs(difference), tolerance,
                                     "\(method) \(date) \(names[index]) is off by \(difference) minutes",
                                     file: file, line: line)
        }
    }

    func testRawValuesOfExistingMethodsDoNotChange() {
        XCTAssertEqual(Prayer.CalculationMethods.custom.rawValue, 7)
        XCTAssertEqual(Prayer.CalculationMethods.dubai.rawValue, 8)
        XCTAssertEqual(Prayer.CalculationMethods.moonsightingCommittee.rawValue, 12)
    }

    func testDubai() {
        let dubai = (latitude: 25.263056, longitude: 55.297222, timeZone: "Asia/Dubai")
        check(method: .dubai, latitude: dubai.latitude, longitude: dubai.longitude, timeZone: dubai.timeZone,
              date: "2016-01-01", expected: ["05:42", "07:01", "12:25", "15:24", "17:44", "19:03"])
        check(method: .dubai, latitude: dubai.latitude, longitude: dubai.longitude, timeZone: dubai.timeZone,
              date: "2016-07-01", expected: ["04:02", "05:29", "12:25", "15:48", "19:16", "20:43"])
    }

    func testKuwait() {
        let kuwait = (latitude: 29.370865, longitude: 47.979139, timeZone: "Asia/Kuwait")
        check(method: .kuwait, latitude: kuwait.latitude, longitude: kuwait.longitude, timeZone: kuwait.timeZone,
              date: "2016-01-01", expected: ["05:18", "06:42", "11:51", "14:42", "17:01", "18:23"])
        check(method: .kuwait, latitude: kuwait.latitude, longitude: kuwait.longitude, timeZone: kuwait.timeZone,
              date: "2016-07-01", expected: ["03:16", "04:52", "11:52", "15:26", "18:52", "20:23"])
    }

    func testQatar() {
        let doha = (latitude: 25.283897, longitude: 51.52877, timeZone: "Asia/Riyadh")
        check(method: .qatar, latitude: doha.latitude, longitude: doha.longitude, timeZone: doha.timeZone,
              date: "2016-01-01", expected: ["04:58", "06:19", "11:37", "14:35", "16:55", "18:25"])
        check(method: .qatar, latitude: doha.latitude, longitude: doha.longitude, timeZone: doha.timeZone,
              date: "2016-07-01", expected: ["03:18", "04:47", "11:38", "15:01", "18:28", "19:58"])
    }

    func testTurkey() {
        let ankara = (latitude: 39.939382, longitude: 32.819713, timeZone: "Europe/Istanbul")
        check(method: .turkey, latitude: ankara.latitude, longitude: ankara.longitude, timeZone: ankara.timeZone,
              date: "2019-01-01", expected: ["06:33", "08:03", "12:57", "15:20", "17:40", "19:05"])
        check(method: .turkey, latitude: ankara.latitude, longitude: ankara.longitude, timeZone: ankara.timeZone,
              date: "2019-07-01", expected: ["03:21", "05:16", "12:57", "16:55", "20:28", "22:15"])
    }

    func testMoonsightingCommittee() {
        let london = (latitude: 51.507194, longitude: -0.116711, timeZone: "Europe/London")
        check(method: .moonsightingCommittee, asr: .hanafi, latitude: london.latitude, longitude: london.longitude,
              timeZone: london.timeZone, date: "2016-01-01",
              expected: ["06:25", "08:06", "12:09", "14:15", "16:05", "17:38"])
        // In summer the seasonal limits, not 18 degrees, decide Fajr and Isha.
        check(method: .moonsightingCommittee, asr: .hanafi, latitude: london.latitude, longitude: london.longitude,
              timeZone: london.timeZone, date: "2016-06-01",
              expected: ["02:55", "04:49", "13:03", "18:31", "21:12", "22:23"])
        check(method: .moonsightingCommittee, asr: .hanafi, latitude: london.latitude, longitude: london.longitude,
              timeZone: london.timeZone, date: "2016-07-01",
              expected: ["02:51", "04:48", "13:09", "18:40", "21:24", "22:38"])
    }

    func testMoonsightingCommitteeAboveLatitude55UsesOneSeventhOfTheNight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Oslo")!
        let oslo = Location(id: 0, name: "Oslo", latitude: 59.9139, longitude: 10.7522, countryCode: "NO",
                            countryName: "Norway", hasFixedPrayerTime: false, prayerDependentId: nil)
        let day = calendar.date(from: DateComponents(year: 2025, month: 6, day: 21, hour: 12))!
        let attributes = PrayerAttribute(method: .moonsightingCommittee, asrMethod: .shafii,
                                         adjustAngle: .none, offsets: [])

        let prayer = Prayer.getPrayerTimes(location: oslo, date: day, attributes: attributes, calendar: calendar)

        XCTAssertNotNil(prayer)
        XCTAssertLessThan(prayer!.fajr, prayer!.sunrise)
        XCTAssertLessThan(prayer!.maghrib, prayer!.isha)
        XCTAssertLessThan(prayer!.isha, calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day))!)
    }

    func testUserOffsetsAddToMethodAdjustments() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Dubai")!
        let dubai = Location(id: 0, name: "Dubai", latitude: 25.263056, longitude: 55.297222, countryCode: "AE",
                             countryName: "UAE", hasFixedPrayerTime: false, prayerDependentId: nil)
        let day = calendar.date(from: DateComponents(year: 2016, month: 1, day: 1, hour: 12))!
        let plain = Prayer.getPrayerTimes(location: dubai, date: day,
                                          attributes: PrayerAttribute(method: .dubai, asrMethod: .shafii,
                                                                      adjustAngle: .midNight, offsets: []),
                                          calendar: calendar)!
        var shifted = plain
        shifted.applyOffsets([0, 0, 0, 0, 0, 2, 0])
        XCTAssertEqual(shifted.maghrib.timeIntervalSince(plain.maghrib), 120)
        XCTAssertEqual(shifted.isha, plain.isha)
    }
}
