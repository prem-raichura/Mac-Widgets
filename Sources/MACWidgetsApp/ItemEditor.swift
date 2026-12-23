import Foundation
import MACWidgetsCore
import SwiftUI

/// What can open the sheet, and gets the keyboard back from it (13).
enum EditorOpener {
    /// The button at the top of the page, also for links and shortcuts.
    case add
    case firstDate, firstHabit
    /// The button of a list without anything on it.
    case empty
    case row
    case goalName, linkedGoal
    case city
    /// The buttons on the GitHub page that ask something first.
    case disconnect, privateTotals
    case themeOptions, lockWidgets, style
}

extension AppData {
    func count(of section: PlannerSection) -> Int {
        switch section {
        case .today: 0
        case .dates: dateGoals.count
        case .numbers: numberGoals.count
        case .habits: habits.count
        case .milestones: milestones.count
        }
    }
}

/// Takes the keyboard back when the sheet that this control opened has closed.
private struct TakesFocusBack: ViewModifier {
    let model: AppModel
    let opener: EditorOpener
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content.focused($focused).onChange(of: model.focusReturn) { _, new in
            // Once what is behind the sheet can take it again.
            if new == opener { Task { focused = true } }
        }
    }
}

extension View {
    func takesFocusBack(_ model: AppModel, as opener: EditorOpener) -> some View { modifier(TakesFocusBack(model: model, opener: opener)) }
}

/// What the sheet over the window is open for.
enum ItemEditor: Equatable, Identifiable {
    case date(DateGoal, isNew: Bool)
    case number(NumberGoal, isNew: Bool)
    case habit(Habit, isNew: Bool)
    case milestone(Milestone, isNew: Bool)
    /// What Focus is linked to.
    case focusGoal
    /// The search for the city of the weather.
    case city
    /// Questions about GitHub. They hold nothing to type.
    case disconnectGitHub, privateTotals
    /// Where a theme shows, and how much of it.
    /// With the theme in the big picture.
    case themeOptions(VibeTheme)
    /// What the lock screen shows.
    case lockWidgets
    /// Leaving the Widgets page before the style was saved.
    case unsavedStyle

    static func new(_ section: PlannerSection, today: Day) -> ItemEditor? {
        switch section {
        case .today: nil
        case .dates: .date(DateGoal(title: "", start: today, target: today), isNew: true)
        case .numbers: .number(NumberGoal(title: "", unit: "", current: 0, target: 0), isNew: true)
        case .habits: .habit(Habit(title: ""), isNew: true)
        case .milestones: .milestone(Milestone(title: "", date: today), isNew: true)
        }
    }

    static func find(_ id: UUID, in data: AppData) -> ItemEditor? {
        data.dateGoals.first { $0.id == id }.map { .date($0, isNew: false) }
            ?? data.numberGoals.first { $0.id == id }.map { .number($0, isNew: false) }
            ?? data.habits.first { $0.id == id }.map { .habit($0, isNew: false) }
            ?? data.milestones.first { $0.id == id }.map { .milestone($0, isNew: false) }
    }

    /// The item's own id, if it is about one.
    var item: UUID? {
        switch self {
        case .date(let goal, _): goal.id
        case .number(let goal, _): goal.id
        case .habit(let habit, _): habit.id
        case .milestone(let milestone, _): milestone.id
        case .focusGoal, .city, .disconnectGitHub, .privateTotals, .themeOptions, .lockWidgets, .unsavedStyle: nil
        }
    }

    var id: String { item?.uuidString ?? title }

    var isNew: Bool {
        switch self {
        case .date(_, let isNew), .number(_, let isNew), .habit(_, let isNew), .milestone(_, let isNew): isNew
        case .focusGoal, .city, .disconnectGitHub, .privateTotals, .themeOptions, .lockWidgets, .unsavedStyle: false
        }
    }

