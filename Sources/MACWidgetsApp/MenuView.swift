import MACWidgetsCore
import SwiftUI

struct MenuView: View {
    let model: AppModel
    let updates: Updates
    let songs: SongWatcher
    let openEditor: () -> Void
    @State private var contentHeight: CGFloat = 180

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if updates.available != nil {
                UpdateBanner(updates: updates, isCompact: true)
                Divider()
            }
            if songs.song != nil {
                SongLine(songs: songs)
                Divider()
            }
            FocusLine(model: model)
            PetLine(model: model)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let goal = model.data.mainGoal {
                        HStack(alignment: .center, spacing: 20) {
                            GoalFigure(goal: goal, today: model.today, size: 46, shortDate: true).fixedSize()
                            GoalSquares(goal: goal, today: model.today, anchor: .trailing).frame(height: 66)
                                .environment(\.widgetLook, model.data.studio.look(.heatmap, themed: false))
                        }
                        Divider()
                    }
                    if !model.data.habits.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeading(title: "Habits")
                            ForEach(model.data.habits) { HabitToggle(habit: $0, model: model) }
                        }
                    }
                    if !model.data.numberGoals.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeading(title: "Numbers")
                            ForEach(model.data.numberGoals) { NumberControl(goal: $0, model: model) }
                        }
                    }
                    if model.data.habits.isEmpty && model.data.numberGoals.isEmpty {
                        Text("Add habits and number goals to update them from here.").foregroundStyle(.quiet)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(420, contentHeight))
            Divider()
            let vibe = model.data.studio.vibe
            let festivalsOnly = vibe.theme == .none && vibe.festivals
            let theme = vibe.theme == .none ? (festivalsOnly ? vibe.theme(on: model.today) : VibeTheme.snow) : vibe.theme(on: model.today)
            let name = festivalsOnly ? "Festivals" : theme.name
            Group {
                Toggle(isOn: place(.desktop)) { SwitchLabel("\(name) on the desktop", symbol: theme.symbol) }
                Toggle(isOn: place(.wallpaper)) { SwitchLabel("\(name) as wallpaper", symbol: "photo") }
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(isOn: Binding(get: { model.data.runsInBackground },
                                         set: { on in model.update { $0.runsInBackground = on } })) {
                        SwitchLabel("Run in background", symbol: "dock.arrow.down.rectangle")
                    }
                    if model.data.runsInBackground {
                        Text("When you close the window, the app leaves the Dock and stays here.")
                            .font(.callout).foregroundStyle(.quiet).fixedSize(horizontal: false, vertical: true)
                    }
                }
                LoginToggle(fillsWidth: true)
                UpdateSwitches(updates: updates)
            }
            .toggleStyle(.switch).controlSize(.small)
            HStack {
                Button("Open MAC Widgets") {
                    model.show(.today)
                    openEditor()
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(.glass)
        }
        .font(.system(size: 13))
        .padding(18)
        .frame(width: 330)
        .onAppear { model.refreshToday() }
    }

    private func place(_ place: VibeSettings.Place) -> Binding<Bool> {
        Binding(get: { model.data.studio.vibe.shows(place) }, set: { on in model.update { $0.studio.vibe.set(place, shown: on) } })
    }
}

/// Icons of different widths, with all texts starting at the same place.
struct SwitchLabel: View {
    let text: String
    let symbol: String

    init(_ text: String, symbol: String) {
        self.text = text
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).frame(width: 18).accessibilityHidden(true)
            Text(text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HabitToggle: View {
    let habit: Habit
    let model: AppModel

    var body: some View {
        let today = model.today
        let done = habit.doneDays.contains(today)
        let streak = habit.streak(on: today)
        Button {
            model.toggle(habit.id, shownAsToday: today)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17)).foregroundStyle(done ? .planner : .quiet)
                Text(habit.title).lineLimit(1)
                Spacer(minLength: 8)
                Text(streak.days).monospacedDigit().foregroundStyle(.quiet).fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(habit.title)
        .accessibilityValue("\(done ? "Done" : "Pending"), \(streak) day streak")
        .help(done ? "Undo today’s check-in" : "Mark done today")
    }
}

struct NumberControl: View {
    let goal: NumberGoal
    let model: AppModel
    /// The text as typed, while the number is being edited. Each valid number in it is saved at once.
    @State private var draft: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(goal.title).lineLimit(1)
                Spacer(minLength: 6)
                current
                Text("of \(goal.target.short)").foregroundStyle(.quiet).fixedSize()
            }
            HStack(spacing: 6) {
                Button("Subtract one from \(goal.title)", systemImage: "minus") { adjust(-1) }
                    .disabled(goal.current <= 0)
                Meter(goal.fraction)
                Button("Add one to \(goal.title)", systemImage: "plus") { adjust(1) }
            }
            .buttonStyle(StepButtonStyle())
        }
        .monospacedDigit()
        .help(goal.note(on: model.today))
    }

    // A text field only after a click: windows give the keyboard to their first text field,
    // and a stray key would then change the number.
    @ViewBuilder private var current: some View {
        if let draft {
            TextField("Current number", text: Binding(
                get: { draft },
                set: {
                    self.draft = $0
                    model.setCurrent(typed: $0, for: goal.id)
                }))
                .labelsHidden().textFieldStyle(.plain).multilineTextAlignment(.trailing)
                .focused($focused)
                .onAppear { focused = true }
                .onSubmit { self.draft = nil }
                .onChange(of: focused) { if !focused { self.draft = nil } }
                .frame(width: CGFloat(min(max(draft.count, 2), 9)) * 9)
                .modifier(NumberBox())
        } else {
            Button {
                draft = goal.current.formatted(.number.grouping(.never).precision(.significantDigits(1...17)))
            } label: {
                Text(goal.current.short).modifier(NumberBox())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(goal.title), \(goal.current.short). Change")
        }
    }

    private func adjust(_ amount: Double) {
        draft = nil
        model.setCurrent(goal.current + amount, for: goal.id)
    }
}

