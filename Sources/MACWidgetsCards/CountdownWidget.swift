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
                Notice(title: "No date here yet", action: "Click to add one.", section: .dates)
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
            Figure(text: status.short, size: 34)
            Caption(goal.target.weekdayDate(seenFrom: today)).padding(.top, 1)
            Meter(goal.progress(on: today)).padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(goal.title), \(status.label)")
        .widgetURL(DeepLink.show(.dates).url)
    }
}
