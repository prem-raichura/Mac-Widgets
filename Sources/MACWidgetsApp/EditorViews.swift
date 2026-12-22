import MACWidgetsCore
import SwiftUI

struct TrackerList: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    /// Its own, because while a page leaves, the model already names the next one.
    let section: PlannerSection

    @ViewBuilder var body: some View {
        switch section {
        case .today:
            TodayView(model: model, gitHub: gitHub, songs: songs)
        case .dates:
            ItemList(
                model: model, section: .dates, items: \.dateGoals, title: \.title,
                hint: "Drag to reorder. Pin a goal in Widget Studio to keep it on Today.",
                makeNew: { DateGoal(title: "", start: model.today, target: model.today.adding(30)) },
                row: { DateGoalRow(goal: $0, today: model.today) },
                sheet: { item, save in
                    ItemSheet(draft: item, title: \.title, validated: { $0 },
                              form: { DateGoalForm(goal: $0, today: model.today) }, save: save)
                })
        case .numbers:
            ItemList(
                model: model, section: .numbers, items: \.numberGoals, title: \.title,
                hint: "Count up to a number, such as 40 of 100 problems solved.",
                makeNew: { NumberGoal(title: "", unit: "", current: 0, target: 100) },
                mergeEdits: { opened, saved, edited in edited.keepingProgress(of: saved, openedAs: opened) },
                row: { NumberGoalRow(goal: $0, today: model.today) },
                sheet: { item, save in
                    ItemSheet(draft: NumberGoalDraft(item), title: \.goal.title, validated: { $0.validated },
                              form: { NumberGoalForm(draft: $0, today: model.today) }, save: save)
                })
        case .habits:
            VStack(spacing: 0) {
                if !model.data.habits.isEmpty { HabitOverview(habits: model.data.habits, today: model.today) }
                ItemList(
                    model: model, section: .habits, items: \.habits, title: \.title,
                    hint: "Click a habit to check in today. Use its calendar to correct past days.",
                    makeNew: { Habit(title: "") },
                    mergeEdits: { _, saved, edited in
                        var habit = saved
                        habit.title = edited.title
                        return habit
                    },
                    row: { HabitRow(habit: $0, model: model) },
                    sheet: { item, save in
                        ItemSheet(draft: item, title: \.title, validated: { $0 },
                                  form: { HabitForm(habit: $0) }, save: save)
                    })
            }
        case .milestones:
            ItemList(
                model: model, section: .milestones, items: \.milestones, title: \.title,
                hint: "Count the days since something happened.",
                makeNew: { Milestone(title: "", date: model.today) },
                row: { MilestoneRow(milestone: $0, today: model.today) },
                sheet: { item, save in
                    ItemSheet(draft: item, title: \.title, validated: { $0 },
                              form: { draft in
                                  DayField(title: "Date", selection: draft.date, today: model.today,
                                           limits: Day.earliest...model.today,
                                           choices: [("Today", model.today), ("Yesterday", model.today.adding(-1)),
                                                     ("1 week ago", model.today.adding(-7))])
                              }, save: save)
                })
        }
    }
}

// MARK: - Shared tracker editor

private struct ItemList<Item: Identifiable & Equatable, Row: View, Sheet: View>: View {
    let model: AppModel
    let section: PlannerSection
    let items: WritableKeyPath<AppData, [Item]>
    let title: WritableKeyPath<Item, String>
    let hint: String
    let makeNew: () -> Item
    /// Joins an edit with what was saved while its form was open.
    var mergeEdits: (_ opened: Item, _ saved: Item, _ edited: Item) -> Item = { _, _, edited in edited }
    @ViewBuilder let row: (Item) -> Row
    let sheet: (Item, @escaping (Item) -> Bool) -> Sheet

