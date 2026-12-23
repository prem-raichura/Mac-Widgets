import CoreFoundation
import Foundation

public enum GoalColor: String, Codable, CaseIterable, Sendable {
    case blue, green, orange, pink, purple, teal
}

public enum GoalStatus: Equatable, Sendable {
    case upcoming(Int)
    case today
    case past(Int)

    /// The number to show large. Nil on the day itself.
    public var count: Int? {
        switch self {
        case .upcoming(let days), .past(let days): days
        case .today: nil
        }
    }

    public var unit: String {
        switch self {
        case .upcoming(let days): days == 1 ? "day left" : "days left"
        case .today: "Today"
        case .past(let days): days == 1 ? "day ago" : "days ago"
        }
    }

    public var label: String { count.map { "\($0) \(unit)" } ?? unit }

    /// For large text: "47 days", "Today", "3 days ago".
    public var short: String { if case .upcoming(let days) = self { days == 1 ? "1 day" : "\(days) days" } else { label } }
}

/// Counts down to a date.
public struct DateGoal: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var start: Day
    public var target: Day
    public var color: GoalColor

    public init(id: UUID = UUID(), title: String, start: Day, target: Day, color: GoalColor = .blue) {
        self.id = id
        self.title = title
        self.start = start
        self.target = target
        self.color = color
    }

    public func status(on today: Day) -> GoalStatus {
        let days = today.days(to: target)
        if days == 0 { return .today }
        return days > 0 ? .upcoming(days) : .past(-days)
    }

    /// How much of the time between start and target is used, from 0 to 1.
    public func progress(on today: Day) -> Double {
        if today >= target { return 1 }
        let total = start.days(to: target)
        guard total > 0 else { return 0 }
        return min(max(Double(start.days(to: today)) / Double(total), 0), 1)
    }
}

extension [DateGoal] {
    /// Nearest goal first. Goals that have passed go last, most recent first.
    public func nearestFirst(on today: Day) -> [DateGoal] {
        let upcoming = filter { $0.target >= today }.sorted { $0.target < $1.target }
        let past = filter { $0.target < today }.sorted { $0.target > $1.target }
        return upcoming + past
    }

    /// Puts a new date, or one whose day has changed, in front of the first that comes after it. The others keep the order
    /// that somebody gave them. A date that has passed says nothing about where one to come belongs: the first to pass
    /// still stands on top.
    public mutating func place(_ goal: DateGoal, on today: Day) {
        removeAll { $0.id == goal.id }
        let isAhead = goal.target >= today
        let next = firstIndex { ($0.target >= today) == isAhead && (isAhead ? goal.target < $0.target : goal.target > $0.target) }
        insert(goal, at: next ?? (isAhead ? lastIndex { $0.target >= today }.map { $0 + 1 } ?? 0 : count))
    }
}

extension Double {
    public init?(typed text: String, locale: Locale = .current) {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let identifier = CFLocaleCreateCanonicalLocaleIdentifierFromString(nil, locale.identifier as CFString)
        let cfLocale = CFLocaleCreate(nil, identifier)
        let formatter = CFNumberFormatterCreate(nil, cfLocale, .decimalStyle)
        var range = CFRange(location: 0, length: input.utf16.count)
        guard let number = CFNumberFormatterCreateNumberFromString(nil, formatter, input as CFString, &range, 0),
              range.length == input.utf16.count else { return nil }
        let value = (number as NSNumber).doubleValue
        guard value.isFinite else { return nil }
        self = value
    }
}

/// Counts up to a number, such as 40 of 100 problems solved.
public struct NumberGoal: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var unit: String
    public var current: Double
    public var target: Double
    public var deadline: Day?
    /// How much + and − change it. Nil is 1.
    public var step: Double?

    public init(
        id: UUID = UUID(), title: String, unit: String, current: Double, target: Double, deadline: Day? = nil, step: Double? = nil
    ) {
        self.id = id
        self.title = title
        self.unit = unit
        self.current = current
        self.target = target
        self.deadline = deadline
        self.step = step
    }

    public var countsBy: Double { step.flatMap { $0 > 0 && $0.isFinite ? $0 : nil } ?? 1 }

    /// With one decimal at most, or as many as it counts by.
    public func text(_ value: Double) -> String {
        let places = (1...3).first { let part = countsBy * pow(10, Double($0)); return abs(part - part.rounded()) < 1e-6 } ?? 3
        return value.formatted(.number.precision(.fractionLength(0...places)))
    }

    public var progressText: String { "\(text(current)) of \(text(target))" }

    /// What it is after + (1) or − (-1). Without the crumbs of adding tenths, which its sheet would show.
    public func counted(_ times: Double) -> Double {
        let sum = max(0, current + times * countsBy)
        return sum < 1e6 ? (sum * 1e9).rounded() / 1e9 : sum
    }

    public var fraction: Double {
        guard target > 0 else { return 0 }
        return min(max(current / target, 0), 1)
    }

    /// Amount needed per day to finish on time. Nil when there is no deadline left to aim for.
    public func perDayNeeded(on today: Day) -> Double? {
        guard let deadline, current < target, today <= deadline else { return nil }
        return (target - current) / Double(max(today.days(to: deadline), 1))
    }

    /// This edit with the progress that was recorded elsewhere while its form was open.
    /// A number the form itself changed wins.
    public func keepingProgress(of saved: NumberGoal, openedAs original: NumberGoal) -> NumberGoal {
        guard current == original.current else { return self }
        var goal = self
        goal.current = saved.current
        return goal
    }

    /// One short line on where this goal stands.
    public func note(on today: Day) -> String {
        if current >= target { return "Done" }
        if let pace = perDayNeeded(on: today) {
            if pace >= 0.1 { return "\(pace.short) per day" }
            // A slow pace would round to "0 per day", which reads as nothing to do.
            let left = target - current
            let daysLeft = today.days(to: deadline!)
            return left < 1 ? "\(left.formatted(.number.precision(.significantDigits(1...2)))) left"
                : "1 every \(Int(Double(daysLeft) / left)) days"
        }
        return deadline == nil ? "\(fraction.wholePercent)% done" : "Date passed"
    }
}

/// Something to do every day.
public struct Habit: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var doneDays: Set<Day>

    public init(id: UUID = UUID(), title: String, doneDays: Set<Day> = []) {
        self.id = id
        self.title = title
        self.doneDays = doneDays
    }

    /// Days in a row up to today. Today only counts once done, but does not break the streak before that.
    public func streak(on today: Day) -> Int {
        var cursor = doneDays.contains(today) ? today : today.adding(-1)
        var count = 0
        while doneDays.contains(cursor) {
            count += 1
            cursor = cursor.adding(-1)
        }
        return count
    }
}

/// How much of the year and month is used, counting today as used.
public struct YearProgress: Equatable, Sendable {
    public let yearFraction: Double
    public let monthFraction: Double
    public let daysLeftInYear: Int
    public let daysLeftInMonth: Int

    public init(on today: Day) {
        let yearStart = Day(year: today.year, month: 1, day: 1)
        let nextYear = Day(year: today.year + 1, month: 1, day: 1)
        let monthStart = Day(year: today.year, month: today.month, day: 1)
        let nextMonth = today.month == 12 ? nextYear : Day(year: today.year, month: today.month + 1, day: 1)

        daysLeftInYear = today.days(to: nextYear) - 1
        daysLeftInMonth = today.days(to: nextMonth) - 1
        yearFraction = Double(yearStart.days(to: today) + 1) / Double(yearStart.days(to: nextYear))
        monthFraction = Double(today.day) / Double(monthStart.days(to: nextMonth))
    }
}
