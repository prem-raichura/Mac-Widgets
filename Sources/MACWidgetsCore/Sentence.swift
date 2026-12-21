import Foundation

/// A widget said as one sentence: words, chips that stand out, and the widget's button.
public struct Sentence: Equatable, Sendable {
    public enum Tone: Equatable, Sendable { case accent, weather, urgent }

    public enum Part: Equatable, Sendable {
        case words(String)
        /// `after` is punctuation drawn against the chip, so a line never starts with it.
        case chip(String, symbol: String? = nil, tone: Tone = .accent, after: String = "")
        case button(String, symbol: String, link: DeepLink)
    }

    public let parts: [Part]

    public init(_ parts: [Part]) { self.parts = parts }

    /// The sentence as plain text, chips and buttons in brackets.
    public var text: String {
        parts.map {
            switch $0 {
            case .words(let words): words
            case .chip(let label, _, _, let after): "[\(label)]\(after)"
            case .button(let label, _, _): "[\(label)]"
            }
        }.joined(separator: " ")
    }

    /// Which parts share a line: as many as fit, in order. A part wider than a line gets a line of its own.
    public static func rows(widths: [Double], maxWidth: Double, spacing: Double) -> [[Int]] {
        var rows: [[Int]] = [], current: [Int] = [], used = 0.0
        for (index, width) in widths.enumerated() {
            let needed = current.isEmpty ? width : used + spacing + width
            if !current.isEmpty && needed > maxWidth {
                rows.append(current)
                current = [index]
                used = width
            } else {
                current.append(index)
                used = needed
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }
}

/// What each widget says in the Sentence layout. Nil where the widget has no sentence, or shows a notice instead.
public enum Sentences {
    public static func make(_ kind: StudioKind, data: AppData, at date: Date, today: Day,
                            github: GitHubActivity?, song: Song?, weather: Weather?) -> Sentence? {
        switch kind {
        case .goal1, .goal2, .goal3:
            guard let slot = StudioKind.countdowns.firstIndex(of: kind), let goal = data.countdown(slot) else { return nil }
            return Sentence(countdown(goal.title, goal.status(on: today)))
        case .milestone:
            guard let milestone = data.milestones.leading(data.studio.pin(for: .milestone)).first else { return nil }
            return Sentence([.chip(days(milestone.elapsed(on: today))), .words("since \(milestone.title)")])
        case .streak:
            guard let habit = data.selectedHabits(for: .streak).first else { return nil }
            let streak = habit.streak(on: today)
            let done = Sentence.Part.button("Done", symbol: habit.doneDays.contains(today) ? "checkmark.circle.fill" : "circle",
                                            link: .markHabitDone(habit.id))
            return Sentence(streak > 0 ? [.chip(days(streak)), .words("of \(habit.title) in a row"), done]
                                       : [.words("No streak on \(habit.title) yet"), done])
        case .number:
            guard let goal = data.numberGoals.leading(data.studio.pin(for: .number)).first else { return nil }
            let unit = goal.unit.trimmingCharacters(in: .whitespaces)
            return Sentence([.chip("\(goal.current.short) of \(goal.target.short)"),
                             .words(unit.isEmpty ? "for \(goal.title)" : "\(unit) for \(goal.title)")])
        case .weekly:
            guard let habit = data.selectedHabits(for: .weekly).first else { return nil }
            let week = data.week(for: habit, on: today), count = "\(week.completed) of \(week.target)"
            return Sentence(week.remaining == 0 ? [.words("\(habit.title):"), .chip(count, after: ","), .words("target met")]
                                                : [.words("\(habit.title):"), .chip(count), .words("days this week")])
        case .study:
            guard let goal = data.studyGoal else { return nil }
            guard goal.target > today else { return Sentence(countdown(goal.title, goal.status(on: today))) }
            let left = data.studio.study.remaining(for: goal, on: today)
            return Sentence([.chip("\(left)"), .words("study \(left == 1 ? "day" : "days") left until \(goal.title)")])
        case .today:
            var parts: [Sentence.Part] = []
            let next = data.deadlines(from: today).first
            if !data.habits.isEmpty {
                parts += [.chip("\(data.completedHabits(on: today)) of \(data.habits.count)"), .words(next == nil ? "habits done" : "habits done,")]
            }
            if let next { parts += upcoming(next.title, in: today.days(to: next.date)) }
            return Sentence(parts.isEmpty ? [.words("Nothing due today")] : parts)
        case .year:
            let year = YearProgress(on: today)
            return Sentence([.chip(days(year.daysLeftInYear)), .words("left in \(today.year),"),
                             .chip("\(year.yearFraction.wholePercent)%"), .words("gone")])
        default:
            return nil
        }
    }

    static func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }

    /// Close dates stand out in red.
    private static func tone(_ days: Int) -> Sentence.Tone { days <= 7 ? .urgent : .accent }

    private static func countdown(_ title: String, _ status: GoalStatus) -> [Sentence.Part] {
        switch status {
        case .upcoming(let left): [.words("\(title) is"), .chip(days(left), tone: tone(left)), .words("away")]
        case .today: [.words("\(title) is"), .chip("today", tone: .urgent)]
        case .past(let ago): [.words("\(title) was"), .chip(days(ago)), .words("ago")]
        }
    }

    private static func upcoming(_ title: String, in left: Int) -> [Sentence.Part] {
        left <= 0 ? [.words("\(title) is"), .chip("today", tone: .urgent)] : [.words("\(title) in"), .chip(days(left), tone: tone(left))]
    }
}
