import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Days to count up from.
struct MilestonesPage: View {
    let model: AppModel

    var body: some View {
        if model.data.milestones.isEmpty {
            EmptyLine(text: "No milestones yet.", button: "Add one") { model.beginAdding(.milestones) }
        } else {
            let today = model.today
            ProgressList(model: model, items: model.data.milestones, title: \.title, detail: { "Since \($0.date.short(today: today))" },
                         spoken: { "\($0.title), \(ItemChip.since($0, on: today).spoken), since \($0.date.short(today: today))" }) { _ in
                EmptyView()
            } trailing: { milestone, _ in
                let chip = ItemChip.since(milestone, on: today)
                CrystalChip(chip.text, tone: chip.tone).accessibilityHidden(true)
            }
        }
    }
}
