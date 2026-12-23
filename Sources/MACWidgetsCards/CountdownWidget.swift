import MACWidgetsCore
import SwiftUI
import WidgetKit

struct CountdownView: View {
    let entry: GoalEntry
    let slot: Int

    var body: some View {
        if let data = entry.data {
            if let goal = data.countdown(slot) {
                CountdownCard(goal: goal, today: entry.today)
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
            Title(goal.title, for: .words)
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
