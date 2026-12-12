import MACWidgetsCore
import SwiftUI
import WidgetKit

// Choosing a goal per widget needs an Xcode-only tool, so there is one widget for each of the first three goals.
struct FirstGoalWidget: Widget {
    var body: some WidgetConfiguration { countdown(slot: 0) }
}

struct SecondGoalWidget: Widget {
    var body: some WidgetConfiguration { countdown(slot: 1) }
}

struct ThirdGoalWidget: Widget {
    var body: some WidgetConfiguration { countdown(slot: 2) }
}

@MainActor
private func countdown(slot: Int) -> some WidgetConfiguration {
    // Plain strings on purpose: WidgetKit stops the extension when these are interpolated literals.
    let name: String = "Goal \(slot + 1)"
    let description: String = "Days left to goal \(slot + 1) in your list."
    return StaticConfiguration(kind: "countdown.\(slot + 1)", provider: GoalProvider()) { entry in
        CountdownView(entry: entry, slot: slot).containerBackground(.background, for: .widget)
    }
    .configurationDisplayName(name)
    .description(description)
    .supportedFamilies([.systemSmall])
}

struct CountdownView: View {
    let entry: GoalEntry
    let slot: Int

    var body: some View {
        if let goals = entry.data?.dateGoals {
            if goals.indices.contains(slot) {
                CountdownCard(goal: goals[slot], today: entry.today)
            } else {
                Notice(title: "Goal \(slot + 1) is empty", action: "Click to add a date goal.", section: .dates)
            }
        } else {
            Notice.broken
        }
    }
}

struct CountdownCard: View {
    let goal: DateGoal
    let today: Day

    var body: some View {
        let status = goal.status(on: today)
        VStack(alignment: .leading, spacing: 0) {
            Title(goal.title)
            Spacer(minLength: 0)
            Figure(text: status.count.map { $0.formatted(.number.grouping(.never)) } ?? status.unit)
            HStack {
                if status.count != nil { Caption(status.unit) }
                Spacer(minLength: 4)
                Caption(goal.target.shortDate(seenFrom: today))
            }
            Meter(goal.progress(on: today)).padding(.top, 10)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(goal.title), \(status.label)")
        .widgetURL(DeepLink.show(.dates).url)
    }
}
