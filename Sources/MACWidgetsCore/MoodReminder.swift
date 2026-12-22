import Foundation

/// "How is today?" in the evening, on days without a mood. Off until somebody wants it.
public enum MoodReminder {
    public static let hour = 20
    private static let prefix = "mood-"

    public static func identifier(_ day: Day) -> String { prefix + day.description }
    /// Nil for the other notifications of the app.
    public static func day(in identifier: String) -> Day? { identifier.hasPrefix(prefix) ? Day(String(identifier.dropFirst(prefix.count))) : nil }

    /// The days of the week ahead that get a reminder. `moods` is the log of the app's data.
    public static func days(isOn: Bool, moods: [String: Int], now: Date, calendar: Calendar = .current) -> [Day] {
        guard isOn else { return [] }
        let today = Day(now, calendar: calendar), isOver = calendar.component(.hour, from: now) >= hour
        return (0..<7).map(today.adding).filter { moods[$0.description] == nil && !($0 == today && isOver) }
    }

    /// The day whose reminder may stay on the screen: today's, while it is not answered.
    public static func shown(isOn: Bool, moods: [String: Int], today: Day) -> Day? { isOn && moods[today.description] == nil ? today : nil }

    /// Eight in the evening wherever the Mac is by then.
    public static func moment(_ day: Day) -> DateComponents {
        // A calendar of its own would keep the time zone in which the week was planned.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return DateComponents(calendar: calendar, year: day.year, month: day.month, day: day.day, hour: hour)
    }

    /// The line under the switch.
    public static func line(isOn: Bool, isBlocked: Bool, locale: Locale = .current) -> LiveLine {
        if isOn, isBlocked { return LiveLine("Notifications are off for MAC Widgets.", action: .openNotifications, isProblem: true) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let time = Date(timeIntervalSince1970: Double(hour) * 3600).formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).hour().minute())
        return LiveLine("At \(time), on days without a mood.")
    }
}
