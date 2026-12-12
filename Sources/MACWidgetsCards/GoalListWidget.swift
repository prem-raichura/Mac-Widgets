import MACWidgetsCore
import SwiftUI
import WidgetKit

struct GoalListView: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let goals = entry.data?.dateGoals {
            if goals.isEmpty {
                Notice(title: "No goals yet", action: "Click to add a date goal.", section: .dates)
            } else {
                GoalList(goals: goals, today: entry.today, limit: family == .systemLarge ? 8 : 3)
            }
        } else {
            Notice.broken
        }
    }
}

struct GoalList: View {
    let goals: [DateGoal]
    let today: Day
    let limit: Int

    var body: some View {
        VStack(spacing: 0) {
            ForEach(goals.nearestFirst(on: today).prefix(limit)) { goal in
                GoalListRow(goal: goal, today: today).frame(maxHeight: 46)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .widgetURL(DeepLink.show(.dates).url)
    }
}

private struct GoalListRow: View {
    let goal: DateGoal
    let today: Day

    var body: some View {
        let status = goal.status(on: today)
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(goal.title).cardFont(14, emphasis: true).lineLimit(1)
                Caption(goal.target.shortDate(seenFrom: today))
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if let count = status.count {
                    Figure(text: count.formatted(.number.grouping(.never)), size: 24)
                    Caption(status.unit)
                } else {
                    Figure(text: status.unit, size: 24)
                }
            }
            .foregroundStyle(.planner)
            .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(goal.title), \(status.label)")
    }
}