    @Environment(\.pageMargin) private var margin
    @State private var editing: Item?
    @State private var deleting: Item?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            List {
                ForEach(model.data[keyPath: items]) { item in
                    HStack(spacing: 10) {
                        row(item)
                        Menu("Actions for \(item[keyPath: title])", systemImage: "ellipsis") { actions(for: item) }
                            .menuStyle(.button).menuIndicator(.hidden).buttonStyle(RowIconStyle())
                            .fixedSize().help("Edit or delete")
                    }
                    .frame(minHeight: 58)
                    .contentShape(Rectangle())
                    .contextMenu { actions(for: item) }
                    .listRowBackground(Color.clear)
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    .alignmentGuide(.listRowSeparatorTrailing) { $0.width }
                }
                .onMove { from, to in
                    model.update { $0[keyPath: items].move(fromOffsets: from, toOffset: to) }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .font(.system(size: 14))
            .overlay {
                if model.data[keyPath: items].isEmpty {
                    VStack(spacing: 14) {
                        Text("No \(section.itemName)s yet").font(.system(size: 17, weight: .medium))
                        Button("Add a \(section.itemName)", systemImage: "plus") { editing = makeNew() }
                            .buttonStyle(AddLinkStyle())
                    }
                }
            }
            Text(hint).font(.callout).foregroundStyle(.quiet).padding(.horizontal, 10)
        }
        .padding(.horizontal, margin - 10)   // The list has 10 of its own.
        .padding(.top, 24)
        .padding(.bottom, 20)
        .onChange(of: model.pendingAddition, initial: true) {
            guard model.pendingAddition == section else { return }
            model.pendingAddition = nil
            editing = makeNew()
        }
        .onChange(of: editing == nil) { model.isEditing = editing != nil }
        // Only for a form of this list. The page that arrives may have opened one by now.
        .onDisappear { if editing != nil { model.isEditing = false } }
        .sheet(item: $editing) { opened in
            sheet(opened) { save($0, openedAs: opened) }
        }
        .confirmationDialog(
            "Delete “\(deleting?[keyPath: title] ?? "")”?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { item in
            Button("Delete", role: .destructive) {
                model.update { $0[keyPath: items].removeAll { $0.id == item.id } }
            }
        } message: { _ in
            Text("This cannot be undone.")
        }
    }

    @ViewBuilder private func actions(for item: Item) -> some View {
        Button("Edit", systemImage: "pencil") { editing = item }
        Button("Delete", systemImage: "trash", role: .destructive) { deleting = item }
    }

    private func save(_ item: Item, openedAs opened: Item) -> Bool {
        model.update { data in
            if let index = data[keyPath: items].firstIndex(where: { $0.id == item.id }) {
                data[keyPath: items][index] = mergeEdits(opened, data[keyPath: items][index], item)
            } else {
                data[keyPath: items].append(item)
            }
        }
    }
}

private struct ItemSheet<Draft, Item, ItemForm: View>: View {
    @State var draft: Draft
    let title: WritableKeyPath<Draft, String>
    let validated: (Draft) -> Item?
    @ViewBuilder let form: (Binding<Draft>) -> ItemForm
    let save: (Item) -> Bool
    @Environment(\.dismiss) private var dismiss

    private var itemToSave: Item? {
        var candidate = draft
        candidate[keyPath: title] = candidate[keyPath: title].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate[keyPath: title].isEmpty else { return nil }
        return validated(candidate)
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                TextField("Name", text: Binding(get: { draft[keyPath: title] }, set: { draft[keyPath: title] = $0 }),
                          prompt: Text("Required"))
                form($draft)
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    if let item = itemToSave, save(item) { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(Color.plannerFill)
                .disabled(itemToSave == nil)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A row's icon button. The whole square reacts, because a bare icon is too small to hit.
private struct RowIconStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: 14))
            .foregroundStyle(.quiet)
            .frame(width: 30, height: 30)
            .background(.primary.opacity(configuration.isPressed ? 0.14 : hovering ? 0.08 : 0), in: .rect(cornerRadius: 8))
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

/// A quiet "Add a …" link with room around its text to click.
struct AddLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.planner)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .padding(.vertical, -5)
    }
}

// MARK: - Rows

/// The two lines every row starts with.
private struct RowTitle: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).fontWeight(.medium)
            Text(detail).font(.callout).foregroundStyle(.quiet)
        }
        .lineLimit(1)
    }
}

private struct DateGoalRow: View {
    let goal: DateGoal
    let today: Day

    var body: some View {
        RowTitle(title: goal.title, detail: goal.target.startOfDay().formatted(date: .long, time: .omitted))
        Spacer(minLength: 0)
        GoalSquares(goal: goal, today: today, anchor: .trailing).frame(width: 170, height: 40)
        Text(goal.status(on: today).label).monospacedDigit().frame(width: 104, alignment: .trailing)
    }
}

