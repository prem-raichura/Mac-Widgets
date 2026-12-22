import Foundation

/// The buttons under the stage of Widget Studio (D-024). A widget only has those that change something about it.
public enum StudioTool: String, CaseIterable, Identifiable, Sendable {
    case content, layout, type, colour, background, dim, spacing, motion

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

    public static func tools(for kind: StudioKind, look: WidgetLook) -> [StudioTool] {
        allCases.filter { tool in
            switch tool {
            case .content: kind.hasContentChoice
            case .layout: kind.hasSentence
            case .dim: look.background == .photo
            case .spacing: [.heatmap, .habitMap, .contributions].contains(kind)
            case .type, .colour, .background, .motion: true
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

    /// The part of the sidebar a widget belongs to, for the list of all widgets.
    var pillar: Pillar? {
        switch self {
        case .today, .greeting, .year: nil
        case .goal1, .goal2, .goal3, .heatmap, .study, .deadlines, .list, .streak, .habitMap, .calendar, .weekly, .number, .milestone, .focus: .progress
        case .song, .weather, .moon, .moods, .commits, .contributions: .live
        }
    }
}
