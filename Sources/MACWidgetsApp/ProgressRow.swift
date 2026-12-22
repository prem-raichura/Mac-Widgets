import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The arithmetic of dragging a row, all rows being equally high.
enum Reorder {
    /// Where the row that started at `from` lands after moving `offset` points. `stride` is a row with its gap.
    static func target(from: Int, offset: Double, stride: Double, count: Int) -> Int {
        guard stride > 0 else { return from }
        return min(max(from + Int((offset / stride).rounded()), 0), count - 1)
    }

    /// How far another row steps aside while one is dragged from `from` to `to`.
    static func shift(of index: Int, from: Int, to: Int, stride: Double) -> Double {
        if index > from, index <= to { return -stride }
        if index < from, index >= to { return stride }
        return 0
    }
}

/// Lets something arrive a moment after what is above it (D-036). Reduce Motion only fades it in.
private struct ArrivesModifier: ViewModifier {
    let index: Int
    @State private var isThere = false
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isThere ? 1 : 0)
            .offset(y: isThere || reduceMotion ? 0 : 12)
            .onAppear {
                let delay = MotionTiming.staggerDelay(index: index, lowPower: appearance.lowPower, reduceMotion: reduceMotion)
                withAnimation(.token(.arrive, lowPower: appearance.lowPower, reduceMotion: reduceMotion).delay(delay)) { isThere = true }
            }
    }
}

extension View {
    func arrives(_ index: Int) -> some View { modifier(ArrivesModifier(index: index)) }
}

/// The clean rows of a Progress page (D-020). A click opens the item, a drag moves it. With the keyboard: Up and Down
/// go from row to row, Return opens, Option with Up or Down moves, Delete deletes.
struct ProgressList<Item: Identifiable, Extra: View, Trailing: View>: View where Item.ID == UUID {
    let model: AppModel
    let items: [Item]
    let title: (Item) -> String
    let detail: (Item) -> String?
    /// The row for VoiceOver, with what its chip says.
    let spoken: (Item) -> String
    /// Under the title.
    @ViewBuilder let extra: (Item) -> Extra
    /// On the right. True while the pointer or the keyboard is on the row.
    @ViewBuilder let trailing: (Item, Bool) -> Trailing

    private struct Drag { let id: UUID, from: Int; var offset: Double }

