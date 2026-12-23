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
            } trailing: { goal, isActive in
                Counter(goal: goal, chip: ItemChip.number(goal, on: today), isActive: isActive) { model.setCurrent(goal.current + $0, for: goal.id) }
            }
        }
    }
}

/// The number with − and +, which show while the pointer or the keyboard is on the row.
private struct Counter: View {
    let goal: NumberGoal
    let chip: ItemChip
    let isActive: Bool
    let add: (Double) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Button { add(-1) } label: { Image(systemName: "minus") }
                .crystalButton(.icon).disabled(goal.current <= 0).accessibilityLabel("Subtract 1 from \(goal.title)")
                .onTapGesture {}   // At 0 a click would go through to the row and open it.
                .opacity(isActive || focused ? 1 : 0).accessibilityHidden(false)
            Button { add(1) } label: { Image(systemName: "plus") }
                .crystalButton(.icon).accessibilityLabel("Add 1 to \(goal.title)")
                // VoiceOver has no pointer to bring them out, and what is see-through does not exist for it otherwise.
                .opacity(isActive || focused ? 1 : 0).accessibilityHidden(false)
            // Last, so that the numbers line up with the chips of the other pages.
            CrystalChip(chip.text, tone: chip.tone).accessibilityHidden(true)
                .contentTransition(.numericText(value: goal.current)).padding(.leading, 4)
        }
        .focused($focused)
        .animation(.linear(duration: 0.12), value: isActive || focused)
    }
}
