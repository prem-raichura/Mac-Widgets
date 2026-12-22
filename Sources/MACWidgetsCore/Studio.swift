import Foundation

/// Stable WidgetKit identifiers double as keys in the local preferences.
public enum StudioKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case heatmap = "goal-heatmap", study = "study-days", weekly = "weekly-target"
    case commits = "github-commits", contributions = "github-contributions"
    case song = "now-playing"
    case weather, moon, focus = "focus-timer"
    case moods = "year-in-pixels"
    case goal1 = "countdown.1", goal2 = "countdown.2", goal3 = "countdown.3"
    case habitMap = "habit-heatmap", streak = "habit", calendar = "habit-calendar"
    case number, milestone = "days-since", today, list = "goal-list", deadlines = "weekly-deadlines", year
    case greeting
    public var id: String { rawValue }
    public var isGitHub: Bool { self == .commits || self == .contributions }
    /// The widgets that show one main thing, and can read as one sentence.
    public var hasSentence: Bool {
        [.goal1, .goal2, .goal3, .milestone, .streak, .number, .weekly, .study, .today, .year,
         .commits, .song, .weather, .moon, .focus].contains(self)
    }
    /// Widgets that read the GitHub counts, and draw again after each sync.
    public var usesGitHub: Bool { isGitHub }
    public static let countdowns: [Self] = [.goal1, .goal2, .goal3]
    public var name: String {
        switch self {
        case .heatmap: "Goal Heatmap"
        case .study: "Study Days"
        case .weekly: "Weekly Target"
        case .commits: "GitHub Commits"
        case .contributions: "GitHub Contributions"
        case .song: "Now Playing"
        case .weather: "Weather"
        case .moon: "Moon"
        case .focus: "Focus"
        case .moods: "Year in Pixels"
        case .goal1: "Goal 1"
        case .goal2: "Goal 2"
        case .goal3: "Goal 3"
        case .habitMap: "Habit Heatmap"
        case .streak: "Habit streak"
        case .calendar: "Habit Calendar"
        case .number: "Number goal"
        case .milestone: "Days Since"
        case .today: "Today"
        case .greeting: "Greeting"
        case .list: "Goal list"
        case .deadlines: "Weekly Deadlines"
        case .year: "Year and month"
        }
    }
}

public struct WidgetLook: Codable, Equatable, Sendable {
    /// Mixed writes words by hand and numbers round (D-030).
    public enum Face: String, Codable, CaseIterable, Sendable { case mixed, system, rounded, serif, mono, caveat }
    public enum Weight: String, Codable, CaseIterable, Sendable { case regular, medium, bold }
    public enum Accent: String, Codable, CaseIterable, Sendable { case blue, teal, amber, rose, violet, graphite }
    public enum Surface: String, Codable, CaseIterable, Sendable { case plain, gradient, photo, theme, cover }
    public enum Motion: String, Codable, CaseIterable, Sendable { case roll, fade, off }
    public enum Cell: String, Codable, CaseIterable, Sendable { case squares, dots }
    public enum Position: String, Codable, CaseIterable, Sendable { case start, center, end }

    public var font: Face = .mixed
    public var weight: Weight = .regular
    public var accent: Accent = .blue
    public var background: Surface = .plain
    public var photo: UUID?
    public var position: Position = .center
    public static let dimmingRange = 0.55...0.90
    public var dim = 0.64
    public var motion: Motion = .roll
    public var shape: Cell = .squares
    public var spacing = 0.20
    /// Standard, or one sentence with chips for the widgets that offer it.
    public enum Layout: String, Codable, CaseIterable, Sendable { case standard, sentence }
    public var layout: Layout = .standard
    public init() {}

