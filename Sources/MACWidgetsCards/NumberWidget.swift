import MACWidgetsCore
import SwiftUI
import WidgetKit

struct NumberView: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let goals = entry.data?.numberGoals.leading(entry.data?.studio.pin(for: .number)) {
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
            Title(goal.title, for: .words)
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
                Text(goal.title).cardFont(14, emphasis: true).lineLimit(1)
                Spacer(minLength: 0)
                Caption(goal.note(on: today))
                let total = "\(goal.current.short) of \(goal.target.short)"
                Text(total).cardFont(13, for: .number).monospacedDigit().numberMotion(total)
                    .lineLimit(1).minimumScaleFactor(0.7).layoutPriority(1)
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
