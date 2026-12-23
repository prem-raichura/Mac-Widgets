import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The floating glass sheet over the whole window, for whatever `AppModel.editor` asks (D-018).
struct ItemSheetHost: ViewModifier {
    let model: AppModel
    let gitHub: GitHubAccount
    @Environment(WeatherService.self) private var weather: WeatherService?
    /// Stays while the sheet leaves, so that it does not turn empty on its way out.
    @State private var shown: ItemEditor?
    @State private var isChanged = false

    func body(content: Content) -> some View {
        let editor = model.editor ?? shown
        content
            .glassSheet(isPresented: Binding(get: { model.editor != nil }, set: { if !$0 { model.closeEditor() } }), title: editor?.title ?? "",
                        takesFocus: false, closesOutside: !isChanged) {
                switch editor {
                case nil: EmptyView()
                case .focusGoal: SheetBody { FocusGoalList(model: model) }
                case .city: SheetBody { CitySheet(model: model, service: weather).id(model.openings) }
                case .disconnectGitHub:
                    ConfirmationContent(question: "The sign-in and the saved counts are removed from this Mac. Your targets stay.", actionTitle: "Disconnect GitHub",
                                        onConfirm: { model.closeEditor(); gitHub.disconnect() }, onCancel: { model.closeEditor() })
                case .privateTotals:
                    ConfirmationContent(question: "GitHub asks for permission to read your profile.",
                                        detail: "The app then learns how many private contributions you made each day, but no repository names and no code.",
                                        actionTitle: "Continue to GitHub", isDestructive: false,
                                        onConfirm: { model.closeEditor(); gitHub.connect(includePrivate: true) }, onCancel: { model.closeEditor() })
                case .themeOptions(let theme): ThemeOptions(model: model, shown: theme).id(model.openings)
                case .lockWidgets: SheetBody { LockWidgets(model: model).id(model.openings) }
                case .unsavedStyle: UnsavedStyle(model: model)
                case .date, .number, .habit, .milestone:
                    if let editor { ItemForm(model: model, editor: editor, isChanged: $isChanged).id(model.openings) }
                }
            }
            .onChange(of: model.editor) { _, new in
                if let new { shown = new }
                isChanged = false
            }
    }
}

/// The fields of one date, number, habit or milestone.
private struct ItemForm: View {
    let model: AppModel
    @Binding var isChanged: Bool
    @State private var draft: ItemDraft
    /// Errors show after the first try to save, and then follow what is typed.
    @State private var hasTried = false
    @State private var month: Day?
    @FocusState private var field: ItemDraft.Field?
    @Environment(\.designAppearance) private var appearance
    @Environment(\.designTextSize) private var textSize

    init(model: AppModel, editor: ItemEditor, isChanged: Binding<Bool>) {
        self.model = model
        _isChanged = isChanged
        _draft = State(initialValue: ItemDraft(editor, data: model.data, today: model.today))
    }

    var body: some View {
        let errors = hasTried ? draft.errors(today: model.today) : [:]
        SheetBody {
            VStack(alignment: .leading, spacing: 14) {
                CrystalField("Title", text: $draft.title, error: errors[.title], prompt: example).focused($field, equals: .title)
                switch draft.editor {
                case .date: dateFields(errors)
                case .number: numberFields(errors)
                case .habit(_, let isNew): if !isNew { checkIns }
                case .milestone:
                    DayEntry(label: "Since", text: $draft.day, error: errors[.day], prompt: "3 Nov", today: draft.openedOn, past: true,
                             limits: Day.earliest...model.today, choices: [("Today", model.today), ("1 week ago", model.today.adding(-7)), ("1 month ago", model.today.addingMonths(-1))])
                        .focused($field, equals: .day)
                case .focusGoal, .city, .disconnectGitHub, .privateTotals, .themeOptions, .lockWidgets, .unsavedStyle: EmptyView()
                }
            }
        } foot: { buttons }
        .onAppear { field = .title }
        .onChange(of: draft.isChanged) { isChanged = draft.isChanged }
    }

    private var example: String {
        switch draft.editor {
        case .date: "Internship interview"
        case .number: "Pages read"
        case .habit: "Read"
        case .milestone: "Started guitar"
        case .focusGoal, .city, .disconnectGitHub, .privateTotals, .themeOptions, .lockWidgets, .unsavedStyle: ""
        }
    }

    @ViewBuilder private func dateFields(_ errors: [ItemDraft.Field: String]) -> some View {
        let today = draft.openedOn
        DayEntry(label: "Date", text: $draft.day, error: errors[.day], prompt: "7 Feb", today: today, past: false,
                 limits: Day.earliest...Day.latest, choices: Self.later(today))
            .focused($field, equals: .day)
        // A new date counts from today.
        if !draft.editor.isNew {
            DayEntry(label: "Counting from", text: $draft.start, error: errors[.start], prompt: "1 Dec", today: today, past: true,
                     limits: Day.earliest...(draft.parsedDay ?? Day.latest), choices: [("Today", today), ("1 month ago", today.addingMonths(-1))])
                .focused($field, equals: .start)
        }
        Toggle("Keep on Today", isOn: $draft.keepsOnToday).toggleStyle(CrystalToggleStyle())
            .help("Today and the \(StudioKind.heatmap.name) widget show this date even when another one is closer")
    }

