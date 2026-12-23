import MACWidgetsCore
import SwiftUI
import WidgetKit

struct HeatmapView: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let habits = entry.data?.selectedHabits(for: .habitMap) {
            if habits.isEmpty {
                Notice(title: "No habits yet", action: "Click to add one.", section: .habits)
            } else if family == .systemLarge {
                VStack(spacing: 14) {
                    ForEach(habits.prefix(3)) { habit in
                        VStack(spacing: 5) {
                            HStack {
                                Title(habit.title, for: .words)
                                Spacer()
                                Caption(ItemChip.streak(habit, on: entry.today).text)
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

struct HabitCalendarView: View {
    @Environment(\.widgetLook) private var look
    @Environment(\.colorScheme) private var scheme
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let habits = entry.data?.selectedHabits(for: .calendar) {
            if let habit = habits.first {
                let month = MonthGrid(on: entry.today)
                let total = month.days.count { habit.doneDays.contains($0) }
                let large = family == .systemLarge
                let layout = large ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    VStack(alignment: .leading, spacing: 3) {
                        Title(habit.title, for: .words)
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
                    .cardFont(large ? 13 : 10, emphasis: true, for: .number)
                    .frame(width: large ? nil : 184)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(habit.title), \(total) \(total == 1 ? "day" : "days") done this month")
                .accessibilityAddTraits(.isImage)
                .widgetURL(DeepLink.show(.habits).url)
            } else {
                Notice(title: "No habits yet", action: "Click to add one.", section: .habits)
            }
        } else {
            Notice.broken
        }
    }

    private func dayCell(_ day: Day, habit: Habit, size: CGFloat) -> some View {
        let done = habit.doneDays.contains(day), dark = scheme == .dark
        // The accent is light on dark cards, so what stands on it is dark there.
        let ink = dark ? Color.black.opacity(0.85) : .white
        return Text(String(day.day))
            .foregroundStyle(done ? ink : Color.primary)
            .frame(width: size, height: size)
            .background(done ? look.accent.color(dark: dark) : .clear, in: Circle())
            .overlay {
                if day == entry.today {
                    Circle().strokeBorder(done ? AnyShapeStyle(ink) : AnyShapeStyle(.planner), lineWidth: 1)
                }
            }
            .opacity(day > entry.today ? 0.32 : 1)
    }
}
