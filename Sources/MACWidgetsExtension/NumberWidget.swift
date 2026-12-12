import MACWidgetsCore
import SwiftUI
import WidgetKit

struct NumberWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "number", provider: GoalProvider()) { entry in
            NumberView(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Number goal")
        .description("Progress to a number, and the pace you need.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct NumberView: View {
    let entry: GoalEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let goals = entry.data?.numberGoals {
            if let first = goals.first {
                Group {
                    if family == .systemSmall || goals.count == 1 {
                        NumberCard(goal: first, today: entry.today)
                    } else {
                        VStack(spacing: 14) {
                            ForEach(goals.prefix(3)) { NumberLine(goal: $0, today: entry.today) }
                        }
                        .frame(maxHeight: .infinity, alignment: .top)
                    }
                }
                .widgetURL(DeepLink.show(.numbers).url)
            } else {
                Notice(title: "No number goals yet", action: "Click to add one.", section: .numbers)
            }
        } else {
            Notice.broken
        }
    }
}

private struct NumberCard: View {
    let goal: NumberGoal
    let today: Day

    private var target: some View {
        Caption("of \(goal.target.short) \(goal.unit)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Title(goal.title)
            Spacer(minLength: 0)
            // Long numbers do not fit beside their target, so they get a line of their own.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Figure(text: goal.current.short)
                    target
                }
                VStack(alignment: .leading, spacing: 0) {
                    Figure(text: goal.current.short, size: 36)
                    target
                }
            }
            Caption(goal.note(on: today))
            Meter(goal.fraction).padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(goal.spokenSummary(on: today))
    }
}

private struct NumberLine: View {
    let goal: NumberGoal
    let today: Day

    var body: some View {
        VStack(spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(goal.title).font(.system(size: 14, weight: .medium)).lineLimit(1)
                Spacer(minLength: 0)
                Caption(goal.note(on: today)).fixedSize()
                Text("\(goal.current.short) of \(goal.target.short)").font(.system(size: 13)).monospacedDigit().fixedSize()
            }
            Meter(goal.fraction)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(goal.spokenSummary(on: today))
    }
}

extension NumberGoal {
    fileprivate func spokenSummary(on today: Day) -> String {
        "\(title), \(current.short) of \(target.short) \(unit), \(note(on: today))"
    }
}
