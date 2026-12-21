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

    /// Links that change something carry the app's own key, so that another app or a web page cannot press those
    /// buttons. Opening a page, and the Shortcuts links for Nimbus's Focus that people copy from the app, need none.
    public var needsKey: Bool {
        switch self {
        case .markHabitDone, .song, .focus, .mood: true
        case .open, .show, .vibe, .studio, .petFocus: false
        }
    }

    /// The link with this Mac's key where it needs one.
    public var url: URL { url(key: needsKey ? LinkKey.current() : nil) }

    public func url(key: String?) -> URL {
        guard needsKey, let key, var parts = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return base }
        parts.queryItems = [URLQueryItem(name: "key", value: key)]
        return parts.url ?? base
    }

    /// The link when it may be followed: one that changes something must carry `key`, the app's own.
    public init?(url: URL, trusting key: String?) {
        guard let link = DeepLink(url: url) else { return nil }
        if link.needsKey {
            let given = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "key" }?.value
            guard let key, let given, LinkKey.matches(given, key) else { return nil }
        }
        self = link
    }

    private var base: URL {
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

/// A secret made once on each Mac and kept in the app's folder. The widgets can read it; another app in its sandbox,
/// or a web page, cannot. Links that change something carry it.
public enum LinkKey {
    static let fileName = "link-key"
    private static let lock = NSLock()
    nonisolated(unsafe) private static var known: [String: String] = [:]

    /// The key the app made, or nil before the app has run once.
    public static func current(in directory: URL = Store.defaultDirectory) -> String? {
        if let key = lock.withLock({ known[directory.path] }) { return key }
        guard let text = try? String(contentsOf: directory.appending(path: fileName), encoding: .utf8), isWellFormed(text) else {
            return nil
        }
        lock.withLock { known[directory.path] = text }
        return text
    }

    /// Made by the app when there is none yet, readable only by the person who uses the Mac from the first moment.
    /// Nil while an old GoalWidgets folder still waits to be moved into `directory`.
    @discardableResult
    public static func prepare(in directory: URL = Store.defaultDirectory) throws -> String? {
        if let key = current(in: directory) { return key }
        guard !Store(directory: directory).legacyDirectoryIsWaiting else { return nil }
        var generator = SystemRandomNumberGenerator()
        let key = (0..<32).map { _ in String(format: "%02x", UInt8.random(in: .min ... .max, using: &generator)) }.joined()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: fileName)
        try? FileManager.default.removeItem(at: file)   // A broken one.
        let handle = open(file.path, O_WRONLY | O_CREAT | O_EXCL, 0o600)
        guard handle >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(handle) }
        let bytes = Array(key.utf8)
        guard write(handle, bytes, bytes.count) == bytes.count else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        lock.withLock { known[directory.path] = key }
        return key
    }

    static func isWellFormed(_ text: String) -> Bool { text.utf8.count == 64 && text.allSatisfy(\.isHexDigit) }

    /// Takes as long for every wrong key, whichever character is wrong.
    static func matches(_ given: String, _ key: String) -> Bool {
        let a = Array(given.utf8), b = Array(key.utf8)
        guard a.count == b.count else { return false }
        return zip(a, b).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }
}