    @State private var drag: Drag?
    @State private var height = 0.0
    @State private var hovered: UUID?
    @State private var opened: UUID?
    @State private var byKeyboard = false
    @FocusState private var focused: UUID?
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageScroll) private var scroll
    private let gap = 8.0

    var body: some View {
        VStack(spacing: gap) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(item, index)
                    .onGeometryChange(for: Double.self) { $0.size.height } action: { height = $0 }
                    // The dragged row follows the hand; only the others move by themselves.
                    .offset(y: offset(of: item.id, index))
                    .animation(drag?.id == item.id ? nil : .token(.release, lowPower: appearance.lowPower, reduceMotion: reduceMotion),
                               value: offset(of: item.id, index))
                    .zIndex(drag?.id == item.id ? 1 : 0)
                    .arrives(index + 1)
                    .transition(.opacity)
            }
        }
        .animation(.token(.release, lowPower: appearance.lowPower, reduceMotion: reduceMotion), value: items.map(\.id))
        .onChange(of: focused) { old, new in
            if new == nil { byKeyboard = false } else if old == nil { byKeyboard = NSApp.currentEvent?.type == .keyDown }
        }
        // The row with the keyboard is always in sight.
        .onChange(of: focused) { _, new in if let new { scroll?.scrollTo(new) } }
        .onChange(of: model.editor?.item) { _, item in
            // A sheet ends a drag without telling it.
            drag = nil
            if let item { opened = item }
        }
        .onChange(of: model.focusReturn) { _, new in
            // Back to the row whose sheet has closed, or another one when it was deleted.
            if new == .row { Task { focused = items.contains { $0.id == opened } ? opened : items.first?.id } }
        }
    }

    private func offset(of id: UUID, _ index: Int) -> Double {
        guard let drag else { return 0 }
        if drag.id == id { return drag.offset }
        let stride = height + gap
        return Reorder.shift(of: index, from: drag.from, to: Reorder.target(from: drag.from, offset: drag.offset, stride: stride, count: items.count), stride: stride)
    }

    private func row(_ item: Item, _ index: Int) -> some View {
        let id = item.id, isActive = hovered == id || focused == id, isDragged = drag?.id == id
        let shape = RoundedRectangle(cornerRadius: RadiusToken.row.rawValue, style: .continuous)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                heading(item, index)
                extra(item)
            }
            trailing(item, isActive)
        }
        .padding(.vertical, 10).padding(.horizontal, 14)
        .background(Color.token(.brandBlue, in: appearance).opacity(isActive ? 0.08 : 0))
        .glass(.reading, cornerRadius: RadiusToken.row.rawValue)
        .overlay {
            if focused == id, byKeyboard {
                let ring = ButtonLook.focusRing(dark: appearance.dark)
                shape.inset(by: -(ring.offset + ring.width / 2)).stroke(Color(ring.color), lineWidth: ring.width)
            }
        }
        .modifier(Lifted(isLifted: isDragged))
        .contentShape(shape)
        .onHover { inside in
            if inside { hovered = id } else if hovered == id { hovered = nil }
        }
        .onTapGesture { model.edit(id) }
        .gesture(moving(id, index))
        .contextMenu { menu(id, index) }
    }

    private func heading(_ item: Item, _ index: Int) -> some View {
        let id = item.id
        return VStack(alignment: .leading, spacing: 0) {
            Text(title(item)).designType(.headline).foregroundStyle(Color.token(.textPrimary, in: appearance)).lineLimit(1)
            if let detail = detail(item) { Text(detail).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .contentShape(Rectangle())
        .focusable()
        .focused($focused, equals: id)
        .focusEffectDisabled()
        .onKeyPress(keys: [.return, .space]) { _ in
            model.edit(id)
            return .handled
        }
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
            let step = press.key == .upArrow ? -1 : 1
            byKeyboard = true
            if press.modifiers.contains(.option) {
                model.move(id, by: step)
                Task { scroll?.scrollTo(id) }
            } else if items.indices.contains(index + step) {
                focused = items[index + step].id
            }
            return .handled
        }
        // The Delete key of a Mac sends U+007F, which is not `.delete`. Not while it is held: Undo brings back one.
        .onKeyPress(keys: [.delete, .deleteForward, KeyEquivalent("\u{7F}")], phases: .down) { _ in
            let next = items.indices.contains(index + 1) ? items[index + 1].id : index > 0 ? items[index - 1].id : nil
            model.delete(id)
            focused = next
            return .handled
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(item))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.edit(id) }
        .accessibilityAction(named: "Move up") { model.move(id, by: -1) }
        .accessibilityAction(named: "Move down") { model.move(id, by: 1) }
        .accessibilityAction(named: "Delete") { model.delete(id) }
    }

    @ViewBuilder private func menu(_ id: UUID, _ index: Int) -> some View {
        Button("Edit", systemImage: "pencil") { model.edit(id) }
        Button("Move up", systemImage: "arrow.up") { model.move(id, by: -1) }.disabled(index == 0)
        Button("Move down", systemImage: "arrow.down") { model.move(id, by: 1) }.disabled(index == items.count - 1)
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive) { model.delete(id) }
    }

    private func moving(_ id: UUID, _ index: Int) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in
                guard items.count > 1 else { return }
                if drag?.id != id { drag = Drag(id: id, from: index, offset: 0) }
                drag?.offset = value.translation.height
            }
            .onEnded { value in
                guard let current = drag else { return }
                let target = Reorder.target(from: current.from, offset: value.translation.height, stride: height + gap, count: items.count)
                // The list's own animation carries every row to its new place.
                drag = nil
                model.move(id, by: target - current.from)
            }
    }
}

/// A row that is being dragged floats above the others.
private struct Lifted: ViewModifier {
    let isLifted: Bool
    @Environment(\.designAppearance) private var appearance

    func body(content: Content) -> some View {
        // One shadow that is there or clear, so that the row stays the same view while it is dragged.
        let shadow = Elevation.e2.shadow(dark: appearance.dark)!
        content.shadow(color: isLifted ? Color(shadow.color) : .clear, radius: shadow.blur / 2, y: shadow.y)
    }
}

/// A page without anything on it yet: one sentence and the way to begin.
struct EmptyLine: View {
    let text: String
    let model: AppModel
    let section: PlannerSection
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        HStack(spacing: 12) {
            Text(text).designType(.body).foregroundStyle(Color.token(.textSecondary, in: appearance))
            Button("Add one") { model.beginAdding(section, from: .empty) }.crystalButton(.primary, small: true).takesFocusBack(model, as: .empty)
        }
        .padding(.top, 8)
        .arrives(1)
    }
}