    var section: PlannerSection? {
        switch self {
        case .date: .dates
        case .number: .numbers
        case .habit: .habits
        case .milestone: .milestones
        case .focusGoal, .city, .disconnectGitHub, .privateTotals, .themeOptions, .lockWidgets, .unsavedStyle: nil
        }
    }

    var title: String {
        switch self {
        case .date, .number, .habit, .milestone: "\(isNew ? "Add" : "Edit") \(section?.itemName ?? "")"
        case .focusGoal: "Choose goal"
        case .city: "Choose city"
        case .disconnectGitHub: "Disconnect GitHub?"
        case .privateTotals: "Include private totals?"
        case .themeOptions: "Theme options"
        case .lockWidgets: "On your lock screen"
        case .unsavedStyle: "Save your changes?"
        }
    }
}

/// The fields of the sheet as they are typed. Nothing is saved before all of them can be read.
struct ItemDraft {
    enum Field: Hashable, CaseIterable { case title, day, start, current, target, unit, step, deadline }

    let editor: ItemEditor
    /// Dates without a year were written on this day, so they are also read with it, whatever day it is when they are saved.
    let openedOn: Day
    var title = ""
    /// The date, or for a milestone the day it began.
    var day = ""
    var start = ""
    var current = "", target = "", unit = "", step = ""
    var hasDeadline = false
    var deadline = ""
    var doneDays: Set<Day> = []
    var keepsOnToday = false
    private var openedStart = ""
    private var opened: [AnyHashable] = []

    init(_ editor: ItemEditor, data: AppData, today: Day) {
        self.editor = editor
        openedOn = today
        switch editor {
        case .date(let goal, let isNew):
            title = goal.title
            day = isNew ? "" : goal.target.typedText(today: today, past: false)
            start = goal.start.typedText(today: today, past: true)
            keepsOnToday = data.studio.pin(for: .heatmap) == goal.id
        case .number(let goal, let isNew):
            title = goal.title
            current = Self.text(goal.current)
            target = isNew ? "" : Self.text(goal.target)
            unit = goal.unit
            step = Self.text(goal.countsBy)
            hasDeadline = goal.deadline != nil
            deadline = (goal.deadline ?? today.addingMonths(1)).typedText(today: today, past: false)
        case .habit(let habit, _):
            title = habit.title
            doneDays = habit.doneDays
        case .milestone(let milestone, let isNew):
            title = milestone.title
            day = isNew ? "" : milestone.date.typedText(today: today, past: true)
        case .focusGoal, .city, .disconnectGitHub, .privateTotals, .themeOptions, .lockWidgets, .unsavedStyle: break
        }
        openedStart = start
        opened = snapshot
    }

    private var snapshot: [AnyHashable] { [title, day, start, current, target, unit, step, hasDeadline, deadline, doneDays, keepsOnToday] }

    /// Whether closing would throw something away.
    var isChanged: Bool { snapshot != opened }

    private var isMilestone: Bool { if case .milestone = editor { true } else { false } }

    var parsedDay: Day? { Day(typed: day, today: openedOn, past: isMilestone) }
    var parsedStart: Day? { Day(typed: start, today: openedOn, past: true) }
    /// Nothing typed counts by 1.
    private var parsedStep: Double? { step.trimmingCharacters(in: .whitespaces).isEmpty ? 1 : Double(typed: step) }
    var parsedDeadline: Day? { Day(typed: deadline, today: openedOn) }

    private static let format = FloatingPointFormatStyle<Double>.number.grouping(.never).precision(.significantDigits(1...17))
    private static func text(_ number: Double) -> String { number.formatted(format) }

