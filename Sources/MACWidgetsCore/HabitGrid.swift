import SwiftUI

/// Each column is a calendar week. Future days stay blank.
public struct HabitGrid: Sendable {
    public struct Cell: Sendable {
        public let day: Day
        public let fraction: Double?
    }

    public let weeks: [[Cell]]

    public init(habits: [Habit], today: Day, weeks: Int, firstWeekday: Int = Calendar.current.firstWeekday) {
        let data = AppData(habits: habits)
        self.init(today: today, weeks: weeks, firstWeekday: firstWeekday) {
            Double(data.completedHabits(on: $0)) / Double(max(1, habits.count))
        }
    }

    /// A grid of any daily value from 0 to 1.
    public init(today: Day, weeks: Int, firstWeekday: Int = Calendar.current.firstWeekday, fraction: (Day) -> Double) {
        let weekday = Calendar(identifier: .gregorian).component(.weekday, from: today.startOfDay())
        let offset = (weekday - firstWeekday + 7) % 7
        let start = today.adding(-offset - (weeks - 1) * 7)
        self.weeks = (0..<weeks).map { week in
            (0..<7).map { row in
                let day = start.adding(week * 7 + row)
                return Cell(day: day, fraction: day <= today ? fraction(day) : nil)
            }
        }
    }
}

public struct HabitHeatmap: View {
    private let grid: HabitGrid
    private let today: Day
    private let alignment: Alignment

    public init(habits: [Habit], today: Day, weeks: Int, alignment: Alignment = .center) {
        grid = HabitGrid(habits: habits, today: today, weeks: weeks)
        self.today = today
        self.alignment = alignment
    }

    public var body: some View {
        ActivityGrid(weeks: grid.weeks, today: today, alignment: alignment)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Habit activity for \(grid.weeks.count) weeks")
            .accessibilityValue("Active days: \(grid.weeks.joined().count { ($0.fraction ?? 0) > 0 })")
    }
}

/// Draws weeks as columns. A stronger colour means more, and today has an outline.
public struct ActivityGrid: View {
    @Environment(\.widgetLook) private var look
    private let weeks: [[HabitGrid.Cell]]
    private let today: Day
    private let alignment: Alignment
    private let tint: Color?

    /// With a `tint` it is part of a page: squares in that colour, whatever the widget's own look is.
    public init(weeks: [[HabitGrid.Cell]], today: Day, alignment: Alignment = .center, tint: Color? = nil) {
        self.weeks = weeks
        self.today = today
        self.alignment = alignment
        self.tint = tint
    }

    public var body: some View {
        let look = tint == nil ? look : WidgetLook()
        let colour = tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.planner)
        GeometryReader { geometry in
            let pitch = min(geometry.size.width / CGFloat(max(1, weeks.count)), geometry.size.height / 7)
            let gap = pitch * min(0.35, max(0.06, look.spacing))
            let side = max(0, pitch - gap)
            HStack(spacing: gap) {
                ForEach(weeks.indices, id: \.self) { index in
                    VStack(spacing: gap) {
                        ForEach(weeks[index], id: \.day) { cell in
                            let square = RoundedRectangle(cornerRadius: side * (look.shape == .dots ? 0.5 : 0.26))
                            square.fill(cell.fraction == 0 ? AnyShapeStyle(.primary) : colour)
                                .opacity(opacity(cell.fraction))
                                .overlay {
                                    if cell.day == today {
                                        square.strokeBorder(colour, lineWidth: 1)
                                    }
                                }
                                .frame(width: side, height: side)
                        }
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: alignment)
            .widgetAccentable()
        }
    }

    private func opacity(_ fraction: Double?) -> Double {
        guard let fraction else { return 0 }
        return fraction == 0 ? 0.12 : 0.3 + fraction * 0.7
    }
}
