import MACWidgetsCore
import SwiftUI
import WidgetKit

/// Today and this week next to the two goals.
struct GitHubCommitsCard: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let data = entry.data {
            if let activity = entry.github {
                let progress = activity.progress(data.studio.github, on: entry.today,
                                                 firstWeekday: data.studio.weekStart.weekday)
                HStack(spacing: 22) {
                    VStack(alignment: .leading, spacing: 0) {
                        Title(data.studio.github.measure == .commits ? "GitHub commits" : "GitHub activity")
                        Spacer(minLength: 2)
                        Figure(text: progress.today.formatted(), size: 46)
                        Caption("of \(progress.goal.daily) today")
                        Meter(progress.todayFraction).padding(.vertical, 8)
                        Caption(activity.status(at: entry.date) ?? "\(progress.week.formatted()) of \(progress.goal.weekly) this week")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if family == .systemMedium {
                        WeekBars(progress: progress, today: entry.today).frame(width: 166)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label(progress, activity))
                .widgetURL(DeepLink.vibe(.github).url)
            } else {
                Notice(title: "GitHub commits", action: "Connect GitHub to see your commits.", link: .vibe(.github))
            }
        } else { Notice.broken }
    }

    private func label(_ progress: GitHubProgress, _ activity: GitHubActivity) -> String {
        let goal = progress.goal
        let status = activity.status(at: entry.date).map { " \($0)." } ?? ""
        return "GitHub \(goal.measure.rawValue): \(progress.today) of \(goal.daily) today, "
            + "\(progress.week) of \(goal.weekly) this week.\(status)"
    }
}

/// One bar a day from the same base line. Days that reached the goal are in the full colour, and a thin
/// line marks the goal.
private struct WeekBars: View {
    let progress: GitHubProgress
    let today: Day

    var body: some View {
        let goal = progress.goal.daily
        let highest = max(goal, progress.bars.compactMap(\.self).max() ?? 0)
        VStack(spacing: 6) {
            GeometryReader { area in
                let unit = area.size.height / Double(highest)
                ZStack(alignment: .bottom) {
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(progress.bars.indices, id: \.self) { index in
                            bar(progress.bars[index], unit: unit).frame(maxWidth: .infinity)
                        }
                    }
                    Rectangle().fill(.primary.opacity(0.3)).frame(height: 1).offset(y: -Double(goal) * unit)
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
            HStack(spacing: 0) {
                ForEach(progress.days, id: \.self) { day in
                    Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day.weekday - 1])
                        .cardFont(10, emphasis: day == today, for: .number)
                        .foregroundStyle(day == today ? AnyShapeStyle(.primary) : AnyShapeStyle(.quiet))
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    @ViewBuilder private func bar(_ count: Int?, unit: Double) -> some View {
        if let count {
            UnevenRoundedRectangle(topLeadingRadius: count > 0 ? 4 : 1, topTrailingRadius: count > 0 ? 4 : 1)
                .fill(count > 0 ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.2)))
                .opacity(count == 0 || count >= progress.goal.daily ? 1 : 0.5)
                .frame(width: 13, height: max(2, Double(count) * unit))
                .widgetAccentable()
        } else {
            Color.clear.frame(width: 13, height: 2)
        }
    }
}

/// The same days and shades as the graph on a GitHub profile.
struct GitHubContributionsCard: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let activity = entry.github {
            let status = activity.status(at: entry.date)
            Group {
                switch family {
                case .systemSmall:
                    VStack(alignment: .leading, spacing: 7) {
                        Title(status ?? "GitHub")
                        grid(activity, weeks: 8)
                    }
                case .systemMedium:
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Title("GitHub contributions")
                            Spacer()
                            Caption(status ?? "\(activity.total.formatted()) in a year")
                        }
                        grid(activity, weeks: 20)
                    }
                default: year(activity, status)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(activity.total.formatted()) GitHub \(activity.total == 1 ? "contribution" : "contributions") in the last year."
                + (status.map { " \($0)." } ?? ""))
            .accessibilityAddTraits(.isImage)
            .widgetURL(DeepLink.vibe(.github).url)
        } else {
            Notice(title: "GitHub contributions", action: "Connect GitHub to see your year.", link: .vibe(.github))
        }
    }

    private func cells(_ activity: GitHubActivity, weeks: Int) -> [[HabitGrid.Cell]] {
        let levels = Dictionary(activity.days.map { ($0.day, $0.level) }, uniquingKeysWith: max)
        let firstWeekday = entry.data?.studio.weekStart.weekday ?? Calendar.current.firstWeekday
        return HabitGrid(today: entry.today, weeks: weeks, firstWeekday: firstWeekday) { Double(levels[$0] ?? 0) / 4 }.weeks
    }

    private func grid(_ activity: GitHubActivity, weeks: Int) -> some View {
        ActivityGrid(weeks: cells(activity, weeks: weeks), today: entry.today, alignment: .topLeading)
    }

    /// 52 weeks would be too small side by side, so the older half is above the newer one.
    private func year(_ activity: GitHubActivity, _ status: String?) -> some View {
        let weeks = cells(activity, weeks: 52)
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Title("GitHub contributions")
                Spacer()
                if let status { Caption(status) }
            }
            Spacer(minLength: 4)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Figure(text: activity.total.formatted(), size: 40)
                Caption("in the last year")
            }
            Spacer(minLength: 4)
            half(Array(weeks.prefix(26)))
            Spacer(minLength: 4)
            half(Array(weeks.suffix(26)))
        }
    }

    private func half(_ weeks: [[HabitGrid.Cell]]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ActivityGrid(weeks: weeks, today: entry.today, alignment: .topLeading).frame(height: 84)
            HStack {
                Caption(month(weeks.first?.first?.day))
                Spacer()
                Caption(month(min(entry.today, weeks.last?.last?.day ?? entry.today)))
            }
        }
    }

    private func month(_ day: Day?) -> String {
        day?.startOfDay().formatted(.dateTime.month(.abbreviated).year()) ?? ""
    }
}
