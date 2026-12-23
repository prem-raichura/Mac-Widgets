import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Goals that are counted.
struct NumbersPage: View {
    let model: AppModel

    var body: some View {
        if model.data.numberGoals.isEmpty {
            EmptyLine(text: "No numbers yet.", model: model, section: .numbers)
        } else {
            let today = model.today
            ProgressList(model: model, items: model.data.numberGoals, title: \.title, detail: { $0.rowDetail(on: today) },
                         spoken: { "\($0.title), \(ItemChip.number($0, on: today).spoken), \($0.rowDetail(on: today))" }) { _ in
                EmptyView()
            } trailing: { goal, _ in
                Counter(goal: goal, chip: ItemChip.number(goal, on: today)) { model.setCurrent(goal.counted($0), for: goal.id) }
            }
        }
    }
}

/// The number between − and +.
private struct Counter: View {
    let goal: NumberGoal
    let chip: ItemChip
    let add: (Double) -> Void
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            Button { add(-1) } label: { Image(systemName: "minus") }
                .crystalButton(.icon).disabled(goal.current <= 0).accessibilityLabel("Subtract \(goal.text(goal.countsBy)) from \(goal.title)")
                .onTapGesture {}   // At 0 a click would go through to the row and open it.
            // As wide as at the target, so that the buttons stay where they are.
            CrystalChip(chip.text, tone: chip.tone, widest: "\(goal.text(goal.target)) of \(goal.text(goal.target))").accessibilityHidden(true)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: goal.current))
                .animation(.token(.pop, lowPower: appearance.lowPower, reduceMotion: reduceMotion), value: goal.current)
            Button { add(1) } label: { Image(systemName: "plus") }.crystalButton(.icon).accessibilityLabel("Add \(goal.text(goal.countsBy)) to \(goal.title)")
        }
    }
}
