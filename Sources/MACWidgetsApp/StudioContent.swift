import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// What a widget is about: a goal, a habit, a name. In the Content panel of Widget Studio.
struct StudioContent: View {
    let model: AppModel
    @Environment(\.designAppearance) private var appearance

    private var draft: StudioDraft { model.style }
    private var kind: StudioKind { draft.kind }
    private var data: AppData { model.data }

    private func setting<Value>(_ path: WritableKeyPath<StudioSettings, Value>) -> Binding<Value> {
        Binding(get: { draft.settings[keyPath: path] }, set: { draft.settings[keyPath: path] = $0 })
    }

    var body: some View {
        switch kind {
        case .goal1, .goal2, .goal3: chooser("Date", data.dateGoals, \.title, automatic: "By their order")
        case .heatmap:
            chooser("Date", data.dateGoals, \.title, automatic: "The first one")
            note("It also leads on Today and in the menu bar.")
        case .study: study
        case .streak, .calendar: chooser("Habit", data.habits, \.title, automatic: "The first one")
        case .habitMap: chooser("Habit", data.habits, \.title, automatic: "All habits")
        case .weekly: weekly
        case .number: chooser("Number", data.numberGoals, \.title, automatic: "The first one")
        case .milestone: chooser("Milestone", data.milestones, \.title, automatic: "The first one")
        case .commits, .contributions:
            line("Sign-in and targets") { Button("Open GitHub") { model.show(.github) }.crystalButton(.secondary, small: true) }
        case .greeting:
            CrystalField("Name", text: Binding(get: { draft.settings.greetingName ?? "" }, set: { draft.settings.greetingName = $0 }), prompt: "Your first name")
            note("Shown after “hi”. It stays on this Mac.")
        case .song, .weather, .moon, .focus, .moods, .today, .list, .deadlines, .year: EmptyView()
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).fixedSize(horizontal: false, vertical: true)
    }

    private func line(_ title: String, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 12) {
            Text(title).designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance)).accessibilityHidden(true)
            Spacer(minLength: 0)
            control()
        }
    }

    /// A chosen item stays chosen when the list is put in another order.
    @ViewBuilder private func chooser<Item: Identifiable>(_ label: String, _ items: [Item], _ title: KeyPath<Item, String>, automatic: String) -> some View where Item.ID == UUID {
        let pin = draft.settings.pin(for: kind)
        if items.isEmpty {
            note("Add a \(label.lowercased()) first. This widget then shows it.")
        } else {
            line(label) {
                let name = items.first { $0.id == pin }?[keyPath: title] ?? automatic
                Menu {
                    Button(automatic) { draft.settings.pin(nil, for: kind) }
                    Divider()
                    ForEach(items) { item in Button(item[keyPath: title]) { draft.settings.pin(item.id, for: kind) } }
                } label: {
                    Text("\(name) \(Image(systemName: "chevron.down"))").lineLimit(1)
                }
                .menuIndicator(.hidden).menuStyle(.button).crystalButton(.secondary, small: true)
                .accessibilityLabel("\(label), \(name)")
            }
        }
    }

    @ViewBuilder private var study: some View {
        chooser("Date", data.dateGoals, \.title, automatic: "The main one")
        HStack(spacing: 5) {
            ForEach(0..<7, id: \.self) { offset in
                WeekdayButton(day: (draft.settings.weekStart.weekday - 1 + offset) % 7 + 1, days: setting(\.study.weekdays))
            }
        }
        Toggle("Count today as well", isOn: setting(\.study.includeToday)).toggleStyle(CrystalToggleStyle())
        Toggle("Show study days on Today", isOn: setting(\.showStudy)).toggleStyle(CrystalToggleStyle())
        note("Only the chosen days count, up to the day before the date.")
    }

    @ViewBuilder private var weekly: some View {
        chooser("Habit", data.habits, \.title, automatic: "The first one")
        if let habit = data.habits.leading(draft.settings.pin(for: kind)).first {
            line("Target a week") {
                CrystalStepper("Target a week", value: Binding(get: { draft.settings.target(for: habit.id) }, set: { draft.settings.setTarget($0, for: habit.id) }), range: 1...7, unit: "days", one: "day")
            }
        }
        line("Week starts") {
            CrystalSegmented("Week starts", selection: setting(\.weekStart), options: StudioSettings.WeekStart.allCases.map { ($0, $0 == .system ? "As on this Mac" : $0.rawValue.capitalized) }).fixedSize()
        }
        Toggle("Show the week on Today", isOn: setting(\.showWeekly)).toggleStyle(CrystalToggleStyle())
    }
}

/// One day of the week, on or off. The last one that is on stays on.
private struct WeekdayButton: View {
    let day: Int
    @Binding var days: Set<Int>
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let isOn = days.contains(day), look = ButtonLook.button(.primary, .normal, in: appearance), name = Calendar.current.weekdaySymbols[day - 1]
        let shape = RoundedRectangle(cornerRadius: RadiusToken.control.rawValue, style: .continuous)
        Button { if !isOn { days.insert(day) } else if days.count > 1 { days.remove(day) } } label: {
            Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day - 1]).designType(.button)
                .foregroundStyle(isOn ? Color(look.text) : Color.token(.textPrimary, in: appearance))
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(isOn ? AnyShapeStyle(LinearGradient(colors: [Color(look.top), Color(look.bottom)], startPoint: .top, endPoint: .bottom))
                                 : AnyShapeStyle(Color.token(.brandBlue, in: appearance).opacity(0.08)), in: shape)
                .focusRing(shape, isShown: focused, dark: appearance.dark)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .focused($focused)
        .focusEffectDisabled()
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
