import MACWidgetsCore
import SwiftUI
import WidgetKit

public struct GoalEntry: TimelineEntry {
    public let date: Date
    /// Nil when the data file exists but cannot be read.
    let data: AppData?
    let photo: CGImage?

    public init(date: Date, data: AppData?, photo: CGImage? = nil) {
        self.date = date
        self.data = data
        self.photo = photo
    }

    var today: Day { Day(date) }
}

public extension AppData {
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
