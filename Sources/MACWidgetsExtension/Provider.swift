import MACWidgetsCore
import SwiftUI
import WidgetKit

struct GoalEntry: TimelineEntry {
    let date: Date
    /// Nil when the data file exists but cannot be read.
    let data: AppData?

    var today: Day { Day(date) }
}

/// Feeds every widget. The days are worked out ahead, so widgets stay right while the app is closed.
struct GoalProvider: TimelineProvider {
    func placeholder(in context: Context) -> GoalEntry {
        GoalEntry(date: .now, data: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (GoalEntry) -> Void) {
        let data = context.isPreview ? AppData.sample : try? Store().load()
        completion(GoalEntry(date: .now, data: data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GoalEntry>) -> Void) {
        let data = try? Store().load()
        let entries = Day.refreshDates(from: .now).map { GoalEntry(date: $0, data: data) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

extension AppData {
    static var sample: AppData {
        let today = Day(.now)
        let activity = Set((0..<190).filter { $0 < 10 || $0 % 4 != 2 }.map { today.adding(-$0) })
        return AppData(
            dateGoals: [
                DateGoal(title: "Launch", start: today.adding(-54), target: today.adding(36), color: .blue),
                DateGoal(title: "Exam", start: today.adding(-20), target: today.adding(39), color: .pink),
                DateGoal(title: "Trip", start: today.adding(-7), target: today.adding(3), color: .teal),
            ],
            numberGoals: [
                NumberGoal(title: "Problems solved", unit: "", current: 40, target: 100, deadline: today.adding(5)),
                NumberGoal(title: "Books read", unit: "", current: 9, target: 12),
            ],
            habits: [
                Habit(title: "Exercise", doneDays: activity),
                Habit(title: "Read", doneDays: Set((1...190).filter { $0 % 3 != 0 }.map { today.adding(-$0) })),
                Habit(title: "Walk", doneDays: Set((0..<190).filter { $0 % 5 < 2 }.map { today.adding(-$0) })),
            ],
            milestones: [Milestone(title: "First run", date: today.adding(-42))])
    }
}
