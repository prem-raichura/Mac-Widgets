import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Dates to count down to.
struct DatesPage: View {
    let model: AppModel

    var body: some View {
        if model.data.dateGoals.isEmpty {
            EmptyLine(text: "No dates yet.", button: "Add one") { model.beginAdding(.dates) }
        } else {
            let today = model.today
            ProgressList(model: model, items: model.data.dateGoals, title: \.title, detail: { $0.target.short(today: today) },
                         spoken: { "\($0.title), \(ItemChip.date($0.target, on: today).spoken), \($0.target.short(today: today))" }) { _ in
                EmptyView()
            } trailing: { goal, _ in
                let chip = ItemChip.date(goal.target, on: today)
                CrystalChip(chip.text, tone: chip.tone).accessibilityHidden(true)
            }
        }
    }
}
