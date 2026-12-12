import SwiftUI

/// The target occupies its own square, even for a one-day goal.
public struct GoalDayGrid: Sendable {
    public let total: Int
    public let elapsed: Int
    public let todayIndex: Int?
    public var remaining: Int { total - elapsed - (todayIndex == nil ? 0 : 1) }

    // Keep the drawing bounded for multi-year dates. Show the scale alongside the grid.
    public var daysPerCell: Int {
        let maximumSquares = 1096
        return (total + maximumSquares - 1) / maximumSquares
    }

    public init(goal: DateGoal, today: Day) {
        let start = min(goal.start, goal.target)
        total = start.days(to: goal.target) + 1
        let index = start.days(to: today)
        elapsed = min(total, max(0, index))
        todayIndex = (0..<total).contains(index) ? index : nil
    }
}

public struct GoalHeatmap: View {
    @Environment(\.widgetLook) private var look
    private let grid: GoalDayGrid
    private let anchor: UnitPoint

    /// The squares rarely fill the space exactly. `anchor` says which side they line up with.
    public init(grid: GoalDayGrid, anchor: UnitPoint = .center) {
        self.grid = grid
        self.anchor = anchor
    }

    public var body: some View {
        GeometryReader { bounds in
            let layout = Layout(grid: grid, size: bounds.size, anchor: anchor, look: look)
            ZStack(alignment: .topLeading) {
                layout.path(0..<layout.elapsed).fill(.planner).widgetAccentable()
                layout.path(layout.remainingStart..<layout.count).fill(.primary.opacity(0.12))
                if let current = layout.today {
                    layout.path(current..<(current + 1))
                        .stroke(.planner, lineWidth: min(2, layout.pitch * 0.15))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Goal heatmap")
        .accessibilityValue("\(grid.elapsed) days elapsed, \(grid.remaining) remaining")
    }

    /// Three paths keep widget timelines small even for a full year of daily squares.
    private struct Layout {
        let look: WidgetLook
        let count: Int
        let elapsed: Int
        let today: Int?
        let columns: Int
        let pitch: CGFloat
        let origin: CGPoint
        var remainingStart: Int { today.map { $0 + 1 } ?? elapsed }

        init(grid: GoalDayGrid, size: CGSize, anchor: UnitPoint, look: WidgetLook) {
            self.look = look
            let step = grid.daysPerCell
            let cells = (grid.total + step - 1) / step
            count = cells
            elapsed = grid.elapsed == grid.total ? cells : grid.elapsed / step
            today = grid.todayIndex.map { $0 / step }
            let height = max(size.height, 1)
            let width = max(size.width, 1)
            let ideal = sqrt(CGFloat(cells) * width / height)
            columns = min(cells, max(1, Int(ideal.rounded(.up))))
            let rows = (cells + columns - 1) / columns
            pitch = min(width / CGFloat(columns), height / CGFloat(rows))
            origin = CGPoint(x: (width - CGFloat(columns) * pitch) * anchor.x,
                             y: (height - CGFloat(rows) * pitch) * anchor.y)
        }

        func path(_ indices: Range<Int>) -> Path {
            Path { path in
                for index in indices {
                    let x = origin.x + CGFloat(index % columns) * pitch
                    let y = origin.y + CGFloat(index / columns) * pitch
                    let inset = pitch * min(0.35, max(0.06, look.spacing)) / 2
                    let rect = CGRect(x: x, y: y, width: pitch, height: pitch)
                        .insetBy(dx: inset, dy: inset)
                    if look.shape == .dots { path.addEllipse(in: rect) }
                    else { path.addRoundedRect(in: rect, cornerSize: CGSize(width: pitch * 0.18, height: pitch * 0.18)) }
                }
            }
        }
    }
}
