/// What a Live page says when it has nothing to show, or when something is wrong: one sentence and at most one action (D-021).
/// With something to show, it is a line under the hero; without, it is the hero.
public struct LiveLine: Equatable, Sendable {
    public let text: String
    /// A quiet second line: what turning on does, or what else to know before the action.
    public let detail: String?
    public let action: LiveAction?
    public let isProblem: Bool

    public init(_ text: String, detail: String? = nil, action: LiveAction? = nil, isProblem: Bool = false) {
        self.text = text
        self.detail = detail
        self.action = action
        self.isProblem = isProblem
    }
}

public enum LiveAction: CaseIterable, Sendable {
    case turnOnMusic, tryMusic, chooseCity, tryWeather, connectGitHub, reconnectGitHub, allowGitHub, syncGitHub, openLockScreen, openNotifications
    /// The way out when macOS does not hand out the sign-in.
    case connectAgain
    case stopGitHub, openGitHubAccess

    public var title: String {
        switch self {
        case .turnOnMusic: "Turn on music"
        case .tryMusic, .tryWeather: "Try again"
        case .chooseCity: "Choose city"
        case .connectGitHub: "Connect GitHub"
        case .reconnectGitHub: "Reconnect GitHub"
        case .allowGitHub: "Allow access"
        case .syncGitHub: "Sync now"
        case .openLockScreen: "Open Lock screen"
        case .openNotifications: "Open System Settings"
        case .connectAgain: "Connect again"
        case .stopGitHub: "Stop"
        case .openGitHubAccess: "Open GitHub settings"
        }
    }
}
