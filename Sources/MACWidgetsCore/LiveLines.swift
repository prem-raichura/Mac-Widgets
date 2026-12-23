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

/// What VoiceOver hears of the problems of a line. A page left open tries again by itself, and the same words again are no news.
public struct ProblemNews: Sendable {
    private var said: String?

    public init() {}

    /// The text to announce, if any. Nil says that there is no problem at the moment.
    public mutating func next(_ problem: String?) -> String? {
        guard let problem, problem != said else { return nil }
        said = problem
        return problem
    }

    /// Whoever pressed a button waits for its answer, also when it is the same.
    public mutating func pressed() { said = nil }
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
        case .syncGitHub: "Update now"
        case .openLockScreen: "Open Lock screen"
        case .openNotifications: "Open System Settings"
        case .connectAgain: "Reconnect GitHub"
        case .stopGitHub: "Stop"
        case .openGitHubAccess: "Open GitHub settings"
        }
    }
}
