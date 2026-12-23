import MACWidgetsCore
import SwiftUI
import WidgetKit

struct TodaySummary: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let data = entry.data {
            let done = data.completedHabits(on: entry.today), count = data.habits.count
            let next = data.deadlines(from: entry.today).first
            HStack(spacing: 18) {
                Group {
                    // Without a date to come, today is about the habits.
                    if family == .systemSmall, next == nil, count > 0 { habits(data, done: done, count: count) } else { date(next, done: done, count: count) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if family == .systemMedium { ring(done: done, count: count) }
            }
            .accessibilityElement(children: .combine)
            .widgetURL(DeepLink.show(.today).url)
        } else {
            Notice.broken
        }
    }

    private func habits(_ data: AppData, done: Int, count: Int) -> some View {
        let streak = data.habits.map { $0.streak(on: entry.today) }.max() ?? 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Title("Habits")
                Spacer(minLength: 4)
                Caption(entry.date.formatted(.dateTime.weekday(.abbreviated).day()))
            }
            Spacer(minLength: 0)
            Figure(text: "\(done) of \(count)", size: 34)
            if streak > 0 { CardChip(text: "\(streak)-day streak", size: 11, padding: CGSize(width: 8, height: 2)) }
        }
    }

    private func date(_ next: Deadline?, done: Int, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Title(entry.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
            Spacer(minLength: 0)
            if let next {
                Text(next.title).cardFont(14, emphasis: true).lineLimit(1)
                let days = entry.today.days(to: next.date)
                Figure(text: days == 0 ? "Today" : GoalStatus.upcoming(days).label, size: 26)
            } else {
                Text("No upcoming dates").cardFont(14, emphasis: true).lineLimit(2)
            }
            if family == .systemSmall {
                Caption(count > 0 ? "\(done) of \(count) habits done" : "Add a habit").padding(.top, 4)
            }
        }
    }

    private func ring(done: Int, count: Int) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(.primary.opacity(0.12), lineWidth: 5)
                Circle().trim(from: 0, to: CGFloat(done) / CGFloat(max(count, 1)))
                    .stroke(.planner, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90)).widgetAccentable()
                Figure(text: "\(done)/\(count)", size: 24).padding(8).accessibilityLabel("\(done) of \(count)")
            }
            .frame(width: 74, height: 74)
            Caption(count > 0 ? "Habits done" : "Add a habit")
        }
    }
}

struct WeeklyDeadlines: View {
    let entry: GoalEntry
    let family: WidgetFamily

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
                    Text("Nothing due").cardFont(14)
                }
                ForEach(deadlines.prefix(limit)) { deadline in
                    HStack(spacing: 9) {
                        Text(deadline.title).cardFont(14, emphasis: true).lineLimit(1)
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

struct MilestoneSummary: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let items = entry.data?.milestones.leading(entry.data?.studio.pin(for: .milestone)) {
            if items.isEmpty {
                Notice(title: "No milestones yet", action: "Click to add one.", section: .milestones)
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
