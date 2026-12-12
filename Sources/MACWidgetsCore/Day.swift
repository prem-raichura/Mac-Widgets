import Foundation

/// A calendar day without a time or time zone, stored as "yyyy-MM-dd".
///
/// Day counts use a fixed UTC Gregorian calendar, so daylight saving changes cannot shift them.
public struct Day: Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    /// The first and last day that "yyyy-MM-dd" can hold.
    public static let earliest = Day(year: 1, month: 1, day: 1)
    public static let latest = Day(year: 9999, month: 12, day: 31)

    private static let utc = gregorian(in: .gmt)

    private static func gregorian(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day that `date` falls on in the calendar's time zone.
    public init(_ date: Date, calendar: Calendar = .current) {
        let parts = Self.gregorian(in: calendar.timeZone).dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    /// Reads "yyyy-MM-dd". Nil when the text is not a real date.
    public init?(_ text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.map(\.count) == [4, 2, 2],
            let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        self.init(year: year, month: month, day: day)
        // Impossible dates such as 30 February roll over, so they do not survive a round trip.
        guard Day(utcDate, calendar: Self.utc) == self else { return nil }
    }

    private var utcDate: Date {
        Self.utc.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public func days(to other: Day) -> Int {
        Self.utc.dateComponents([.day], from: utcDate, to: other.utcDate).day!
    }

    public func adding(_ days: Int) -> Day {
        Day(Self.utc.date(byAdding: .day, value: days, to: utcDate)!, calendar: Self.utc)
    }

    /// The same day in another month, or that month's last day when it is shorter.
    public func addingMonths(_ months: Int) -> Day {
        Day(Self.utc.date(byAdding: .month, value: months, to: utcDate)!, calendar: Self.utc)
    }

    public func clamped(to limits: ClosedRange<Day>) -> Day {
        min(max(self, limits.lowerBound), limits.upperBound)
    }

    /// The moment this day begins in the calendar's time zone.
    public func startOfDay(calendar: Calendar = .current) -> Date {
        let local = Self.gregorian(in: calendar.timeZone)
        return local.startOfDay(for: local.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!)
    }

    /// When a widget has to redraw: now, and at each of the next seven midnights.
    public static func refreshDates(from now: Date, calendar: Calendar = .current) -> [Date] {
        let today = Day(now, calendar: calendar)
        return [now] + (1...7).map { today.adding($0).startOfDay(calendar: calendar) }
    }

    public static func < (left: Day, right: Day) -> Bool {
        (left.year, left.month, left.day) < (right.year, right.month, right.day)
    }
}

extension Day: CustomStringConvertible {
    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }
}

extension Day: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let day = Day(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a date: \(text)")
        }
        self = day
    }

    public func encode(to encoder: any Encoder) throws {
        // Written anyway, such a date would make the whole file unreadable.
        guard (Day.earliest...Day.latest).contains(self) else {
            throw EncodingError.invalidValue(self, .init(
                codingPath: encoder.codingPath, debugDescription: "The year \(year) cannot be saved."))
        }
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}
