import MACWidgetsCore
import SwiftUI
import WidgetKit

struct YearWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "year", provider: GoalProvider()) { entry in
            YearView(today: entry.today).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Year and month")
        .description("How much of the year and month is gone.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct YearView: View {
    let today: Day
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let progress = YearProgress(on: today)
        HStack(spacing: 24) {
            PeriodCard(title: String(today.year), fraction: progress.yearFraction, daysLeft: progress.daysLeftInYear)
            if family != .systemSmall {
                PeriodCard(
                    title: today.startOfDay().formatted(.dateTime.month(.wide)), fraction: progress.monthFraction,
                    daysLeft: progress.daysLeftInMonth)
            }
        }
        .widgetURL(DeepLink.open.url)
    }
}

private struct PeriodCard: View {
    let title: String
    let fraction: Double
    let daysLeft: Int

    private var left: String { daysLeft == 0 ? "Last day" : GoalStatus.upcoming(daysLeft).label }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Title(title)
            Spacer(minLength: 0)
            Figure(text: "\(fraction.wholePercent)%")
            Caption(left)
            Meter(fraction).padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(fraction.wholePercent)% gone, \(left)")
    }
}
