import Foundation

/// The links a widget uses to talk to the app. Anything else is ignored.
public enum DeepLink: Equatable, Sendable {
    case open
    case show(PlannerSection)
    case vibe(VibePage)
    case markHabitDone(UUID)
    case song(SongAction)
    case focus(FocusAction)
    /// Today's mood.
    case mood(MoodLevel)
    /// Opens Widget Studio on one widget.
    case studio(StudioKind)
    /// macOS Focus turned on or off, from the owner's Shortcuts automation: Nimbus reads while it is on.
    case petFocus(Bool)

    private static let scheme = "macwidgets"

    public var url: URL {
        switch self {
        case .open: URL(string: "\(Self.scheme)://open")!
        case .show(let section): URL(string: "\(Self.scheme)://open/\(section.rawValue)")!
        case .vibe(let page): URL(string: "\(Self.scheme)://vibe/\(page.rawValue)")!
        case .markHabitDone(let id): URL(string: "\(Self.scheme)://habit/\(id.uuidString)/done")!
        case .song(let action): URL(string: "\(Self.scheme)://song/\(action.rawValue)")!
        case .focus(let action): URL(string: "\(Self.scheme)://focus/\(action.rawValue)")!
        case .mood(let level): URL(string: "\(Self.scheme)://mood/\(level.rawValue)")!
        case .studio(let kind): URL(string: "\(Self.scheme)://studio/\(kind.rawValue)")!
        case .petFocus(let on): URL(string: "\(Self.scheme)://pet/focus/\(on ? "on" : "off")")!
        }
    }

    public init?(url: URL) {
        guard url.scheme == Self.scheme || url.scheme == "goalwidgets" else { return nil }
        let path = url.pathComponents.filter { $0 != "/" }
        switch url.host() {
        case "open" where path.isEmpty:
            self = .open
        case "open" where path.count == 1:
            guard let section = PlannerSection(rawValue: path[0]) else { return nil }
            self = .show(section)
        case "vibe" where path.count == 1:
            guard let page = VibePage(rawValue: path[0]) else { return nil }
            self = .vibe(page)
        case "habit" where path.count == 2 && path[1] == "done":
            guard let id = UUID(uuidString: path[0]) else { return nil }
            self = .markHabitDone(id)
        case "song" where path.count == 1:
            guard let action = SongAction(rawValue: path[0]) else { return nil }
            self = .song(action)
        case "mood" where path.count == 1:
            guard let level = Int(path[0]).flatMap(MoodLevel.init) else { return nil }
            self = .mood(level)
        case "focus" where path.count == 1:
            guard let action = FocusAction(rawValue: path[0]) else { return nil }
            self = .focus(action)
        case "pet" where path.count == 2 && path[0] == "focus":
            guard path[1] == "on" || path[1] == "off" else { return nil }
            self = .petFocus(path[1] == "on")
        case "studio" where path.count == 1:
            guard let kind = StudioKind(rawValue: path[0]) else { return nil }
            self = .studio(kind)
        default:
            return nil
        }
    }
}
