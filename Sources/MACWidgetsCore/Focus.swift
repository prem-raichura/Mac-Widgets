import Foundation

/// What the buttons of the focus widget do. One button starts, pauses and goes on.
public enum FocusAction: String, CaseIterable, Sendable { case toggle, skip, stop }

public struct FocusSettings: Codable, Equatable, Sendable {
    public static let focusRange = 5...120
    public static let restRange = 1...60
    public static let roundRange = 1...12

    public var focusMinutes = 25 { didSet { focusMinutes = Self.clamp(focusMinutes, Self.focusRange) } }
    public var restMinutes = 5 { didSet { restMinutes = Self.clamp(restMinutes, Self.restRange) } }
    /// How many sessions the page counts to before it starts again at 1.
    public var sessionsPerRound = 4 { didSet { sessionsPerRound = Self.clamp(sessionsPerRound, Self.roundRange) } }
    /// What the sessions are for: a date, or a number goal that grows by 1 with each finished session.
    public var goal: UUID?
    public var notifies = true
    /// The small timer in a corner of the screen while a session or break runs (D-022a).
    public var showsFloatingTimer = false

    /// The two usual lengths, and the saved one when it is another.
    public var usualSessions: [Int] { Set([25, 50, focusMinutes]).sorted() }
    /// Every length there is to choose, in steps that a menu can hold.
    public var allSessions: [Int] { Set(stride(from: 5, through: 120, by: 5)).union([focusMinutes]).sorted() }
    public var allBreaks: [Int] { Set(1...10).union(stride(from: 15, through: 60, by: 5)).union([restMinutes]).sorted() }

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = FocusSettings()
        focusMinutes = Self.clamp(values.value(.focusMinutes, or: standard.focusMinutes), Self.focusRange)
        restMinutes = Self.clamp(values.value(.restMinutes, or: standard.restMinutes), Self.restRange)
        sessionsPerRound = Self.clamp(values.value(.sessionsPerRound, or: standard.sessionsPerRound), Self.roundRange)
        goal = values.value(.goal, or: nil as UUID?)
        notifies = values.value(.notifies, or: standard.notifies)
        showsFloatingTimer = values.value(.showsFloatingTimer, or: standard.showsFloatingTimer)
    }

    private static func clamp(_ value: Int, _ range: ClosedRange<Int>) -> Int { min(max(value, range.lowerBound), range.upperBound) }
}

/// Focus, then a rest, then nothing until the next start. Only dates are kept, so it goes on while the app is closed.
public struct FocusTimer: Codable, Equatable, Sendable {
    public enum Phase: String, Codable, Sendable { case idle, focus, rest }
    public enum Event: Equatable, Sendable { case focusDone, restDone }

    public private(set) var phase = Phase.idle
    /// While it runs.
    public private(set) var endsAt: Date?
    /// While it is paused.
    public private(set) var remaining: TimeInterval?
    /// How long the session or break was when it began. Nil in files of older versions.
    private var fullLength: TimeInterval?
    /// True during a break that followed a skipped session, which was not counted.
    private var skipped: Bool?
    private var rounds = 0
    private var roundsDay: Day?

    public init() {}

    public var isPaused: Bool { remaining != nil }

    public func rounds(on day: Day) -> Int { roundsDay == day ? rounds : 0 }

    public var followsSkip: Bool { skipped ?? false }

    /// The whole session or break that runs. A new setting counts from the next one.
    public func length(_ settings: FocusSettings) -> TimeInterval {
        fullLength ?? Self.length(of: phase, settings)
    }

    private static func length(of phase: Phase, _ settings: FocusSettings) -> TimeInterval {
        Double(phase == .rest ? settings.restMinutes : settings.focusMinutes) * 60
    }

    private mutating func begin(_ phase: Phase, at date: Date, settings: FocusSettings) {
        let length = Self.length(of: phase, settings)
        self.phase = phase
        endsAt = date.addingTimeInterval(length)
        remaining = nil
        fullLength = length
        skipped = nil
    }

    public mutating func start(at date: Date, settings: FocusSettings) { begin(.focus, at: date, settings: settings) }

    public mutating func pause(at date: Date) {
        guard let end = endsAt else { return }
        remaining = max(0, end.timeIntervalSince(date))
        endsAt = nil
    }

    public mutating func resume(at date: Date) {
        guard let left = remaining else { return }
        endsAt = date.addingTimeInterval(left)
        remaining = nil
    }

    /// From focus to the rest, without counting the round. From the rest to the end.
    public mutating func skip(at date: Date, settings: FocusSettings) {
        guard phase == .focus else { return stop() }
        begin(.rest, at: date, settings: settings)
        skipped = true
    }

    public mutating func stop() {
        phase = .idle
        endsAt = nil
        remaining = nil
        fullLength = nil
        skipped = nil
    }

    /// Moves past every end that has come, in order.
    public mutating func settle(at date: Date, settings: FocusSettings) -> [Event] {
        var events: [Event] = []
        while let end = endsAt, end <= date {
            switch phase {
            case .focus:
                // Counted and moved on in one step, so a round is never counted twice.
                let day = Day(end)
                rounds = roundsDay == day ? rounds + 1 : 1
                roundsDay = day
                events.append(.focusDone)
                begin(.rest, at: end, settings: settings)
            case .rest:
                events.append(.restDone)
                stop()
            case .idle:
                endsAt = nil
            }
        }
        return events
    }

    /// What a widget shows at its own time, before the app has looked.
    public func settled(at date: Date, settings: FocusSettings) -> FocusTimer {
        var copy = self
        _ = copy.settle(at: date, settings: settings)
        return copy
    }
}

extension AppData {
    /// Counts every finished round once, for the chosen number goal too.
    public mutating func settleFocus(at date: Date) -> [FocusTimer.Event] {
        let events = focusTimer.settle(at: date, settings: focusSettings)
        if events.contains(.focusDone), let id = focusSettings.goal, let index = numberGoals.firstIndex(where: { $0.id == id }) {
            numberGoals[index].current += 1
        }
        return events
    }
}
