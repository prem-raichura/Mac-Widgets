import MACWidgetsCore
import SwiftUI
import WidgetKit

struct HabitWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "habit", provider: GoalProvider()) { entry in
            HabitView(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Habit streak")
        .description("Click a habit to mark it done today.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct HabitView: View {
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let habits = entry.data?.habits {
            if let first = habits.first {
                if family == .systemSmall {
                    HabitCard(habit: first, today: entry.today)
                        .widgetURL(DeepLink.markHabitDone(first.id).url)
                } else {
                    VStack(spacing: 0) {
                        ForEach(habits.prefix(3)) { habit in
                            Link(destination: DeepLink.markHabitDone(habit.id).url) {
                                HabitLine(habit: habit, today: entry.today)
                            }
                            .frame(maxHeight: 46)
                        }
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                }
            } else {
                Notice(title: "No habits yet", action: "Click to add one.", section: .habits)
            }
        } else {
            Notice.broken
        }
    }
}

private struct HabitCard: View {
    let habit: Habit
    let today: Day

    var body: some View {
        let streak = habit.streak(on: today)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Title(habit.title)
                Spacer(minLength: 4)
                DoneMark(isDone: habit.doneDays.contains(today))
            }
            Spacer(minLength: 0)
            Figure(text: "\(streak)")
            Caption("day streak")
            DayCells(habit: habit, today: today).padding(.top, 8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(habit.spokenSummary(on: today))
    }
}

private struct HabitLine: View {
    let habit: Habit
    let today: Day

    var body: some View {
        HStack(spacing: 10) {
            DoneMark(isDone: habit.doneDays.contains(today))
            Text(habit.title).font(.system(size: 14, weight: .medium)).lineLimit(1)
            Spacer(minLength: 0)
            DayCells(habit: habit, today: today).frame(width: 130)
            Figure(text: "\(habit.streak(on: today))", size: 24).frame(width: 36, alignment: .trailing)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(habit.spokenSummary(on: today))
    }
}

private struct DoneMark: View {
    let isDone: Bool

    var body: some View {
        Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 16))
            .foregroundStyle(isDone ? .planner : .quiet)
            .widgetAccentable()
    }
}

/// The last 14 days, oldest first, filled when the habit was done.
private struct DayCells: View {
    let habit: Habit
    let today: Day

    var body: some View {
        HStack(spacing: 2) {
            ForEach((0..<14).reversed(), id: \.self) { offset in
                let done = habit.doneDays.contains(today.adding(-offset))
                RoundedRectangle(cornerRadius: 1.8)
                    .fill(done ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.12)))
                    .aspectRatio(1, contentMode: .fit)
            }
        }
        .widgetAccentable()
    }
}

extension Habit {
    fileprivate func spokenSummary(on today: Day) -> String {
        "\(title), \(streak(on: today)) day streak, \(doneDays.contains(today) ? "done today" : "not done today")"
    }
}