    @ViewBuilder private func numberFields(_ errors: [ItemDraft.Field: String]) -> some View {
        HStack(alignment: .top, spacing: 10) {
            CrystalField("So far", text: $draft.current, error: errors[.current], prompt: "0").focused($field, equals: .current)
            CrystalField("Target", text: $draft.target, error: errors[.target], prompt: "300").focused($field, equals: .target)
        }
        HStack(alignment: .top, spacing: 10) {
            CrystalField("Unit, if any", text: $draft.unit, prompt: draft.editor.isNew ? "pages" : "").focused($field, equals: .unit)
            CrystalField("Count by", text: $draft.step, error: errors[.step], prompt: "1").focused($field, equals: .step)
        }
        Toggle("Finish by a date", isOn: $draft.hasDeadline).toggleStyle(CrystalToggleStyle())
        if draft.hasDeadline {
            DayEntry(label: "Finish by", text: $draft.deadline, error: errors[.deadline], prompt: "7 Feb", today: draft.openedOn, past: false,
                     limits: Day.earliest...Day.latest, choices: Self.later(model.today))
                .focused($field, equals: .deadline)
        }
    }

    /// Past days can be corrected here. They are saved together with the title.
    private var checkIns: some View {
        VStack(spacing: 8) {
            MonthCalendar(
                month: Binding(get: { month ?? model.today }, set: { month = $0 }), today: model.today,
                limits: Day.earliest...model.today, isFilled: draft.doneDays.contains, filledValue: "Done"
            ) { draft.doneDays.formSymmetricDifference([$0]) }
                .frame(maxWidth: 300 * textSize.rawValue)
            Text("\(draft.doneDays.count) \(draft.doneDays.count == 1 ? "day" : "days") done").designType(.callout)
                .foregroundStyle(Color.token(.textSecondary, in: appearance)).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            if let id = draft.editor.item, !draft.editor.isNew {
                Button("Delete") { model.delete(id) }.crystalButton(.destructive)
            }
            Spacer(minLength: 0)
            Button("Cancel") { model.closeEditor() }.crystalButton(.secondary).keyboardShortcut(.cancelAction)
            Button(draft.editor.isNew ? draft.editor.title : "Save", action: save).crystalButton(.primary).keyboardShortcut(.defaultAction)
        }
    }

    private func save() {
        guard !model.save(draft) else { return }
        hasTried = true
        let errors = draft.errors(today: model.today)
        field = ItemDraft.Field.allCases.first { errors[$0] != nil }
    }

    private static func later(_ today: Day) -> [(label: String, day: Day)] {
        [("1 week", today.adding(7)), ("1 month", today.addingMonths(1)), ("3 months", today.addingMonths(3))]
    }
}

/// A date that can be typed or picked. The line below says how far away it is, which shows a wrong year at once.
struct DayEntry: View {
    let label: String
    @Binding var text: String
    let error: String?
    let prompt: String
    let today: Day
    let past: Bool
    let limits: ClosedRange<Day>
    let choices: [(label: String, day: Day)]
    @State private var picks = false
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let day = Day(typed: text, today: today, past: past)
        VStack(alignment: .leading, spacing: 5) {
            CrystalField(label, text: $text, error: error, prompt: prompt,
                         button: FieldButton(symbol: "calendar", label: "Open calendar for “\(label)”") { picks = true })
                .popover(isPresented: $picks, arrowEdge: .trailing) {
                    DayPicker(selection: Binding(get: { (day ?? today).clamped(to: limits) }, set: { text = $0.typedText(today: today, past: past) }),
                              today: today, limits: limits, choices: choices) { picks = false }
                }
            if error == nil, let day {
                Text(ItemChip.date(day, on: today).spoken).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance))
            }
        }
    }
}

/// Every date and number, to link Focus to one of them. A click chooses and closes.
private struct FocusGoalList: View {
    let model: AppModel
    /// The place in the list, because "No goal" has no id.
    @FocusState private var focused: Int?

    var body: some View {
        let goals: [(id: UUID?, title: String)] = [(nil, "No goal")] + model.data.dateGoals.map { ($0.id, $0.title) } + model.data.numberGoals.map { ($0.id, $0.title) }
        let linked = model.data.focusGoalTitle == nil ? nil : model.data.focusSettings.goal
        VStack(alignment: .leading, spacing: 14) {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(Array(goals.enumerated()), id: \.offset) { index, goal in
                            ChoiceRow(title: goal.title, isChosen: goal.id == linked, isMarked: focused == index) { model.setFocusGoal(goal.id) }
                                .focused($focused, equals: index)
                        }
                    }
                    .padding(5)   // Room for the focus ring.
                }
                .onAppear { focused = goals.firstIndex { $0.id == linked } }
                .onChange(of: focused) { _, new in if let new { scroll.scrollTo(new) } }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 260)
            .fixedSize(horizontal: false, vertical: goals.count < 6)
            HStack {
                Spacer()
                Button("Cancel") { model.closeEditor() }.crystalButton(.secondary).keyboardShortcut(.cancelAction)
            }
        }
    }
}

/// One of several things to choose from in a sheet.
struct ChoiceRow: View {
    let title: String
    let isChosen: Bool
    /// Has the keyboard, or is what the Return key takes.
    let isMarked: Bool
    let choose: () -> Void
    @State private var hovering = false
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: RadiusToken.row.rawValue, style: .continuous)
        Button(action: choose) {
            HStack(spacing: 10) {
                Text(title).designType(.body).lineLimit(1)
                Spacer(minLength: 8)
                if isChosen { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.token(.brandBlue, in: appearance)) }
            }
            .foregroundStyle(Color.token(.textPrimary, in: appearance))
            .frame(minHeight: 18)
            .background(Color.token(.brandBlue, in: appearance).opacity(hovering ? 0.08 : 0))
            .row()
            .focusRing(shape, isShown: isMarked, dark: appearance.dark)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovering = $0 }
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
