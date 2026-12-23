import Foundation

/// The buttons under the stage of Widget Studio (D-024). A widget only has those that change something about it.
public enum StudioTool: String, CaseIterable, Identifiable, Sendable {
    case layout, type, background, dim, spacing, content, colour, motion

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .content: "Content"
        case .layout: "Layout"
        case .type: "Typeface"
        case .colour: "Colour"
        case .background: "Background"
        case .dim: "Dim"
        case .spacing: "Spacing"
        case .motion: "Motion"
        }
    }

    public static func tools(for kind: StudioKind) -> [StudioTool] {
        allCases.filter { tool in
            switch tool {
            case .content: kind.hasContentChoice
            case .layout: kind.hasSentence
            case .type, .background, .dim, .spacing, .colour, .motion: true
            }
        }
    }
}

public extension StudioKind {
    /// Whether somebody can choose what this widget is about, and not only how it looks.
    var hasContentChoice: Bool {
        switch self {
        case .goal1, .goal2, .goal3, .heatmap, .study, .streak, .habitMap, .calendar, .weekly, .number, .milestone, .commits, .contributions, .greeting: true
        case .song, .weather, .moon, .focus, .moods, .today, .list, .deadlines, .year: false
        }
    }

    /// Whether it is drawn in squares, whose distance somebody can choose.
    var hasCells: Bool { [.heatmap, .habitMap, .contributions].contains(self) }

    /// The part of the sidebar a widget belongs to, for the list of all widgets.
    var pillar: Pillar? {
        switch self {
        case .today, .greeting, .year: nil
        case .goal1, .goal2, .goal3, .heatmap, .study, .deadlines, .list, .streak, .habitMap, .calendar, .weekly, .number, .milestone, .focus: .progress
        case .song, .weather, .moon, .moods, .commits, .contributions: .live
        }
    }
}
