import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import WidgetKit

@MainActor
private func configuration(_ kind: StudioKind, _ summary: String) -> some WidgetConfiguration {
    StaticConfiguration(kind: kind.rawValue, provider: GoalProvider(kind: kind)) { entry in
        DesktopCard(kind: kind, entry: entry)
    }
    .configurationDisplayName(kind.name)
    .description(summary)
    .supportedFamilies(kind.sizes)
}

private struct DesktopCard: View {
    let kind: StudioKind
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        WidgetCard(kind: kind, entry: entry, family: family)
    }
}

struct FirstGoalWidget: Widget {
    var body: some WidgetConfiguration { configuration(.goal1, "Counts down to your first date, or one chosen on the Widgets page.") }
}

struct SecondGoalWidget: Widget {
    var body: some WidgetConfiguration { configuration(.goal2, "Counts down to your second date, or one chosen on the Widgets page.") }
}

struct ThirdGoalWidget: Widget {
    var body: some WidgetConfiguration { configuration(.goal3, "Counts down to your third date, or one chosen on the Widgets page.") }
}

struct GoalHeatmapWidget: Widget {
    var body: some WidgetConfiguration { configuration(.heatmap, "See the days from the start to your date. Today is outlined.") }
}

struct HabitHeatmapWidget: Widget {
    var body: some WidgetConfiguration { configuration(.habitMap, "See the recent activity of one or all of your habits.") }
}

struct GreetingWidget: Widget {
    var body: some WidgetConfiguration { configuration(.greeting, "Says hi with the day, the time, the weather and your next date.") }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration { configuration(.today, "Today’s habits and your next date.") }
}

struct NumberWidget: Widget {
    var body: some WidgetConfiguration { configuration(.number, "Progress to a number and the pace you need.") }
}

struct HabitCalendarWidget: Widget {
    var body: some WidgetConfiguration { configuration(.calendar, "See which days this month you did your chosen habit.") }
}

struct HabitWidget: Widget {
    var body: some WidgetConfiguration { configuration(.streak, "Click a habit to mark it done today.") }
}

struct YearWidget: Widget {
    var body: some WidgetConfiguration { configuration(.year, "See how much of the year and the month has passed.") }
}

struct GoalListWidget: Widget {
    var body: some WidgetConfiguration { configuration(.list, "Your dates, nearest first.") }
}

struct WeeklyDeadlinesWidget: Widget {
    var body: some WidgetConfiguration { configuration(.deadlines, "Dates and numbers that are due in the next 7 days.") }
}

struct DaysSinceWidget: Widget {
    var body: some WidgetConfiguration { configuration(.milestone, "Count the days since a milestone.") }
}

struct StudyDaysWidget: Widget {
    var body: some WidgetConfiguration { configuration(.study, "Count your chosen study days before a date.") }
}

struct WeeklyTargetWidget: Widget {
    var body: some WidgetConfiguration { configuration(.weekly, "Track a habit’s weekly target. Click to mark it done today.") }
}

struct GitHubCommitsWidget: Widget {
    var body: some WidgetConfiguration { configuration(.commits, "Your commits today and this week, next to your targets.") }
}

struct GitHubContributionsWidget: Widget {
    var body: some WidgetConfiguration { configuration(.contributions, "Your GitHub contributions, as on your profile.") }
}

struct NowPlayingWidget: Widget {
    var body: some WidgetConfiguration { configuration(.song, "What is playing in any app, with buttons for it.") }
}

struct WeatherWidget: Widget {
    var body: some WidgetConfiguration { configuration(.weather, "The weather of your city, now and in the next hours.") }
}

struct MoonWidget: Widget {
    var body: some WidgetConfiguration { configuration(.moon, "The phase of the moon and the next new or full moon.") }
}

struct FocusWidget: Widget {
    var body: some WidgetConfiguration { configuration(.focus, "Focus sessions with breaks, started from the desktop.") }
}

struct MoodsWidget: Widget {
    var body: some WidgetConfiguration { configuration(.moods, "One coloured square per day for how it felt. Set today’s mood with one click.") }
}