    /// What is wrong and how to fix it, for each field that cannot be saved as it is.
    func errors(today: Day) -> [Field: String] {
        if editor.section == nil { return [:] }
        var errors: [Field: String] = [:]
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { errors[.title] = "Add a title." }
        let noDate = "Pick a real date, like 7 Feb.", noNumber = "Type a number, like 8."
        switch editor {
        case .date:
            let target = parsedDay
            if target == nil { errors[.day] = noDate }
            if let first = parsedStart {
                // A start that nobody touched moves along with the date.
                if let target, first > target, start != openedStart { errors[.start] = "Pick a day before the date." }
            } else {
                errors[.start] = noDate
            }
        case .number:
            if let number = Double(typed: current) {
                if number < 0 { errors[.current] = "Type 0 or more." }
            } else {
                errors[.current] = noNumber
            }
            if let number = Double(typed: target) {
                if number <= 0 { errors[.target] = "Type a number above 0." }
            } else {
                errors[.target] = noNumber
            }
            if (parsedStep ?? 0) <= 0 { errors[.step] = "Type a number above 0." }
            if hasDeadline, parsedDeadline == nil { errors[.deadline] = noDate }
        case .milestone:
            if let date = parsedDay {
                if date > max(today, openedOn) { errors[.day] = "Pick today or an earlier day." }
            } else {
                errors[.day] = noDate
            }
        case .habit, .focusGoal, .city, .disconnectGitHub, .privateTotals, .themeOptions, .lockWidgets, .unsavedStyle: break
        }
        return errors
    }

    /// Writes the draft into the saved data, together with what happened there while the sheet was open.
    func apply(to data: inout AppData) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        switch editor {
        case .date(var goal, let isNew):
            guard let target = parsedDay, let start = parsedStart else { return }
            goal.title = title
            goal.target = target
            goal.start = min(start, target)
            let saved = data.dateGoals.first { $0.id == goal.id }?.target, studied = data.studyGoal
            guard Self.put(goal, isNew: isNew, into: &data.dateGoals, merging: { _ in goal }) else { return }
            if saved != target { data.dateGoals.place(goal, on: openedOn) }
            // The first date is another one now. Nobody studies for the dentist, so the Study days widget keeps its date.
            if data.studio.pin(for: .study) == nil, let studied, studied.id != goal.id, studied.target >= openedOn, data.studyGoal?.id != studied.id {
                data.studio.pin(studied.id, for: .study)
            }
            if keepsOnToday {
                data.studio.pin(goal.id, for: .heatmap)
            } else if data.studio.pin(for: .heatmap) == goal.id {
                data.studio.pin(nil, for: .heatmap)
            }
        case .number(let opened, let isNew):
            guard let current = Double(typed: current), let target = Double(typed: target) else { return }
            var goal = opened
            goal.title = title
            goal.unit = unit.trimmingCharacters(in: .whitespaces)
            goal.current = current
            goal.target = target
            goal.deadline = hasDeadline ? parsedDeadline : nil
            goal.step = parsedStep == 1 ? nil : parsedStep
            Self.put(goal, isNew: isNew, into: &data.numberGoals) { goal.keepingProgress(of: $0, openedAs: opened) }
        case .habit(let opened, let isNew):
            var habit = opened
            habit.title = title
            habit.doneDays = doneDays
            Self.put(habit, isNew: isNew, into: &data.habits) { $0.merging(habit, openedAs: opened) }
        case .milestone(var milestone, let isNew):
            guard let date = parsedDay else { return }
            milestone.title = title
            milestone.date = date
            Self.put(milestone, isNew: isNew, into: &data.milestones) { _ in milestone }
        case .focusGoal, .city, .disconnectGitHub, .privateTotals, .themeOptions, .lockWidgets, .unsavedStyle: break
        }
    }

    /// False when the item was deleted elsewhere while its sheet was open.
    @discardableResult
    private static func put<Item: Identifiable>(_ item: Item, isNew: Bool, into list: inout [Item], merging: (Item) -> Item) -> Bool {
        if let index = list.firstIndex(where: { $0.id == item.id }) {
            list[index] = merging(list[index])
            return true
        }
        if isNew { list.append(item) }
        return isNew
    }
}
