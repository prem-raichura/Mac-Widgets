import MACWidgetsCore
import SwiftUI
import WidgetKit

struct HabitHeatmapWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "habit-heatmap", provider: GoalProvider()) { entry in
            HeatmapView(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Habit Heatmap")
        .description("Each square is a day. Stronger squares show more habits completed.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct HeatmapView: View {
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let habits = entry.data?.habits {
            if habits.isEmpty {
                Notice(title: "Habit Heatmap", action: "Add your first habit.", section: .habits)
            } else if family == .systemLarge {
                VStack(spacing: 14) {
                    ForEach(habits.prefix(3)) { habit in
                        VStack(spacing: 5) {
                            HStack {
                                Title(habit.title)
                                Spacer()
                                Caption("\(habit.streak(on: entry.today)) day streak")
                            }
                            HabitHeatmap(habits: [habit], today: entry.today,
                                         weeks: habits.count >= 3 ? 26 : 16, alignment: .leading)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .widgetURL(DeepLink.show(.habits).url)
            } else {
                HabitHeatmap(habits: habits, today: entry.today, weeks: family == .systemSmall ? 7 : 16)
                    .widgetURL(DeepLink.show(.habits).url)
            }
        } else {
            Notice.broken
        }
    }
}

struct HabitCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "habit-calendar", provider: GoalProvider()) { entry in
            HabitCalendarView(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Habit Calendar")
        .description("See this month’s check-ins for your first habit.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct HabitCalendarView: View {
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let habits = entry.data?.habits {
            if let habit = habits.first {
                let month = MonthGrid(on: entry.today)
                let total = month.days.count { habit.doneDays.contains($0) }
                let large = family == .systemLarge
                let layout = large ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    VStack(alignment: .leading, spacing: 3) {
                        Title(habit.title)
                        if !large { Spacer(minLength: 0) }
                        Figure(text: "\(total)", size: large ? 34 : 50)
                        Caption("\(total == 1 ? "day" : "days") in \(entry.date.formatted(.dateTime.month(.wide)))")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(spacing: 2) {
                        HStack(spacing: 0) {
                            ForEach(0..<7, id: \.self) { index in
                                Text(month.weekdayLabels[index]).foregroundStyle(.quiet)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        ForEach(0..<((month.leadingSpaces + month.days.count + 6) / 7), id: \.self) { row in
                            HStack(spacing: 0) {
                                ForEach(0..<7, id: \.self) { column in
                                    let index = row * 7 + column - month.leadingSpaces
                                    Group {
                                        if month.days.indices.contains(index) {
                                            dayCell(month.days[index], habit: habit, size: large ? 28 : 14)
                                        } else {
                                            Color.clear.frame(height: 1)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                        }
                    }
                    .font(.system(size: large ? 13 : 10, weight: .medium))
                    .frame(width: large ? nil : 184)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(habit.title), \(total) days done this month")
                .widgetURL(DeepLink.show(.habits).url)
            } else {
                Notice(title: "Habit Calendar", action: "Add your first habit.", section: .habits)
            }
        } else {
            Notice.broken
        }
    }

    private func dayCell(_ day: Day, habit: Habit, size: CGFloat) -> some View {
        let done = habit.doneDays.contains(day)
        return Text(String(day.day))
            .foregroundStyle(done ? Color.white : Color.primary)
            .frame(width: size, height: size)
            .background(done ? Color.plannerFill : .clear, in: Circle())
            .overlay {
                if day == entry.today {
                    Circle().strokeBorder(.planner, lineWidth: 1)
                }
            }
            .opacity(day > entry.today ? 0.32 : 1)
    }
}
