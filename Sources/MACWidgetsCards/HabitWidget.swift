import MACWidgetsCore
import SwiftUI
import WidgetKit

struct HabitView: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let habits = entry.data?.selectedHabits(for: .streak) {
            if let first = habits.first {
                if family == .systemSmall {
                    HabitCard(habit: first, today: entry.today)
                        .widgetURL(DeepLink.markHabitDone(first.id).url)
                } else {
                    VStack(spacing: 0) {
                        ForEach(habits.prefix(3)) { habit in
                            Link(destination: DeepLink.markHabitDone(habit.id).url) {
                                HabitLine(habit: habit, today: entry.today).foregroundStyle(.ink)
                            }
                            .buttonStyle(.plain)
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
            CardChip(text: "day streak", size: 11, padding: CGSize(width: 8, height: 2))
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
            Text(habit.title).cardFont(14, emphasis: true).lineLimit(1)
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
            .cardFont(16)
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
        "\(title), \(ItemChip.streak(self, on: today).spoken), \(doneDays.contains(today) ? "done today" : "not done today")"
    }
}