    /// Reads every setting on its own, so looks saved by older versions keep everything they had.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = WidgetLook()
        font = values.value(.font, or: standard.font)
        weight = values.value(.weight, or: standard.weight)
        accent = values.value(.accent, or: standard.accent)
        background = values.value(.background, or: standard.background)
        photo = (try? values.decodeIfPresent(UUID.self, forKey: .photo)) ?? nil
        position = values.value(.position, or: standard.position)
        dim = values.value(.dim, or: standard.dim)
        motion = values.value(.motion, or: standard.motion)
        shape = values.value(.shape, or: standard.shape)
        spacing = values.value(.spacing, or: standard.spacing)
        layout = values.value(.layout, or: standard.layout)
    }
}

public struct StudioSettings: Codable, Equatable, Sendable {
    private var styles: [String: WidgetLook] = [:]
    fileprivate var pins: [String: UUID] = [:]
    fileprivate var targets: [String: Int] = [:]
    public var study = StudyPlan()
    public enum WeekStart: String, Codable, CaseIterable, Sendable {
        case system, monday, sunday
        public var weekday: Int {
            switch self { case .monday: 2; case .sunday: 1; case .system: Calendar.current.firstWeekday }
        }
    }
    public var weekStart: WeekStart = .system
    public var showStudy = false
    public var showWeekly = false
    public var github = GitHubGoal()
    public var vibe = VibeSettings()
    /// Shown after "hi" in the Greeting widget. Nil until the app fills it from the Mac account once.
    public var greetingName: String?

    public init() {}

    /// Reads every setting on its own. Files from older versions miss the newer ones, and one value
    /// this version does not know must not reset the others.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = StudioSettings()
        styles = values.value(.styles, or: [String: Readable<WidgetLook>]()).compactMapValues(\.value)
        pins = values.value(.pins, or: standard.pins)
        targets = values.value(.targets, or: standard.targets)
        study = values.value(.study, or: standard.study)
        weekStart = values.value(.weekStart, or: standard.weekStart)
        showStudy = values.value(.showStudy, or: standard.showStudy)
        showWeekly = values.value(.showWeekly, or: standard.showWeekly)
        github = values.value(.github, or: standard.github)
        vibe = values.value(.vibe, or: standard.vibe)
        greetingName = (try? values.decodeIfPresent(String.self, forKey: .greetingName)) ?? nil
    }

    /// Nil instead of an error, so that one unreadable entry does not take the rest with it.
    private struct Readable<Value: Decodable>: Decodable {
        let value: Value?
        init(from decoder: any Decoder) throws { value = try? Value(from: decoder) }
    }

    /// How a widget without a style of its own looks.
    private func standardLook(_ kind: StudioKind, themed: Bool = true) -> WidgetLook {
        var look = WidgetLook()
        if kind == .song { look.background = .cover }
        if themed, vibe.shows(.widgets) { look.background = .theme }
        return look
    }

    /// The style of a widget. Without `themed`, a widget that has no style of its own looks as it does without a theme.
    public func look(_ kind: StudioKind, themed: Bool = true) -> WidgetLook {
        var value = styles[kind.rawValue] ?? standardLook(kind, themed: themed)
        // The theme as a background means the current theme, wherever it is switched on.
        if value.background == .theme, !themed || !vibe.shows(.widgets) { value.background = .plain }
        if value.background == .cover, kind != .song { value.background = .plain }
        let dimming = WidgetLook.dimmingRange
        value.dim = min(dimming.upperBound, max(dimming.lowerBound, value.dim))
        value.spacing = min(0.35, max(0.06, value.spacing))
        return value
    }
    public mutating func setLook(_ look: WidgetLook, for kind: StudioKind) {
        var style = look
        if style.background != .photo { style.photo = nil }
        styles[kind.rawValue] = style == standardLook(kind) ? nil : style
    }
    /// The switch "Cover behind the sentence" on the Music page. Nil where it would change nothing, or take a photo,
    /// a colour or a theme away that somebody chose.
    public var showsCoverBehindSentence: Bool? {
        let look = styles[StudioKind.song.rawValue] ?? standardLook(.song)
        guard look.layout == .sentence else { return nil }
        return switch look.background {
        case .cover: true
        case .plain: false
        case .gradient, .photo, .theme: nil
        }
    }

    public mutating func setCoverBehindSentence(_ shows: Bool) {
        guard showsCoverBehindSentence != nil else { return }
        var look = styles[StudioKind.song.rawValue] ?? standardLook(.song)
        look.background = shows ? .cover : .plain
        setLook(look, for: .song)
    }

    /// This with everything that `draft` changed since it was `opened`. What changed here in the meantime stays, and the
    /// theme is never the draft's.
    public func applying(_ draft: Self, openedAs opened: Self) -> Self {
        var next = self
        func merge<Value: Equatable>(_ path: WritableKeyPath<Self, [String: Value]>) {
            for key in Set(draft[keyPath: path].keys).union(opened[keyPath: path].keys) where draft[keyPath: path][key] != opened[keyPath: path][key] {
                next[keyPath: path][key] = draft[keyPath: path][key]
            }
        }
        func take<Value: Equatable>(_ path: WritableKeyPath<Self, Value>) {
            if draft[keyPath: path] != opened[keyPath: path] { next[keyPath: path] = draft[keyPath: path] }
        }
        merge(\.styles)
        merge(\.pins)
        merge(\.targets)
        take(\.study)
        take(\.weekStart)
        take(\.showStudy)
        take(\.showWeekly)
        take(\.github)
        take(\.greetingName)
        return next
    }

    public mutating func resetLook(_ kind: StudioKind) { styles[kind.rawValue] = nil }
    public var photos: Set<UUID> { Set(styles.values.compactMap(\.photo)) }
    public mutating func pin(_ id: UUID?, for kind: StudioKind) { pins[kind.rawValue] = id }
    public func pin(for kind: StudioKind) -> UUID? { pins[kind.rawValue] }
    public mutating func setTarget(_ n: Int, for id: UUID) { targets[id.uuidString] = min(7, max(1, n)) }
    /// The target only when somebody chose one.
    func chosenTarget(for id: UUID) -> Int? { targets[id.uuidString] }
    public func target(for id: UUID) -> Int { min(7, max(1, targets[id.uuidString] ?? 5)) }
}

