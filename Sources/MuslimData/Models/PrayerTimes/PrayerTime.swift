//
//  PrayerTimes.swift
//  MuslimData
//
//  Created by Kosrat D. Ahmad on 9/28/18.
//

import Foundation

/// Prayer times object that will be use to get static prayer times from database.
public struct PrayerTime {
    // MARK: - Properties

    public var fajr: Date
    public var sunrise: Date
    public var dhuhr: Date
    public var asr: Date
    public var maghrib: Date
    public var isha: Date

    public init(fajr: Date, sunrise: Date, dhuhr: Date, asr: Date, maghrib: Date, isha: Date) {
        self.fajr = fajr
        self.sunrise = sunrise
        self.dhuhr = dhuhr
        self.asr = asr
        self.maghrib = maghrib
        self.isha = isha
    }
    
    // MARK: - Internal Methods

    /// Apply minute offsets to the current prayer times.
    ///
    /// Two layouts are accepted:
    /// - 6 values: Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha.
    /// - 7 values, the order `Prayer` calculates in: Fajr, Sunrise, Dhuhr, Asr, Sunset, Maghrib, Isha.
    ///   The Sunset value is ignored because `PrayerTime` has no sunset.
    ///
    /// Missing values count as 0, so a short array never crashes.
    ///
    /// - Parameter offsets: List of double values as prayer offsets, in minutes.
    mutating func applyOffsets(_ offsets: [Double]) {
        let ordered = offsets.count >= 7
            ? [offsets[0], offsets[1], offsets[2], offsets[3], offsets[5], offsets[6]]
            : offsets
        func offset(_ index: Int) -> Double { index < ordered.count ? ordered[index] : 0 }

        fajr = fajr.addMinutes(offset(0))
        sunrise = sunrise.addMinutes(offset(1))
        dhuhr = dhuhr.addMinutes(offset(2))
        asr = asr.addMinutes(offset(3))
        maghrib = maghrib.addMinutes(offset(4))
        isha = isha.addMinutes(offset(5))
    }

    /// Apply daylight saving time to the current prayer times.
    ///
    /// Fixed prayer times are stored in standard time. The shift is the daylight-saving offset in
    /// effect on `date`, the day the times are for, not on the day the app happens to run.
    ///
    /// - Parameters:
    ///   - date: The day these prayer times belong to.
    ///   - timeZone: Time zone to check. Defaults to the device time zone.
    mutating func applyDST(for date: Date, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        let shift = timeZone.daylightSavingTimeOffset(for: noon)
        guard shift != 0 else { return }

        fajr = fajr.addingTimeInterval(shift)
        sunrise = sunrise.addingTimeInterval(shift)
        dhuhr = dhuhr.addingTimeInterval(shift)
        asr = asr.addingTimeInterval(shift)
        maghrib = maghrib.addingTimeInterval(shift)
        isha = isha.addingTimeInterval(shift)
    }

    // MARK: - Public Methods

    /// Format prayer times from Date object to String by "HH:mm" or "hh:mm a" pattern which
    /// depends on the given time format.
    ///
    /// - Parameter format: TimeFormat instance.
    /// - Returns: Array of formatted prayer times
    public func formatPrayers(_ format: TimeFormat, locale: Locale = Locale(identifier: "en_US")) -> [String] {
        [fajr.format(format: format, locale: locale),
         sunrise.format(format: format, locale: locale),
         dhuhr.format(format: format, locale: locale),
         asr.format(format: format, locale: locale),
         maghrib.format(format: format, locale: locale),
         isha.format(format: format, locale: locale)]
    }

    /// Get next prayer index and if all prayer times passed it will return 0.
    ///
    /// - Returns: Next prayer index
    public func nextPrayerIndex() -> Int {
        let prayers = [fajr, sunrise, dhuhr, asr, maghrib, isha]
        let now = Date()

        for index in 0 ..< prayers.count where prayers[index] > now {
            return index
        }
        return -1
    }

    /// Get next prayer remaining time interval
    ///
    /// - Returns: TimeInterval
    public func nextPrayerInterval() -> TimeInterval {
        let prayers = [fajr, sunrise, dhuhr, asr, maghrib, isha]
        let index = nextPrayerIndex()

        // If all prayer times passed then return remaining time interval for next Fajr prayer.
        if index == -1 {
            let calendar = Calendar.gregorianDevice
            var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: prayers[0])
            components.day = components.day! + 1
            let newFajr = calendar.date(from: components)!
            return newFajr.timeIntervalSinceNow
        }

        return prayers[index].timeIntervalSinceNow
    }

    /// Get next prayer remaining time with "HH:mm:ss" pattern.
    ///
    /// - Returns: String of next prayer remaining time.
    public func nextPrayerTimeRemaining() -> String {
        let time = nextPrayerInterval()
        let hours = Int(time) / 3600
        let minutes = Int(time) / 60 % 60
        let seconds = Int(time) % 60
        return String(format: "%02i:%02i:%02i", hours, minutes, seconds)
    }
    
    public subscript(index: Int) -> Date {
        let prayers = [fajr, sunrise, dhuhr, asr, maghrib, isha]
        return if (index < 0) {
            prayers[5]
        } else {
            prayers[index]
        }
    }
}
