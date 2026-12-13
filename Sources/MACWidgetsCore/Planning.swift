import Foundation

public enum PlannerSection: String, CaseIterable, Sendable {
    case today, dates, numbers, habits, milestones
}

/// The two halves of the window: what a person plans, and what runs by itself or is there for fun.
public enum AppArea: String, CaseIterable, Sendable {
    case work, vibe
}

public enum VibePage: String, CaseIterable, Sendable {
    case now, github, songs, weather, focus, pet, moods, lock, themes
}

public enum AppPage: Hashable, Sendable {
    case work(PlannerSection)
    case vibe(VibePage)

    public var area: AppArea {
        switch self {
        case .work: .work
        case .vibe: .vibe
        }
    }

    /// The pages of an area in the order of their tabs. An area opens on its first page.
    public static func pages(in area: AppArea) -> [AppPage] {
        switch area {
        case .work: PlannerSection.allCases.map(AppPage.work)
        case .vibe: VibePage.allCases.map(AppPage.vibe)
        }
    }
}

public struct Milestone: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var date: Day

    public init(id: UUID = UUID(), title: String, date: Day) {
        self.id = id
        self.title = title
        self.date = date
    }

    public func elapsed(on day: Day) -> Int { max(0, date.days(to: day)) }
}

public struct Deadline: Identifiable, Sendable {
    public let id: UUID
    public let title: String
    public let date: Day
    public let color: GoalColor
    public let section: PlannerSection
    public let progress: Double
}

extension DateGoal {
    /// The year as a countdown, shown while there is no date goal yet.
    public static func year(of today: Day) -> DateGoal {
        DateGoal(title: String(today.year), start: Day(year: today.year, month: 1, day: 1),
                 target: Day(year: today.year, month: 12, day: 31))
    }
}

extension AppData {
    public func deadlines(from today: Day, days: Int? = nil) -> [Deadline] {
        let dates = dateGoals.map {
            Deadline(id: $0.id, title: $0.title, date: $0.target, color: $0.color,
                     section: .dates, progress: $0.progress(on: today))
        }
        let numbers = numberGoals.compactMap { goal -> Deadline? in
            guard let date = goal.deadline, goal.current < goal.target else { return nil }
            return Deadline(id: goal.id, title: goal.title, date: date, color: .orange,
                            section: .numbers, progress: goal.fraction)
        }
        let end = days.map { today.adding($0) }
        return (dates + numbers).filter { item in
            item.date >= today && (end.map { item.date < $0 } ?? true)
        }.sorted { $0.date < $1.date }
    }

    public func completedHabits(on day: Day) -> Int {
        habits.count { $0.doneDays.contains(day) }
    }
}

/// The leading offset follows the Mac's first weekday, including months that span six rows.
public struct MonthGrid: Sendable {
    public let leadingSpaces: Int
    public let days: [Day]
    public let weekdayLabels: [String]

    public init(on day: Day, firstWeekday: Int = Calendar.current.firstWeekday) {
        let start = day.adding(1 - day.day)
        let calendar = Calendar(identifier: .gregorian)
        let weekday = calendar.component(.weekday, from: start.startOfDay())
        leadingSpaces = (weekday - firstWeekday + 7) % 7
        days = (0...YearProgress(on: start).daysLeftInMonth).map(start.adding)
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        weekdayLabels = (0..<7).map { symbols[($0 + firstWeekday - 1) % 7] }
    }
}
