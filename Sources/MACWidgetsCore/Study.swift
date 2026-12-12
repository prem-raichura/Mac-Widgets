import Foundation

extension Day {
    /// Calendar weekday numbering, with Sunday equal to 1.
    public var weekday: Int {
        Calendar(identifier: .gregorian).component(.weekday, from: startOfDay())
    }
}

public struct StudyPlan: Codable, Equatable, Sendable {
    public var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    public var includeToday = true
    public init() {}

    /// Count full weeks in constant time. The deadline is excluded.
    public func remaining(for goal: DateGoal, on today: Day) -> Int {
        let start = max(goal.start, includeToday ? today : today.adding(1))
        let days = start.days(to: goal.target)
        guard days > 0 else { return 0 }
        let selected = weekdays.intersection(1...7)
        let first = start.weekday
        let extra = (0..<(days % 7)).count { selected.contains((first - 1 + $0) % 7 + 1) }
        return days / 7 * selected.count + extra
    }
}

public struct HabitWeek: Sendable {
    public let days: [Day]
    public let completed: Int
    public let target: Int
    public var remaining: Int { max(0, target - completed) }
    public var fraction: Double { min(1, Double(completed) / Double(target)) }
}

public extension AppData {
    func week(for habit: Habit, on today: Day) -> HabitWeek {
        let first = today.adding(-((today.weekday - studio.weekStart.weekday + 7) % 7))
        let days = (0..<7).map(first.adding)
        return HabitWeek(days: days, completed: days.count { $0 <= today && habit.doneDays.contains($0) },
                         target: studio.target(for: habit.id))
    }
}