/// The grey box around a number that can be changed. All of it can be clicked.
private struct NumberBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(minWidth: 18)
            .padding(.horizontal, 5).padding(.vertical, 3)
            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 5))
            .contentShape(Rectangle())
    }
}

private struct StepButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.quiet)
            .frame(width: 22, height: 22)
            .background(.primary.opacity(configuration.isPressed ? 0.14 : 0.06), in: Circle())
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(Circle())
    }
}

// MARK: - Until the panel gets its tiles (stage 8)

/// A line for the menu bar panel.
struct FocusLine: View {
    let model: AppModel
    @Environment(FocusController.self) private var focus: FocusController?

    var body: some View {
        let timer = model.data.focusTimer
        HStack(spacing: 10) {
            Image(systemName: "timer").foregroundStyle(.planner).accessibilityHidden(true)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let shown = timer.settled(at: context.date, settings: model.data.focusSettings)
                Group {
                    if let end = shown.endsAt {
                        Text("\(shown.phase == .rest ? "Rest" : "Focus") \(Text(timerInterval: context.date...max(context.date, end), countsDown: true))")
                    } else if timer.isPaused {
                        Text("Focus paused")
                    } else {
                        Text("Focus, \(model.data.focusSettings.focusMinutes) minutes")
                    }
                }
                .monospacedDigit()
            }
            Spacer(minLength: 0)
            Button { focus?.perform(.toggle) } label: {
                Image(systemName: timer.phase != .idle && !timer.isPaused ? "pause.fill" : "play.fill").frame(width: 28, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(timer.phase == .idle ? "Start focus" : timer.isPaused ? "Go on" : "Pause")
            if timer.phase != .idle {
                Button { focus?.perform(.stop) } label: { Image(systemName: "stop.fill").frame(width: 28, height: 26).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("Stop focus")
            }
        }
    }
}

/// The menu bar panel's line for Nimbus: hide it for an hour, or bring it back.
struct PetLine: View {
    let model: AppModel

    var body: some View {
        let pet = model.data.pet
        if pet.roams {
            if let until = pet.hiddenUntil, until > .now {
                Button("Show \(pet.name)", systemImage: "cloud") { model.showPet() }.buttonStyle(.borderless)
            } else {
                Button("Hide \(pet.name) for 1 hour", systemImage: "cloud") { model.hidePet(for: 3600) }.buttonStyle(.borderless)
            }
        }
    }
}

/// The goal's name, its days as one large number, and its date.
struct GoalFigure: View {
    let goal: DateGoal
    let today: Day
    let size: CGFloat
    var shortDate = false

    private var caption: String {
        let style = Date.FormatStyle.dateTime.day().month(.wide)
        let date = shortDate ? goal.target.shortDate(seenFrom: today)
            : goal.target.startOfDay().formatted(goal.target.year == today.year ? style : style.year())
        return switch goal.status(on: today) {
        case .upcoming: "\(goal.status(on: today).unit), until \(date)"
        case .past: "\(goal.status(on: today).unit), on \(date)"
        case .today: date
        }
    }

    var body: some View {
        let status = goal.status(on: today)
        VStack(alignment: .leading, spacing: 0) {
            Text(goal.title).font(.system(size: 16, weight: .medium)).foregroundStyle(.quiet)
                .lineLimit(1).frame(maxWidth: 260, alignment: .leading)
            Text(status.count.map { $0.formatted(.number.grouping(.never)) } ?? status.unit)
                .font(.system(size: size)).monospacedDigit().tracking(-size * 0.035)
                .padding(.vertical, -size * 0.06)
            Text(caption).font(.system(size: 14)).foregroundStyle(.quiet)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(goal.title), \(status.label)")
    }
}

/// One square per day of a goal, with the scale when a square stands for more.
struct GoalSquares: View {
    let goal: DateGoal
    let today: Day
    var anchor = UnitPoint.center

    var body: some View {
        let grid = GoalDayGrid(goal: goal, today: today)
        GoalHeatmap(grid: grid, anchor: anchor)
            .help(grid.daysPerCell == 1 ? "Filled days have passed. Today is outlined."
                : "Each square is \(grid.daysPerCell) days. Filled squares have passed.")
    }
}
