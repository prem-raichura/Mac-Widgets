import Foundation

/// The links a widget uses to talk to the app. Anything else is ignored.
public enum DeepLink: Equatable, Sendable {
    case open
    case show(PlannerSection)
    case markHabitDone(UUID)
    /// Shows where GitHub is connected.
    case github

    private static let scheme = "macwidgets"

    public var url: URL {
        switch self {
        case .open: URL(string: "\(Self.scheme)://open")!
        case .show(let section): URL(string: "\(Self.scheme)://open/\(section.rawValue)")!
        case .markHabitDone(let id): URL(string: "\(Self.scheme)://habit/\(id.uuidString)/done")!
        case .github: URL(string: "\(Self.scheme)://github")!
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
        case "habit" where path.count == 2 && path[1] == "done":
            guard let id = UUID(uuidString: path[0]) else { return nil }
            self = .markHabitDone(id)
        case "github" where path.isEmpty:
            self = .github
        default:
            return nil
        }
    }
}
