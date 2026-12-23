import MACWidgetsCore
import SwiftUI
import WidgetKit

struct StudyDaysCard: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let data = entry.data {
            if let goal = data.studyGoal {
                let plan = data.studio.study
                let left = plan.remaining(for: goal, on: entry.today)
                let status = goal.status(on: entry.today)
                let label = goal.target <= entry.today ? status.label : "\(left) study \(left == 1 ? "day" : "days")"
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 0) {
                        Title(goal.title, for: .words)
                        Spacer(minLength: 4)
                        if goal.target > entry.today {
                            Figure(text: "\(left)", size: 44)
                            Caption(left == 1 ? "study day left" : "study days left")
                        } else {
                            Figure(text: label, size: 28)
                        }
                        Caption(goal.target.shortDate(seenFrom: entry.today)).padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if family == .systemMedium {
                        let first = data.studio.weekStart.weekday
                        VStack(alignment: .leading, spacing: 10) {
                            Title("Study days")
                            WeekStrip(days: (0..<7).map { (first - 1 + $0) % 7 + 1 },
                                      selected: plan.weekdays, current: entry.today.weekday)
                            // Nothing is counted once the date has come.
                            if goal.target > entry.today { Caption(goal.start > entry.today ? "Counts from \(goal.start.shortDate(seenFrom: entry.today))" : plan.includeToday ? "Counts from today" : "Counts from tomorrow") }
                        }.frame(width: 160)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(goal.title), \(label), \(goal.target.shortDate(seenFrom: entry.today))")
                .widgetURL(DeepLink.show(.dates).url)
            } else {
                Notice(title: "No dates yet", action: "Click to add one.", section: .dates)
            }
        } else { Notice.broken }
    }
}

struct WeeklyTargetCard: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let data = entry.data {
            if let habit = data.selectedHabits(for: .weekly).first {
                let week = data.week(for: habit, on: entry.today)
                let done = habit.doneDays.contains(entry.today)
                let completed = Set(week.days.filter { $0 <= entry.today && habit.doneDays.contains($0) }.map(\.weekday))
                let summary = week.remaining == 0 ? "Target met" : "\(week.remaining) more this week"
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        Title(habit.title, for: .words)
                        Spacer(minLength: 0)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Figure(text: "\(week.completed)", size: 38)
                            Caption("of \(week.target) \(week.target == 1 ? "day" : "days")")
                        }
                        if family == .systemSmall {
                            WeekStrip(days: week.days.map(\.weekday), selected: completed, current: entry.today.weekday)
                        }
                        Caption(summary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if family == .systemMedium {
                        VStack(alignment: .leading, spacing: 12) {
                            Title(done ? "Done today" : "Click to mark done")
                            WeekStrip(days: week.days.map(\.weekday), selected: completed, current: entry.today.weekday)
                            Meter(week.fraction)
                        }.frame(width: 154)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(habit.title), \(week.completed) of \(week.target) \(week.target == 1 ? "day" : "days"), \(done ? "done today" : "click to mark done")")
                .widgetURL(DeepLink.markHabitDone(habit.id).url)
            } else {
                Notice(title: "No habits yet", action: "Click to add one.", section: .habits)
            }
        } else { Notice.broken }
    }
}

private struct WeekStrip: View {
    let days: [Int]
    let selected: Set<Int>
    let current: Int
    var body: some View {
        let symbols = Calendar.current.veryShortStandaloneWeekdaySymbols
        HStack(spacing: 3) {
            ForEach(days, id: \.self) { day in
                VStack(spacing: 4) {
                    Text(symbols[day - 1]).cardFont(10, emphasis: day == current)
                    Circle().fill(selected.contains(day) ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.16)))
                        .frame(width: 9, height: 9)
                        .overlay {
                            if day == current { Circle().strokeBorder(.planner, lineWidth: 1.3).padding(-2) }
                        }
                        .widgetAccentable()
                }.frame(maxWidth: .infinity)
            }
        }
    }
}
