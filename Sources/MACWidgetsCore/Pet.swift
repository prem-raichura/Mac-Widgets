import Foundation

public enum PetColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case cream, peach, mint, sky, lilac

    public var id: String { rawValue }
    public var name: String { rawValue.capitalized }
    public var hex: UInt32 {
        switch self {
        case .cream: 0xF4EAD5
        case .peach: 0xF6C7B0
        case .mint: 0xBFE6D3
        case .sky: 0xBFD8F2
        case .lilac: 0xD9CCF0
        }
    }
}

public struct PetSettings: Codable, Equatable, Sendable {
    public static let standardName = "Mochi"
    public static let longestName = 16

    private var storedName = PetSettings.standardName
    public var color = PetColor.cream

    /// Never empty, never too long for a widget.
    public var name: String {
        get { storedName }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            storedName = trimmed.isEmpty ? Self.standardName : String(trimmed.prefix(Self.longestName))
        }
    }

    public init() {}

    private enum CodingKeys: String, CodingKey { case name, color }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = values.value(.name, or: Self.standardName)
        color = values.value(.color, or: PetColor.cream)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(name, forKey: .name)
        try values.encode(color, forKey: .color)
    }
}

/// How the pet feels. There is no sad pet: a slow day only makes it calm.
public enum PetMood: String, Sendable { case asleep, calm, happy, celebrating }

/// What the pet knows about today. Everything comes from the data the app already keeps.
public struct PetDay: Equatable, Sendable {
    public var hour: Int
    public var habitsDone: Int
    public var habitsTotal: Int
    public var commits: Int
    /// Nil without GitHub.
    public var commitGoal: Int?
    public var focusRounds: Int
    public var isFocusing: Bool
    /// The mood logged for today.
    public var feeling: MoodLevel?
    public var countsContributions = false

    public init(hour: Int, habitsDone: Int, habitsTotal: Int, commits: Int, commitGoal: Int?, focusRounds: Int, isFocusing: Bool,
                feeling: MoodLevel?, countsContributions: Bool = false) {
        self.hour = hour
        self.habitsDone = habitsDone
        self.habitsTotal = habitsTotal
        self.commits = commits
        self.commitGoal = commitGoal
        self.focusRounds = focusRounds
        self.isFocusing = isFocusing
        self.feeling = feeling
        self.countsContributions = countsContributions
    }

    /// The pet falls asleep at 23:00 and wakes at 7:00. A widget draws again then, for the next week.
    public static func changeDates(from now: Date, calendar: Calendar = .current) -> [Date] {
        let today = Day(now, calendar: calendar)
        return (0...7).flatMap { offset -> [Date] in
            let start = today.adding(offset).startOfDay(calendar: calendar)
            // Clock hours, so that a day with a clock change still wakes at 7:00.
            return [7, 23].compactMap { calendar.date(bySettingHour: $0, minute: 0, second: 0, of: start) }
        }
        .filter { $0 > now }.prefix(14).map(\.self)
    }

    private var allHabitsDone: Bool { habitsTotal > 0 && habitsDone >= habitsTotal }
    private var commitGoalReached: Bool { commitGoal.map { commits >= $0 } ?? false }

    public var mood: PetMood {
        if (hour >= 23 || hour < 7) && !isFocusing { return .asleep }
        if allHabitsDone || commitGoalReached || focusRounds >= 4 { return .celebrating }
        if habitsDone > 0 || commits > 0 || focusRounds > 0 || isFocusing || (feeling.map { $0 >= .good } ?? false) { return .happy }
        return .calm
    }

    public var line: String {
        let work = countsContributions ? "contribution" : "commit"
        switch mood {
        case .asleep: return "Sleeping. Good night."
        case .celebrating:
            if allHabitsDone { return "All habits done today!" }
            if commitGoalReached { return "\(work.capitalized) goal reached!" }
            return "\(focusRounds) focus rounds today!"
        case .happy:
            if isFocusing { return "Focusing with you" }
            if habitsDone > 0 { return "\(habitsDone) of \(habitsTotal) habits done" }
            if commits > 0 { return "\(commits) \(work)\(commits == 1 ? "" : "s") today" }
            if focusRounds > 0 { return "\(focusRounds) focus round\(focusRounds == 1 ? "" : "s") today" }
            return "Glad you feel good"
        case .calm:
            return (feeling.map { $0 <= .bad } ?? false) ? "Here with you today" : "Ready when you are"
        }
    }
}

extension AppData {
    public func petDay(at date: Date, github: GitHubActivity?) -> PetDay {
        let today = Day(date), timer = focusTimer.settled(at: date, settings: focusSettings)
        let connected = github.flatMap { $0.needsReconnect ? nil : $0 }
        return PetDay(hour: Calendar.current.component(.hour, from: date), habitsDone: completedHabits(on: today), habitsTotal: habits.count,
                      commits: connected.map { $0.progress(studio.github, on: today).today } ?? 0,
                      commitGoal: connected.map { _ in studio.github.daily }, focusRounds: timer.rounds(on: today),
                      isFocusing: timer.phase == .focus && !timer.isPaused, feeling: mood(on: today),
                      countsContributions: studio.github.measure == .contributions)
    }
}