public extension AppData {
    func countdown(_ slot: Int) -> DateGoal? {
        guard StudioKind.countdowns.indices.contains(slot) else { return nil }
        let pin = studio.pin(for: StudioKind.countdowns[slot])
        return dateGoals.first { $0.id == pin } ?? (dateGoals.indices.contains(slot) ? dateGoals[slot] : nil)
    }

    var mainGoal: DateGoal? { dateGoals.leading(studio.pin(for: .heatmap)).first }
    var studyGoal: DateGoal? { dateGoals.first { $0.id == studio.pin(for: .study) } ?? mainGoal }
    func selectedHabits(for kind: StudioKind) -> [Habit] {
        let pinned = studio.pin(for: kind)
        if kind == .habitMap, let habit = habits.first(where: { $0.id == pinned }) { return [habit] }
        return habits.leading(pinned)
    }

    mutating func cleanPins() {
        let valid = Set(habits.map(\.id) + dateGoals.map(\.id) + numberGoals.map(\.id) + milestones.map(\.id))
        studio.pins = studio.pins.filter { valid.contains($0.value) }
        let habitIDs = Set(habits.map { $0.id.uuidString })
        studio.targets = studio.targets.filter { habitIDs.contains($0.key) }
    }
}

public extension Array where Element: Identifiable, Element.ID == UUID {
    func leading(_ pin: UUID?) -> Self {
        guard let pin, let index = firstIndex(where: { $0.id == pin }), index > 0 else { return self }
        var copy = self
        let match = copy.remove(at: index)
        copy.insert(match, at: 0)
        return copy
    }
}