private struct NumberGoalRow: View {
    let goal: NumberGoal
    let today: Day

    var body: some View {
        RowTitle(title: goal.title, detail: goal.note(on: today))
        Spacer(minLength: 0)
        Meter(goal.fraction).frame(width: 170)
        Text("\(goal.current.short) of \(goal.target.short) \(goal.unit)")
            .monospacedDigit().lineLimit(1).frame(width: 150, alignment: .trailing)
    }
}

/// All habits of the last half year in one picture. Stronger squares mean more habits done that day.
private struct HabitOverview: View {
    @Environment(\.pageMargin) private var margin
    let habits: [Habit]
    let today: Day

    var body: some View {
        HStack(alignment: .top, spacing: 48) {
            VStack(alignment: .leading, spacing: 2) {
                SectionHeading(title: "Done today")
                Text("\(AppData(habits: habits).completedHabits(on: today)) of \(habits.count)")
                    .font(.system(size: 34)).monospacedDigit()
            }
            .fixedSize()
            VStack(alignment: .trailing, spacing: 8) {
                HabitHeatmap(habits: habits, today: today, weeks: 26, alignment: .trailing).frame(height: 118)
                Text("Last 26 weeks").font(.callout).foregroundStyle(.quiet)
            }
        }
        .padding(.horizontal, margin)
        .padding(.top, 32)
    }
}

private struct HabitRow: View {
    let habit: Habit
    let model: AppModel
    @State private var showHistory = false

    var body: some View {
        HabitToggle(habit: habit, model: model)
        Button("Check-in history of \(habit.title)", systemImage: "calendar") { showHistory = true }
            .buttonStyle(RowIconStyle())
            .help("View or correct check-ins")
            .popover(isPresented: $showHistory) {
                HabitHistory(model: model, habitID: habit.id)
            }
    }
}

private struct MilestoneRow: View {
    let milestone: Milestone
    let today: Day

    var body: some View {
        let days = milestone.elapsed(on: today)
        RowTitle(title: milestone.title, detail: milestone.date.startOfDay().formatted(date: .long, time: .omitted))
        Spacer(minLength: 0)
        Text(days == 0 ? "Today" : GoalStatus.past(days).label).monospacedDigit()
    }
}

// MARK: - Forms

private struct DateGoalForm: View {
    @Binding var goal: DateGoal
    let today: Day

    var body: some View {
        DayField(title: "Goal date", selection: $goal.target, today: today, choices: today.deadlineChoices)
            .onChange(of: goal.target) { goal.start = min(goal.start, goal.target) }
        DayField(title: "Counting from", selection: $goal.start, today: today, limits: Day.earliest...goal.target,
                 choices: [("Today", today), ("1 month ago", today.addingMonths(-1))])
    }
}

private struct NumberGoalDraft {
    var goal: NumberGoal
    var current: String
    var target: String

    init(_ goal: NumberGoal) {
        self.goal = goal
        let format = FloatingPointFormatStyle<Double>.number.precision(.significantDigits(1...17))
        current = goal.current.formatted(format)
        target = goal.target.formatted(format)
    }

    var validated: NumberGoal? {
        guard let current = Double(typed: current), current >= 0,
              let target = Double(typed: target), target > 0 else { return nil }
        var goal = goal
        goal.current = current
        goal.target = target
        return goal
    }
}

private struct NumberGoalForm: View {
    @Binding var draft: NumberGoalDraft
    let today: Day

    var body: some View {
        TextField("Current number", text: $draft.current)
        TextField("Target number", text: $draft.target)
        TextField("Unit (optional)", text: $draft.goal.unit)
        Toggle(
            "Finish by a date",
            isOn: Binding(
                get: { draft.goal.deadline != nil },
                set: { draft.goal.deadline = $0 ? today.adding(30) : nil }))
        if let deadline = Binding($draft.goal.deadline) {
            DayField(title: "Deadline", selection: deadline, today: today, choices: today.deadlineChoices)
        }
    }
}

private struct HabitForm: View {
    @Binding var habit: Habit

    var body: some View {
        LabeledContent("Days done so far", value: habit.doneDays.count.formatted())
    }
}

extension Day {
    fileprivate var deadlineChoices: [(label: String, day: Day)] {
        [("1 week", adding(7)), ("1 month", addingMonths(1)), ("3 months", addingMonths(3))]
    }
}
