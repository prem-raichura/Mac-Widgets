import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Things to do every day, with the last seven days to tick.
struct HabitsPage: View {
    let model: AppModel

    var body: some View {
        if model.data.habits.isEmpty {
            EmptyLine(text: "No habits yet.", model: model, section: .habits)
        } else {
            let today = model.today
            ProgressList(model: model, items: model.data.habits, title: \.title, detail: { _ in nil },
                         spoken: { "\($0.title), \($0.doneDays.contains(today) ? "done today" : "not done today"), \(ItemChip.streak($0, on: today).spoken)" }) { habit in
                WeekDots(habit: habit, today: today) { model.toggle(habit.id, on: $0) }
            } trailing: { habit, _ in
                HStack(spacing: 10) {
                    let chip = ItemChip.streak(habit, on: today)
                    CrystalChip(chip.text, tone: chip.tone).accessibilityHidden(true)
                    MarkButton(isDone: habit.doneDays.contains(today), title: habit.title) { model.toggle(habit.id, shownAsToday: today) }
                }
            }
        }
    }
}

/// Seven dots, oldest first, today with a ring. A click ticks or unticks that day.
private struct WeekDots: View {
    let habit: Habit
    let today: Day
    let toggle: (Day) -> Void
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        HStack(spacing: 0) {
            ForEach(habit.lastWeek(on: today), id: \.day) { day, done in
                Dot(isDone: done, isToday: day == today) { toggle(day) }
                    .help("\(day == today ? "Today" : day.short(today: today)), \(done ? "done" : "not done")")
                    .accessibilityLabel("\(habit.title), \(day == today ? "today" : day.short(today: today))")
                    .accessibilityValue(done ? "Done" : "Not done")
            }
        }
        .padding(.leading, -9)   // The first dot starts under the title, not its room to click.
        .padding(.vertical, -3)
    }
}

private struct Dot: View {
    let isDone: Bool
    let isToday: Bool
    let toggle: () -> Void
    @State private var hovering = false
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    var body: some View {
        let blue = Color.token(.brandBlue, in: appearance), grey = Color.token(.textSecondary, in: appearance)
        // Pale or full. Hollow or full for those who need more than the colour.
        let isHollow = !isDone && (withoutColour || appearance.increaseContrast || appearance.highContrastGlass)
        Button(action: toggle) {
            Circle().fill(isDone ? blue : hovering ? blue.opacity(0.4) : isHollow ? .clear : grey.opacity(0.28))
                .overlay { if isHollow { Circle().strokeBorder(grey, lineWidth: 1.5) } }
                .frame(width: 10, height: 10)
                .overlay { if isToday { Circle().inset(by: -2.5).stroke(blue, lineWidth: 1) } }
                .overlay { if focused { Circle().inset(by: -6).stroke(Color(ButtonLook.focusRing(dark: appearance.dark).color), lineWidth: 3) } }
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focused)
        .focusEffectDisabled()
        .onHover { hovering = $0 }
    }
}

/// "Mark" until the habit is done today, then "Done" with a tick that draws itself (D-038).
private struct MarkButton: View {
    let isDone: Bool
    let title: String
    let toggle: () -> Void
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: toggle) {
            ZStack {
                // Both words, so that the button keeps its width.
                HStack(spacing: 4) { Tick(isDrawn: isDone); Text("Done") }.opacity(isDone ? 1 : 0)
                Text("Mark").opacity(isDone ? 0 : 1)
            }
        }
        .crystalButton(isDone ? .primary : .secondary, small: true)
        // It springs full (D-038).
        .phaseAnimator([1, 0.82], trigger: isDone) { button, scale in
            button.scaleEffect(reduceMotion ? 1 : scale)
        } animation: { $0 == 1 ? .token(.pop, lowPower: appearance.lowPower) : .linear(duration: 0.04) }
        .accessibilityLabel(isDone ? "\(title), done today" : "Mark \(title) done today")
        .help(isDone ? "Mark not done today" : "Mark done today")
    }
}

/// A tick that is drawn in 0.3 seconds. With Reduce Motion it is there at once.
struct Tick: View {
    let isDrawn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TickShape().trim(from: 0, to: isDrawn ? 1 : 0)
            .stroke(style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .frame(width: 11, height: 11)
            .animation(reduceMotion || !isDrawn ? nil : .easeOut(duration: 0.3), value: isDrawn)
            .accessibilityHidden(true)
    }
}

private struct TickShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.minY + rect.height * 0.54))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.minY + rect.height * 0.80))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.90, y: rect.minY + rect.height * 0.22))
        }
    }
}
