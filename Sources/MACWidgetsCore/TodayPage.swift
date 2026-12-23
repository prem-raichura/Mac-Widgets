import Foundation

/// What Today says: a greeting with the one thing that matters, and a line for each thing that cannot wait (D-019).
public struct TodayPage: Equatable, Sendable {
    /// "Tuesday 22 December", in the way of the Mac's region.
    public var date: String
    public var greeting: PageLine
    public var notes: [PageLine]
    /// Nothing is saved yet that has to do with today.
    public var invites: Bool

    static let eveningHour = 18
    static let mostDeadlines = 3

    public static func make(name: String, data: AppData, at date: Date, calendar: Calendar = .current, locale: Locale = .current) -> TodayPage {
        let today = Day(date, calendar: calendar), hour = calendar.component(.hour, from: date)
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        let hello = hour < 12 ? "Good morning" : hour < eveningHour ? "Good afternoon" : "Good evening"
        let first = Greeting.firstName(from: name)
        let main = mainDate(data, on: today)
        let matter = main.map { about($0, on: today) } ?? aboutHabits(data.habits, on: today) ?? aboutNumbers(data.numberGoals)
        return TodayPage(
            date: date.formatted(style.weekday(.wide).day().month(.wide)),
            greeting: PageLine([.words(first.isEmpty ? "\(hello)." : "\(hello), \(first).")] + (matter.map { [.lineBreak] + $0 } ?? [])),
            notes: deadlines(data, except: main?.id, on: today) + chosen(data, on: today)
                // Without a date the greeting is about the habits already.
                + (hour >= eveningHour && main != nil ? openHabits(data.habits, on: today) : []),
            invites: matter == nil)
    }

    /// The pinned date, otherwise the nearest one ahead, otherwise the last one that passed.
    private static func mainDate(_ data: AppData, on today: Day) -> DateGoal? {
        let pin = data.studio.pin(for: .heatmap)
        return data.dateGoals.first { $0.id == pin } ?? data.dateGoals.nearestFirst(on: today).first
    }

    private static func about(_ goal: DateGoal, on today: Day) -> [PageLine.Part] {
        let title = PageLine.shortened(goal.title), days = today.days(to: goal.target)
        if days == 0 { return [.words("\(title) is"), .chip("today", .urgent, after: ".")] }
        if days < 0 { return [.words("\(title) was"), .chip(ItemChip.count(-days, "day"), .quiet), .words("ago.")] }
        let chip = ItemChip.date(goal.target, on: today)
        return [.words("\(title) is"), .chip(chip.text, chip.tone), .words("away.")]
    }

    private static func aboutHabits(_ habits: [Habit], on today: Day) -> [PageLine.Part]? {
        guard let first = habits.first else { return nil }
        let done = habits.count { $0.doneDays.contains(today) }
        if habits.count == 1 { return [.words("\(PageLine.shortened(first.title)) is \(done == 1 ? "done" : "still open") today.")] }
        return [.chip("\(done) of \(habits.count)", .accent), .words("habits done today.")]
    }

    private static func aboutNumbers(_ goals: [NumberGoal]) -> [PageLine.Part]? {
        goals.first.map { [.words("\(PageLine.shortened($0.title)) is at"), .chip("\($0.current.short) of \($0.target.short)", .accent, after: ".")] }
    }

    private static func deadlines(_ data: AppData, except main: UUID?, on today: Day) -> [PageLine] {
        let close = data.deadlines(from: today, days: ItemChip.urgentDays + 1).filter { $0.id != main }
        var lines = close.prefix(mostDeadlines).map { item in
            let title = PageLine.shortened(item.title), days = today.days(to: item.date)
            return days == 0 ? PageLine([.words("\(title) is due"), .chip("today", .urgent, after: ".")])
                : PageLine([.words("\(title) is due in"), .chip(ItemChip.count(days, "day"), .urgent, after: ".")])
        }
        let more = close.count - lines.count
        if more > 0 { lines.append(PageLine([.words("\(more) more \(more == 1 ? "is" : "are") due within \(ItemChip.urgentDays) days.")])) }
        return lines
    }

    /// The lines that Widget Studio can switch on for Today.
    private static func chosen(_ data: AppData, on today: Day) -> [PageLine] {
        var lines: [PageLine] = []
        if data.studio.showStudy, let goal = data.studyGoal {
            let days = data.studio.study.remaining(for: goal, on: today)
            if days > 0 { lines.append(PageLine([.words("\(PageLine.shortened(goal.title)) has"), .chip("\(days) study \(days == 1 ? "day" : "days")", .accent), .words("left.")])) }
        }
        if data.studio.showWeekly, let habit = data.selectedHabits(for: .weekly).first {
            let week = data.week(for: habit, on: today)
            lines.append(PageLine([.words("\(PageLine.shortened(habit.title)) is at"), .chip("\(week.completed) of \(week.target)", .accent), .words("this week.")]))
        }
        return lines
    }

    private static func openHabits(_ habits: [Habit], on today: Day) -> [PageLine] {
        let open = habits.filter { !$0.doneDays.contains(today) }.map { PageLine.shortened($0.title) }
        return switch open.count {
        case 0: []
        case 1: [PageLine([.words("\(open[0]) is still open today.")])]
        case 2: [PageLine([.words("\(open[0]) and \(open[1]) are still open today.")])]
        default: [PageLine([.words("\(open.count) habits are still open today.")])]
        }
    }
}
