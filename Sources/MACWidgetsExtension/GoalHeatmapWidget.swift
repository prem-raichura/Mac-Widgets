import MACWidgetsCore
import SwiftUI
import WidgetKit

struct GoalHeatmapWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "goal-heatmap", provider: GoalProvider()) { entry in
            GoalHeatmapView(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Goal Heatmap")
        .description("Days from start to deadline. Filled squares have passed and today is outlined.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct GoalHeatmapView: View {
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let goals = entry.data?.dateGoals {
            if let first = goals.first {
                Group {
                    switch family {
                    case .systemSmall: GoalHeatmapSmall(goal: first, today: entry.today)
                    case .systemMedium: GoalHeatmapMedium(goal: first, today: entry.today)
                    default:
                        VStack(spacing: 16) {
                            ForEach(goals.prefix(3)) { GoalHeatmapRow(goal: $0, today: entry.today) }
                        }
                    }
                }
                .widgetURL(DeepLink.show(.dates).url)
            } else {
                Notice(title: "Goal Heatmap", action: "Add a date goal.", section: .dates)
            }
        } else {
            Notice.broken
        }
    }
}

private struct GoalHeatmapSmall: View {
    let goal: DateGoal
    let today: Day

    var body: some View {
        let grid = GoalDayGrid(goal: goal, today: today)
        VStack(alignment: .leading, spacing: 7) {
            Title(goal.title)
            GoalHeatmap(grid: grid, anchor: .topLeading)
            Text(goal.status(on: today).label).font(.system(size: 13, weight: .medium)).lineLimit(1)
            if let scale = grid.scale { Caption(scale) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .spoken(goal, on: today)
    }
}

private struct GoalHeatmapMedium: View {
    let goal: DateGoal
    let today: Day

    var body: some View {
        let grid = GoalDayGrid(goal: goal, today: today)
        let status = goal.status(on: today)
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 0) {
                Title(goal.title)
                Spacer(minLength: 0)
                Figure(text: status.count.map { $0.formatted(.number.grouping(.never)) } ?? status.unit)
                Caption(status.count == nil ? goal.target.shortDate(seenFrom: today)
                    : "\(status.unit), \(goal.target.shortDate(seenFrom: today))")
                if let scale = grid.scale { Caption(scale) }
            }
            .frame(width: 118, alignment: .leading)
            GoalHeatmap(grid: grid, anchor: .trailing)
        }
        .spoken(goal, on: today)
    }
}

/// One of up to three goals in the large widget.
private struct GoalHeatmapRow: View {
    let goal: DateGoal
    let today: Day

    var body: some View {
        let grid = GoalDayGrid(goal: goal, today: today)
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Title(goal.title)
                if let scale = grid.scale { Caption(scale) }
                Spacer(minLength: 8)
                Text(goal.status(on: today).label).font(.system(size: 13, weight: .medium)).fixedSize()
            }
            GoalHeatmap(grid: grid, anchor: .topLeading)
        }
        .spoken(goal, on: today)
    }
}

extension GoalDayGrid {
    /// Says how many days a square stands for, unless it is one.
    fileprivate var scale: String? { daysPerCell > 1 ? "\(daysPerCell) days per square" : nil }
}

extension View {
    fileprivate func spoken(_ goal: DateGoal, on today: Day) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel("\(goal.title), Goal heatmap, \(goal.status(on: today).label)")
    }
}
