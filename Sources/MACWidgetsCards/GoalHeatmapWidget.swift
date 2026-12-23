import MACWidgetsCore
import SwiftUI
import WidgetKit

struct GoalHeatmapView: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let goals = entry.data?.dateGoals.leading(entry.data?.studio.pin(for: .heatmap)) {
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
                Notice(title: "No dates yet", action: "Click to add one.", section: .dates)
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
            Title(goal.title, for: .words)
            GoalHeatmap(grid: grid, anchor: .topLeading)
            Text(goal.status(on: today).label).numberMotion(goal.status(on: today).label).cardFont(13, emphasis: true, for: .of(goal.status(on: today).label)).lineLimit(1)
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
                Title(goal.title, for: .words)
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
                Title(goal.title, for: .words)
                if let scale = grid.scale { Caption(scale) }
                Spacer(minLength: 8)
                Text(goal.status(on: today).label).numberMotion(goal.status(on: today).label).cardFont(13, emphasis: true, for: .of(goal.status(on: today).label)).fixedSize()
            }
            GoalHeatmap(grid: grid, anchor: .topLeading)
        }
        .spoken(goal, on: today)
    }
}

extension GoalDayGrid {
    /// Says how many days a square stands for, unless it is one.
    fileprivate var scale: String? { daysPerCell > 1 ? "\(daysPerCell) days per cell" : nil }
}

extension View {
    fileprivate func spoken(_ goal: DateGoal, on today: Day) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel("\(goal.title), date heatmap, \(goal.status(on: today).label)")
            .accessibilityAddTraits(.isImage)
    }
}
