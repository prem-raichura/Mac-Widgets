import MACWidgetsCore
import SwiftUI

/// A calendar of one habit's check-ins. Clicking a day ticks or unticks it.
struct HabitHistory: View {
    let model: AppModel
    let habitID: Habit.ID
    @State private var month: Day?

    var body: some View {
        if let habit = model.data.habits.first(where: { $0.id == habitID }) {
            VStack(alignment: .leading, spacing: 12) {
                Text(habit.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.quiet).lineLimit(1)
                MonthCalendar(
                    month: Binding(get: { month ?? model.today }, set: { month = $0 }), today: model.today,
                    limits: Day.earliest...model.today, isFilled: habit.doneDays.contains, filledValue: "Done"
                ) { model.toggle(habit.id, on: $0) }
                Divider()
                Text("Click a day to change its check-in.").font(.callout).foregroundStyle(.quiet)
            }
            .padding(16)
            .frame(width: 292)
        }
    }
}
