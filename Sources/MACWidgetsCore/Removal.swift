import Foundation

/// Something that was deleted, with all it takes to put it back.
public struct Removal: Equatable, Sendable {
    fileprivate enum Item: Equatable, Sendable {
        case date(DateGoal), number(NumberGoal), habit(Habit), milestone(Milestone)
    }

    fileprivate let item: Item
    fileprivate let index: Int
    /// The widgets that showed it by choice.
    fileprivate let pinned: [StudioKind]
    fileprivate let weeklyTarget: Int?

    public var title: String {
        switch item {
        case .date(let goal): goal.title
        case .number(let goal): goal.title
        case .habit(let habit): habit.title
        case .milestone(let milestone): milestone.title
        }
    }

    fileprivate var id: UUID {
        switch item {
        case .date(let goal): goal.id
        case .number(let goal): goal.id
        case .habit(let habit): habit.id
        case .milestone(let milestone): milestone.id
        }
    }
}

extension AppData {
    /// Takes the item with this id out of its list. Nil when there is none.
    public mutating func remove(_ id: UUID) -> Removal? {
        let pinned = StudioKind.allCases.filter { studio.pin(for: $0) == id }, target = studio.chosenTarget(for: id)
        func removal(_ item: Removal.Item, _ index: Int) -> Removal { Removal(item: item, index: index, pinned: pinned, weeklyTarget: target) }
        if let index = dateGoals.firstIndex(where: { $0.id == id }) { return removal(.date(dateGoals.remove(at: index)), index) }
        if let index = numberGoals.firstIndex(where: { $0.id == id }) { return removal(.number(numberGoals.remove(at: index)), index) }
        if let index = habits.firstIndex(where: { $0.id == id }) { return removal(.habit(habits.remove(at: index)), index) }
        if let index = milestones.firstIndex(where: { $0.id == id }) { return removal(.milestone(milestones.remove(at: index)), index) }
        return nil
    }

    /// Puts it back in its old place. What changed since then stays, also a newer choice for a widget.
    public mutating func restore(_ removal: Removal) {
        func put<Element: Identifiable>(_ element: Element, into list: inout [Element]) where Element.ID == UUID {
            guard !list.contains(where: { $0.id == element.id }) else { return }
            list.insert(element, at: min(removal.index, list.count))
        }
        switch removal.item {
        case .date(let goal): put(goal, into: &dateGoals)
        case .number(let goal): put(goal, into: &numberGoals)
        case .habit(let habit): put(habit, into: &habits)
        case .milestone(let milestone): put(milestone, into: &milestones)
        }
        for kind in removal.pinned where studio.pin(for: kind) == nil { studio.pin(removal.id, for: kind) }
        if let target = removal.weeklyTarget { studio.setTarget(target, for: removal.id) }
    }
}
