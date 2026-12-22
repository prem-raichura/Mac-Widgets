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

    /// In a year that was only leafed to, the first key goes into that year, and not out of it again.
    public static func move(_ day: Day, _ move: Move, shownYear: Int, today: Day) -> Day {
        guard day.year != shownYear else { return Self.move(day, move, today: today) }
        let last = min(Day(year: shownYear, month: 12, day: 31), today)
        return min(Self.move(last, move, today: today), last)
    }

    /// Short names for the twelve rows, in the person's language. The Mac's own calendar may have other months.
    public static func monthNames(locale: Locale = .current) -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.shortStandaloneMonthSymbols
    }

    /// "Tue, 3 Mar: Good"
    public static func words(_ day: Day, _ mood: MoodLevel?, today: Day, locale: Locale = .current) -> String {
        "\(day.short(today: today, locale: locale)): \(mood?.name ?? "no mood")"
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

/// Which day the Moods page asks about, and which year it shows.
public struct MoodChoice: Equatable, Sendable {
    /// Nil is today, whatever day that is by now.
    private var chosen: Day?
    /// Nil is the year of the day.
    private var shown: Int?

    public init() {}

    public func day(today: Day) -> Day { chosen.map { min($0, today) } ?? today }
    public func isAnotherDay(today: Day) -> Bool { day(today: today) != today }

    /// The year goes along with the day.
    public mutating func choose(_ day: Day?, today: Day) {
        chosen = day.flatMap { $0 < today ? $0 : nil }
        shown = nil
    }

    public mutating func show(year: Int) { shown = year }

    /// From the `first` year with a mood, or the year of the chosen day before that, to this year.
    public func years(today: Day, first: Int?) -> ClosedRange<Int> { min(first ?? today.year, day(today: today).year, today.year)...today.year }

    public func year(today: Day, first: Int?) -> Int {
        let years = years(today: today, first: first)
        return min(max(shown ?? day(today: today).year, years.lowerBound), years.upperBound)
    }

    public func question(today: Day, locale: Locale = .current) -> String {
        isAnotherDay(today: today) ? "How was \(day(today: today).short(today: today, locale: locale))?" : "How is today?"
    }
}
