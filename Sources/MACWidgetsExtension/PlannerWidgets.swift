import MACWidgetsCore
import SwiftUI
import WidgetKit

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: GoalProvider()) { entry in
            TodaySummary(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Today")
        .description("Your daily check-ins and next deadline.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct TodaySummary: View {
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let data = entry.data {
            let done = data.completedHabits(on: entry.today)
            let count = data.habits.count
            let next = data.deadlines(from: entry.today).first
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 2) {
                    Title(entry.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    Spacer(minLength: 0)
                    if let next {
                        Text(next.title).font(.system(size: 14, weight: .medium)).lineLimit(1)
                        let days = entry.today.days(to: next.date)
                        Figure(text: days == 0 ? "Today" : GoalStatus.upcoming(days).label, size: 26)
                    } else {
                        Text("No upcoming deadlines").font(.system(size: 14, weight: .medium)).lineLimit(2)
                    }
                    if family == .systemSmall {
                        Caption(count > 0 ? "\(done) of \(count) habits done" : "Add a habit").padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if family == .systemMedium {
                    VStack(spacing: 6) {
                        ZStack {
                            Circle().stroke(.primary.opacity(0.12), lineWidth: 5)
                            Circle().trim(from: 0, to: CGFloat(done) / CGFloat(max(count, 1)))
                                .stroke(.planner, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                                .rotationEffect(.degrees(-90)).widgetAccentable()
                            Figure(text: "\(done)/\(count)", size: 24).padding(8)
                        }
                        .frame(width: 74, height: 74)
                        Caption(count > 0 ? "Habits done" : "Add a habit")
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .widgetURL(DeepLink.show(.today).url)
        } else {
            Notice.broken
        }
    }
}

struct WeeklyDeadlinesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "weekly-deadlines", provider: GoalProvider()) { entry in
            WeeklyDeadlines(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Weekly Deadlines")
        .description("Date goals and unfinished number goals due in the next seven days.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

private struct WeeklyDeadlines: View {
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let data = entry.data {
            let deadlines = data.deadlines(from: entry.today, days: 7)
            let limit = family == .systemLarge ? 8 : 3
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Title("Next 7 days")
                    Spacer()
                    if deadlines.count > limit { Caption("+\(deadlines.count - limit) more") }
                }
                if deadlines.isEmpty {
                    Text("No deadlines this week").font(.system(size: 14))
                }
                ForEach(deadlines.prefix(limit)) { deadline in
                    HStack(spacing: 9) {
                        Text(deadline.title).font(.system(size: 14, weight: .medium)).lineLimit(1)
                        Spacer(minLength: 0)
                        Caption(deadline.date == entry.today ? "Today"
                            : deadline.date.startOfDay().formatted(.dateTime.weekday(.abbreviated).day())).fixedSize()
                    }
                    .frame(maxHeight: 34)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .widgetURL(DeepLink.show(.today).url)
        } else {
            Notice.broken
        }
    }
}

struct DaysSinceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "days-since", provider: GoalProvider()) { entry in
            MilestoneSummary(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Days Since")
        .description("Count the days since a milestone.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct MilestoneSummary: View {
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let items = entry.data?.milestones {
            if items.isEmpty {
                Notice(title: "Days since", action: "Add a milestone.", section: .milestones)
            } else {
                HStack(spacing: 18) {
                    ForEach(items.prefix(family == .systemMedium ? 2 : 1)) { milestone in
                        let days = milestone.elapsed(on: entry.today)
                        VStack(alignment: .leading, spacing: 0) {
                            Title(milestone.title)
                            Spacer(minLength: 0)
                            Figure(text: String(days))
                            Caption("\(days == 1 ? "day" : "days") since \(milestone.date.shortDate(seenFrom: entry.today))")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                .widgetURL(DeepLink.show(.milestones).url)
            }
        } else {
            Notice.broken
        }
    }
}
