import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// A sentence with chips, wrapped between words. Large for the one that matters, in body size for the others.
struct PageLineView: View {
    let line: PageLine
    var isLarge = false
    /// Makes the goal's name a button that links Focus to another one.
    var model: AppModel?
    @Environment(\.designAppearance) private var appearance

    /// Lines of pieces: words one by one, so that lines break between them, and chips whole.
    private var lines: [[PageLine.Part]] {
        line.parts.split(separator: .lineBreak).map { line in
            line.flatMap { part -> [PageLine.Part] in
                if case .words(let text) = part { text.split(separator: " ").map { .words(String($0)) } } else { [part] }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isLarge ? 6 : 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, pieces in
                LineFlow(spacing: isLarge ? 8 : 4, lineSpacing: isLarge ? 6 : 4) {
                    // Heard once and whole, before the goal's own button.
                    if index == 0 { Color.clear.frame(width: 0, height: 0).accessibilityElement().accessibilityLabel(line.spoken).accessibilityAddTraits(isLarge ? .isHeader : []) }
                    ForEach(Array(pieces.enumerated()), id: \.offset) { _, part in piece(part) }
                }
            }
        }
        .foregroundStyle(Color.token(isLarge ? .textPrimary : .textSecondary, in: appearance))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func piece(_ part: PageLine.Part) -> some View {
        switch part {
        case .words(let text): Text(text).designType(isLarge ? .display : .body).lineLimit(1).accessibilityHidden(true)
        case .chip(let text, let tone, let after):
            HStack(spacing: isLarge ? 2 : 1) {
                CrystalChip(text, tone: tone, isLarge: isLarge)
                if !after.isEmpty { Text(after).designType(isLarge ? .display : .body) }
            }
            .accessibilityHidden(true)
        case .goal(let title, let after):
            HStack(spacing: 0) {
                if let model {
                    GoalName(title: title, isLarge: isLarge) { model.chooseFocusGoal(from: .goalName) }.takesFocusBack(model, as: .goalName)
                } else {
                    Text(title).designType(isLarge ? .display : .body).lineLimit(1).accessibilityHidden(true)
                }
                if !after.isEmpty { Text(after).designType(isLarge ? .display : .body).accessibilityHidden(true) }
            }
        case .lineBreak: EmptyView()
        }
    }
}

/// The goal in a Focus sentence. It is part of the sentence until the pointer or the keyboard is on it.
private struct GoalName: View {
    let title: String
    let isLarge: Bool
    let open: () -> Void
    @State private var hovering = false
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        Button(action: open) {
            Text(title).designType(isLarge ? .display : .body).lineLimit(1)
                .foregroundStyle(Color.token(hovering || focused ? .brandBlue : .textPrimary, in: appearance))
                .overlay(alignment: .bottom) {
                    Capsule().fill(Color.token(.brandBlue, in: appearance)).frame(height: 2).offset(y: -1).opacity(hovering || focused ? 1 : 0)
                }
                .overlay {
                    if focused {
                        let ring = ButtonLook.focusRing(dark: appearance.dark)
                        RoundedRectangle(cornerRadius: 8, style: .continuous).inset(by: -4).stroke(Color(ring.color), lineWidth: ring.width)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focused)
        .focusEffectDisabled()
        .onHover { hovering = $0 }
        .help("Choose another goal")
        .accessibilityLabel("\(title), choose another goal")
    }
}

/// Pieces next to each other from the leading edge, on as many lines as they need. A piece wider than a line is cut off.
struct LineFlow: Layout {
    let spacing: Double
    let lineSpacing: Double

    private func rows(_ subviews: Subviews, width: Double) -> [(indices: [Int], height: Double, width: Double)] {
        var rows: [(indices: [Int], height: Double, width: Double)] = []
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            if size.width == 0 {   // The part that is only heard.
                if rows.isEmpty { rows.append(([], 0, 0)) }
                rows[rows.count - 1].indices.append(index)
            } else if let last = rows.last, last.width == 0 || last.width + spacing + size.width <= width + 0.5 {
                rows[rows.count - 1] = (last.indices + [index], max(last.height, size.height), last.width + (last.width == 0 ? 0 : spacing) + size.width)
            } else {
                rows.append(([index], size.height, size.width))
            }
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: min(rows.map(\.width).max() ?? 0, proposal.width ?? .infinity),
                      height: rows.map(\.height).reduce(0, +) + lineSpacing * Double(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                if size.width > 0 { x += size.width + spacing }
            }
            y += row.height + lineSpacing
        }
    }
}
