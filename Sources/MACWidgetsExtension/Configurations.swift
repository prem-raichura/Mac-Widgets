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
    var body: some WidgetConfiguration { configuration(.goal1, "A countdown for your first slot in Widget Studio.") }
}

struct SecondGoalWidget: Widget {
    var body: some WidgetConfiguration { configuration(.goal2, "A countdown for your second slot in Widget Studio.") }
}

struct ThirdGoalWidget: Widget {
    var body: some WidgetConfiguration { configuration(.goal3, "A countdown for your third slot in Widget Studio.") }
}

struct GoalHeatmapWidget: Widget {
    var body: some WidgetConfiguration { configuration(.heatmap, "See the days from start to deadline. Today is outlined.") }
}

struct HabitHeatmapWidget: Widget {
    var body: some WidgetConfiguration { configuration(.habitMap, "See the recent activity of one or all of your habits.") }
}

struct GreetingWidget: Widget {
    var body: some WidgetConfiguration { configuration(.greeting, "Says hi with the date, the time, the weather and your next goal.") }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration { configuration(.today, "Your daily check-ins and next deadline.") }
}

struct NumberWidget: Widget {
    var body: some WidgetConfiguration { configuration(.number, "Progress to a number and the pace you need.") }
}

struct HabitCalendarWidget: Widget {
    var body: some WidgetConfiguration { configuration(.calendar, "See a month of check-ins for your chosen habit.") }
}

struct HabitWidget: Widget {
    var body: some WidgetConfiguration { configuration(.streak, "Click a habit to mark it done today.") }
}

struct YearWidget: Widget {
    var body: some WidgetConfiguration { configuration(.year, "See how much of the year and month have passed.") }
}

struct GoalListWidget: Widget {
    var body: some WidgetConfiguration { configuration(.list, "Your next goals, nearest first.") }
}

struct WeeklyDeadlinesWidget: Widget {
    var body: some WidgetConfiguration { configuration(.deadlines, "Deadlines for the next seven days.") }
}

struct DaysSinceWidget: Widget {
    var body: some WidgetConfiguration { configuration(.milestone, "Count the days since a milestone.") }
}

struct StudyDaysWidget: Widget {
    var body: some WidgetConfiguration { configuration(.study, "Count your chosen study days before a deadline.") }
}

struct WeeklyTargetWidget: Widget {
    var body: some WidgetConfiguration { configuration(.weekly, "Track a weekly habit goal. Click to check in today.") }
}

struct GitHubCommitsWidget: Widget {
    var body: some WidgetConfiguration { configuration(.commits, "Your commits today and this week, next to your goals.") }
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
    var body: some WidgetConfiguration { configuration(.moon, "The phase of the moon and the next full moon.") }
}

struct FocusWidget: Widget {
    var body: some WidgetConfiguration { configuration(.focus, "A focus timer with rests, started from the desktop.") }
}

struct MoodsWidget: Widget {
    var body: some WidgetConfiguration { configuration(.moods, "One coloured square per day for how it felt. Set today's mood with one click.") }
}

