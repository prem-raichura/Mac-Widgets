import Foundation

/// What GitHub reported for the connected account, as counts per day. It has a file of its own,
/// so that a sync can never touch the goals.
public struct GitHubActivity: Codable, Equatable, Sendable {
    public struct DayCount: Codable, Equatable, Sendable {
        public var day: Day
        /// Commits, pull requests, issues, reviews and private work together.
        public var contributions: Int
        /// GitHub's own shade for the day, from 0 for nothing to 4.
        public var level: Int
        /// Only known for the last two weeks.
        public var commits: Int

        public init(day: Day, contributions: Int, level: Int, commits: Int) {
            self.day = day
            self.contributions = contributions
            self.level = level
            self.commits = commits
        }
    }

    public var login: String
    public var days: [DayCount]
    public var syncedAt: Date
    /// The counts stay visible after the sign-in ended, with a request to connect again.
    public var needsReconnect: Bool
    /// Remembered here, because the sign-in that knows it may be gone when the person connects again.
    public var includesPrivate: Bool

    public init(login: String, days: [DayCount], syncedAt: Date, needsReconnect: Bool = false,
                includesPrivate: Bool = false) {
        self.login = login
        self.days = days
        self.syncedAt = syncedAt
        self.needsReconnect = needsReconnect
        self.includesPrivate = includesPrivate
    }

    /// From this moment the widgets say when the counts were updated.
    public var staleDate: Date { syncedAt.addingTimeInterval(6 * 3600) }

    public func isStale(at date: Date) -> Bool { date >= staleDate }

    /// What a widget has to say besides the counts. Nil while everything is current.
    public func status(at date: Date) -> String? {
        if needsReconnect { return "Reconnect GitHub" }
        guard isStale(at: date) else { return nil }
        let today = Day(date)
        let day = Day(syncedAt)
        return "Updated \(day == today ? syncedAt.formatted(date: .omitted, time: .shortened) : day.shortDate(seenFrom: today))"
    }

    public var total: Int { days.reduce(0) { $0 + $1.contributions } }

    /// Days in a row with a contribution. A new day does not end it before it is over. Commits would not do,
    /// because they are only known for the last two weeks.
    public func streak(on today: Day) -> Int {
        let active = Set(days.lazy.filter { $0.contributions > 0 }.map(\.day))
        var day = active.contains(today) ? today : today.adding(-1), count = 0
        while active.contains(day) {
            count += 1
            day = day.adding(-1)
        }
        return count
    }

    /// A streak as long as this may have begun earlier.
    public var knownDays: Int { Set(days.map(\.day)).count }

    public func progress(_ goal: GitHubGoal, on today: Day,
                         firstWeekday: Int = Calendar.current.firstWeekday) -> GitHubProgress {
        let counts = Dictionary(days.map { ($0.day, goal.measure == .commits ? $0.commits : $0.contributions) },
                                uniquingKeysWith: max)
        let first = today.adding(-((today.weekday - firstWeekday + 7) % 7))
        let week = (0..<7).map(first.adding)
        return GitHubProgress(goal: goal, today: counts[today] ?? 0, days: week,
                              bars: week.map { $0 <= today ? counts[$0] ?? 0 : nil })
    }
}

public struct GitHubGoal: Codable, Equatable, Sendable {
    /// GitHub reports private work only as a total, so it can count as a contribution but not as a commit.
    public enum Measure: String, Codable, CaseIterable, Sendable { case commits, contributions }

    public static let dailyRange = 1...50
    public static let weeklyRange = 1...200

    public var measure: Measure
    public var daily: Int { didSet { daily = Self.clamp(daily, Self.dailyRange) } }
    public var weekly: Int { didSet { weekly = Self.clamp(weekly, Self.weeklyRange) } }

    public init(measure: Measure = .commits, daily: Int = 3, weekly: Int = 15) {
        self.measure = measure
        self.daily = Self.clamp(daily, Self.dailyRange)
        self.weekly = Self.clamp(weekly, Self.weeklyRange)
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = GitHubGoal()
        self.init(measure: values.value(.measure, or: standard.measure),
                  daily: values.value(.daily, or: standard.daily), weekly: values.value(.weekly, or: standard.weekly))
    }

    private static func clamp(_ value: Int, _ range: ClosedRange<Int>) -> Int {
        min(range.upperBound, max(range.lowerBound, value))
    }
}

public struct GitHubProgress: Equatable, Sendable {
    public let goal: GitHubGoal
    public let today: Int
    public let days: [Day]
    /// One count for each of the seven days. Days that have not come yet are nil.
    public let bars: [Int?]

    public var week: Int { bars.reduce(0) { $0 + ($1 ?? 0) } }
    public var todayFraction: Double { min(1, Double(today) / Double(goal.daily)) }
    public var weekFraction: Double { min(1, Double(week) / Double(goal.weekly)) }
}

extension KeyedDecodingContainer {
    /// The saved value, or the standard one when the key is missing or holds something unknown.
    func value<T: Decodable>(_ key: Key, or standard: T) -> T {
        (try? decode(T.self, forKey: key)) ?? standard
    }
}

extension Store {
    public var gitHubURL: URL { directory.appending(path: "github.json") }

    /// Nil before the first sync, after disconnecting, and when the file is damaged. The next sync writes it again.
    public func loadGitHub() -> GitHubActivity? {
        (try? Data(contentsOf: gitHubURL)).flatMap { try? JSONDecoder().decode(GitHubActivity.self, from: $0) }
    }

    public func saveGitHub(_ activity: GitHubActivity) throws {
        // An old folder can only move here while this one does not exist yet.
        try migrateLegacyDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(activity).write(to: gitHubURL, options: .atomic)
    }

    public func deleteGitHub() throws {
        do { try FileManager.default.removeItem(at: gitHubURL) } catch CocoaError.fileNoSuchFile {}
    }
}
