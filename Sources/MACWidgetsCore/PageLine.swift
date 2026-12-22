import Foundation

/// The one number on the right of a row (D-020).
public struct ItemChip: Equatable, Sendable {
    public var text: String
    public var tone: ChipTone
    /// What VoiceOver says. Exact where the chip rounds.
    public var spoken: String

    public init(text: String, tone: ChipTone, spoken: String) {
        self.text = text; self.tone = tone; self.spoken = spoken
    }

    /// Days up to this many are close enough to be red.
    public static let urgentDays = 5

    /// How long until `target`: red within 5 days, then blue, and peach when it is far off and counts in larger units.
    public static func date(_ target: Day, on today: Day) -> ItemChip {
        let days = today.days(to: target)
        switch days {
        case ..<0: return ItemChip(text: "\(count(-days, "day")) ago", tone: .quiet, spoken: "\(count(-days, "day")) ago")
        case 0: return ItemChip(text: "Today", tone: .urgent, spoken: "Today")
        default:
            let (text, tone): (String, ChipTone) = switch days {
            case ...urgentDays: (count(days, "day"), .urgent)
            case ...100: (count(days, "day"), .accent)
            case ...180: (count(Int((Double(days) / 7).rounded()), "week"), .peach)
            case ..<730: (count(Int((Double(days) / 30.4).rounded()), "month"), .peach)
            default: (count(Int((Double(days) / 365.25).rounded()), "year"), .peach)
            }
            return ItemChip(text: text, tone: tone, spoken: "\(count(days, "day")) left")
        }
    }

    public static func number(_ goal: NumberGoal, on today: Day) -> ItemChip {
        let text = "\(goal.current.short) of \(goal.target.short)"
        let unit = goal.unit.trimmingCharacters(in: .whitespaces)
        let spoken = unit.isEmpty ? text : "\(text) \(unit)"
        if goal.current >= goal.target { return ItemChip(text: text, tone: .accent, spoken: "\(spoken), done") }
        let isClose = goal.deadline.map { today.days(to: $0) <= urgentDays } ?? false
        return ItemChip(text: text, tone: isClose ? .urgent : .quiet, spoken: spoken)
    }

    public static func streak(_ habit: Habit, on today: Day) -> ItemChip {
        let days = habit.streak(on: today)
        let text = days == 0 ? "No streak yet" : "\(days)-day streak"
        return ItemChip(text: text, tone: .quiet, spoken: text)
    }

    public static func since(_ milestone: Milestone, on today: Day) -> ItemChip {
        let days = milestone.elapsed(on: today)
        let text = days == 0 ? "Today" : count(days, "day")
        return ItemChip(text: text, tone: .accent, spoken: text)
    }

    /// "1 day", "3 days".
    static func count(_ number: Int, _ unit: String) -> String { "\(number) \(unit)\(number == 1 ? "" : "s")" }
}

/// A sentence with chips in it, as Today and Focus say it.
public struct PageLine: Equatable, Sendable {
    /// `after` is punctuation drawn against the piece, so that a line never starts with it.
    public enum Part: Equatable, Sendable {
        case words(String)
        case chip(String, ChipTone, after: String = "")
        /// A goal's name that can be clicked to choose another.
        case goal(String, after: String = "")
        case lineBreak
    }

    public var parts: [Part]

    public init(_ parts: [Part]) { self.parts = parts }

    /// The whole sentence for VoiceOver.
    public var spoken: String {
        parts.compactMap { part in
            switch part {
            case .words(let text): text
            case .chip(let text, _, let after), .goal(let text, let after): text + after
            case .lineBreak: nil
            }
        }.joined(separator: " ")
    }

    /// A title short enough for a sentence.
    static func shortened(_ title: String) -> String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.count <= 60 ? title : title.prefix(59).trimmingCharacters(in: .whitespaces) + "…"
    }
}

extension NumberGoal {
    /// The second line of its row: what is left to do, or the target. The unit is only here, the chip has no room for it.
    public func rowDetail(on today: Day, locale: Locale = .current) -> String {
        let unit = unit.trimmingCharacters(in: .whitespaces)
        let goal = "Target \(target.short)\(unit.isEmpty ? "" : " \(unit)")"
        guard let deadline, current < target else { return goal }
        let whole = unit.isEmpty ? "" : "\(target.short) \(unit), "
        if deadline < today { return "\(whole.isEmpty ? "Was" : "\(whole)was") due \(deadline.short(today: today, locale: locale))" }
        if deadline == today { return "\(whole)\((target - current).short) left, due today" }
        let pace = note(on: today)
        return whole + (pace.hasSuffix("left") ? "\(pace), due \(deadline.short(today: today, locale: locale))" : "\(pace) until \(deadline.short(today: today, locale: locale))")
    }
}

extension Habit {
    /// The seven days that end today, oldest first.
    public func lastWeek(on today: Day) -> [(day: Day, done: Bool)] {
        (0...6).map { today.adding($0 - 6) }.map { ($0, doneDays.contains($0)) }
    }

    /// This saved habit with what its sheet changed. Days ticked elsewhere while the sheet was open stay.
    public func merging(_ edited: Habit, openedAs opened: Habit) -> Habit {
        var habit = self
        habit.title = edited.title
        habit.doneDays.formUnion(edited.doneDays.subtracting(opened.doneDays))
        habit.doneDays.subtract(opened.doneDays.subtracting(edited.doneDays))
        return habit
    }
}
