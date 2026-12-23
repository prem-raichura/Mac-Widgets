import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// One calm sentence with the thing that matters, today's habits, two things to do, and what runs right now (D-019).
struct TodayView: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    @State private var width = AppPage.today.contentWidth
    @Environment(WeatherService.self) private var weather: WeatherService?
    @Environment(FocusController.self) private var focus: FocusController?
    @Environment(\.designAppearance) private var appearance

    static func page(_ model: AppModel) -> TodayPage {
        TodayPage.make(name: model.data.studio.greetingName ?? "", data: model.data, at: model.date)
    }

    /// The day of the clock, which can be a moment ahead of the model's at midnight.
    static func day(_ model: AppModel) -> Day { Day(model.date) }

    static func focusButton(_ model: AppModel) -> String { model.data.focusTimer.phase == .idle ? "Start focus" : "Open Focus" }

    static func openFocus(_ model: AppModel, _ focus: FocusController?) {
        if model.data.focusTimer.phase == .idle { focus?.perform(.toggle) }
        model.show(.focus)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Greeting, chips and lines change with the clock.
            TimelineView(.everyMinute) { _ in sentence(Self.page(model), on: Self.day(model)) }
            // An empty page is one invitation.
            if !Self.page(model).invites { LiveCards(model: model, gitHub: gitHub, songs: songs, width: width).padding(.top, 40).arrives(5) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
    }

    private func sentence(_ page: TodayPage, on day: Day) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PageLineView(line: page.greeting, isLarge: true).arrives(1)
            if !page.notes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(page.notes.enumerated()), id: \.offset) { PageLineView(line: $1) }
                }
                .padding(.top, 14).arrives(2)
            }
            if page.invites { invitation.padding(.top, 14).arrives(2) }
            if !model.data.habits.isEmpty { habits(on: day).padding(.top, 24).arrives(3) }
            actions.padding(.top, 24).arrives(4)
        }
    }

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add a date to count down to, or a habit to keep.").designType(.body).foregroundStyle(Color.token(.textSecondary, in: appearance))
            HStack(spacing: 8) {
                Button("Add date") { model.beginAdding(.dates, from: .firstDate) }.crystalButton(.primary).takesFocusBack(model, as: .firstDate)
                Button("Add habit") { model.beginAdding(.habits, from: .firstHabit) }.crystalButton(.secondary).takesFocusBack(model, as: .firstHabit)
            }
        }
    }

    private func habits(on day: Day) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Today’s habits").designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance)).accessibilityAddTraits(.isHeader)
            FlowLayout(spacing: 8) {
                ForEach(model.data.habits) { habit in
                    HabitChip(habit: habit, isDone: habit.doneDays.contains(day)) { model.toggle(habit.id, shownAsToday: day) }
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            // The invitation has the first button of an empty page.
            Button(Self.focusButton(model)) { Self.openFocus(model, focus) }.crystalButton(Self.page(model).invites ? .secondary : .primary)
                // The invitation is gone once something was added.
                .takesFocusBack(model, as: .add)
            if let words = weather?.weather?.words(at: model.date, for: model.data.weather.place) {
                ChipButton(help: "Open Weather", action: { model.show(.weather) }) { CrystalChip(words, tone: .peach) }
                    .accessibilityLabel("Weather, \(words)")
            }
        }
    }
}

/// A habit of today: hollow until it is done, then full with a tick that draws itself (D-038).
private struct HabitChip: View {
    let habit: Habit
    let isDone: Bool
    let toggle: () -> Void
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let look = ControlLook.chip(isDone ? .accent : .quiet, in: appearance)
        ChipButton(help: isDone ? "Mark not done today" : "Mark done today", action: toggle) {
            HStack(spacing: 5) {
                if isDone { Tick(isDrawn: true).transition(.identity) }
                Text(habit.title).designType(.chip).lineLimit(1)
            }
            .foregroundStyle(Color(look.text))
            .padding(.vertical, 6).padding(.horizontal, 12)
            .background(Capsule().fill(Color.fill(look.fill, dark: appearance.dark)))
            .overlay { if let rim = look.rim { Capsule().strokeBorder(Color(rim), lineWidth: look.rimWidth) } }
        }
        .frame(maxWidth: 260, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .animation(reduceMotion ? .linear(duration: MotionTiming.reducedFade) : .token(.pop, lowPower: appearance.lowPower), value: isDone)
        .accessibilityLabel(habit.title)
        .accessibilityValue(isDone ? "Done" : "Not done")
        .accessibilityAddTraits(.isToggle)
    }
}

/// Makes a chip something to press: room to hit it, a ring for the keyboard and a small sink.
struct ChipButton<Label: View>: View {
    let help: String
    let action: () -> Void
    @ViewBuilder let label: Label
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        Button(action: action) {
            label
                .overlay {
                    if focused {
                        let ring = ButtonLook.focusRing(dark: appearance.dark)
                        Capsule().inset(by: -(ring.offset + ring.width / 2)).stroke(Color(ring.color), lineWidth: ring.width)
                    }
                }
                .frame(minWidth: 28, minHeight: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(Sinking())
        .focused($focused)
        .focusEffectDisabled()
        .help(help)
    }

    private struct Sinking: ButtonStyle {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovering = false

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .brightness(hovering ? -0.03 : 0)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
                .animation(reduceMotion ? nil : .token(.press), value: configuration.isPressed)
                .onHover { hovering = $0 }
        }
    }
}
