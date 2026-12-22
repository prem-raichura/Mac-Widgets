import CoreGraphics
import Foundation

/// A year as twelve rows of days, for one grid that is drawn, clicked and walked through as a whole.
public struct MoodYear: Equatable, Sendable {
    public enum Move: Sendable { case left, right, up, down, home, end }

    public let year: Int
    public let months: [[Day]]

    public init(_ year: Int) {
        self.year = year
        months = (1...12).map { month in (0..<Day.dayCount(year: year, month: month)).map { Day(year: year, month: month, day: 1).adding($0) } }
    }

    /// The day under a point. Between two squares, the nearer one. Nil outside and for days to come.
    public func day(at point: CGPoint, side: Double, gap: Double, today: Day) -> Day? {
        let pitch = side + gap, column = ((point.x + gap / 2) / pitch).rounded(.down), row = ((point.y + gap / 2) / pitch).rounded(.down)
        guard (0..<31).contains(column), (0..<12).contains(row) else { return nil }
        let days = months[Int(row)], index = Int(column)
        return index < days.count && days[index] <= today ? days[index] : nil
    }

    /// Left and right go on into the next year or the one before; up and down stay in the year. Never beyond today.
    public static func move(_ day: Day, _ move: Move, today: Day) -> Day {
        let new = switch move {
        case .left: max(day, Day.earliest.adding(1)).adding(-1)
        case .right: day.adding(1)
        case .up: day.month > 1 ? day.addingMonths(-1) : day
        case .down: day.month < 12 ? day.addingMonths(1) : day
        case .home: Day(year: day.year, month: 1, day: 1)
        case .end: Day(year: day.year, month: 12, day: 31)
        }
        return min(new, today)
    }

    /// "March 2026: 4 Great, 10 Good, 17 without a mood". Days to come do not count.
    public func spoken(month: Int, moods: [Day: MoodLevel], today: Day, locale: Locale = .current) -> String {
        let days = months[month - 1].filter { $0 <= today }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).month(.wide).year()
        let name = months[month - 1][0].startOfDay(calendar: calendar).formatted(style)
        let counts = days.compactMap { moods[$0] }.reduce(into: [MoodLevel: Int]()) { $0[$1, default: 0] += 1 }
        guard !counts.isEmpty else { return "\(name): no moods" }
        let without = days.count - counts.values.reduce(0, +)
        let parts = MoodLevel.allCases.reversed().compactMap { level in counts[level].map { "\($0) \(level.name)" } }
        return "\(name): \((parts + (without > 0 ? ["\(without) without a mood"] : [])).joined(separator: ", "))"
    }
}
