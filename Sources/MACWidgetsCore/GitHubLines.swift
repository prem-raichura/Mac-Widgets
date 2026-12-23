import Foundation

/// Where the connection to GitHub stands.
public enum GitHubStage: Sendable {
    case off
    /// A code waits to be entered on GitHub. The page shows it instead of these lines.
    case waiting
    case connected
    /// macOS protects the saved sign-in from an updated app.
    case needsAccess
    case needsReconnect
}

/// What the GitHub page shows and says.
public struct GitHubLines: Equatable, Sendable {
    /// Nil while there are counts of today.
    public private(set) var hero: LiveLine?
    public private(set) var note: LiveLine?
    /// "3 commits today". Nil unless GitHub was asked today: older counts know nothing about it.
    public private(set) var today: String?
    /// "18-day streak. Target 2 a day."
    public private(set) var pace: String?
    public private(set) var week: String?

    public static func make(stage: GitHubStage, activity: GitHubActivity?, goal: GitHubGoal, firstWeekday: Int, isAvailable: Bool, isConnecting: Bool,
                            isAskingMac: Bool, isSyncing: Bool, signInProblem: String?, problem: String?, at date: Date, locale: Locale = .current) -> GitHubLines {
        var lines = GitHubLines()
        guard isAvailable else {
            lines.hero = LiveLine("This copy of the app has no GitHub ID.", detail: "CONTRIBUTING.md explains how to add one.")
            return lines
        }
        guard stage != .waiting else { return lines }

        let today = Day(date)
        let counts = activity.flatMap { Day($0.syncedAt) == today ? $0 : nil }
        if let counts {
            let progress = counts.progress(goal, on: today, firstWeekday: firstWeekday), streak = counts.streak(on: today)
            let unit = goal.measure == .commits ? "commit" : "contribution"
            lines.today = "\(progress.today.formatted(.number.locale(locale))) \(unit)\(progress.today == 1 ? "" : "s") today"
            lines.week = "\(progress.week.formatted(.number.locale(locale))) of \(goal.weekly) this week"
            // One day is no row, and a row as long as everything known may be longer.
            let row = streak < 2 ? nil : streak >= max(300, counts.knownDays) ? "A streak of \(streak) days or more." : "\(streak)-day streak."
            lines.pace = [row, "Target \(goal.daily.formatted(.number.locale(locale))) a day."].compactMap { $0 }.joined(separator: " ")
        }

        let refusal = signInProblem.map { LiveLine($0, isProblem: true) }
        guard let state = line(stage, activity, hasCounts: counts != nil, isConnecting: isConnecting, isAskingMac: isAskingMac, isSyncing: isSyncing, problem: problem) else {
            lines.note = refusal ?? problem.map { LiveLine($0, isProblem: true) }
            return lines
        }
        if counts == nil {
            lines.hero = state
            lines.note = refusal
        } else {
            // One line under the counts: what went wrong last, with the way back.
            lines.note = signInProblem.map { LiveLine($0, action: state.action, isProblem: true) } ?? state
        }
        return lines
    }

    /// Nil when connected with counts of today.
    private static func line(_ stage: GitHubStage, _ activity: GitHubActivity?, hasCounts: Bool, isConnecting: Bool, isAskingMac: Bool, isSyncing: Bool,
                             problem: String?) -> LiveLine? {
        if isAskingMac { return LiveLine("macOS is asking for your Mac password.") }
        if isConnecting { return LiveLine("Asking GitHub for a code.") }
        switch stage {
        case .off:
            return LiveLine("Connect GitHub to see your commits.", detail: "Reads public activity only, never your repositories.", action: .connectGitHub)
        case .needsAccess:
            return LiveLine("GitHub needs access again.", detail: "macOS asks for your Mac password.", action: .allowGitHub, isProblem: true)
        case .needsReconnect:
            return LiveLine("Your GitHub sign-in has ended.", detail: activity.map { _ in "The last counts stay until you reconnect." },
                            action: .reconnectGitHub, isProblem: true)
        case .waiting: return nil
        case .connected:
            if hasCounts { return nil }
            if let problem, !isSyncing { return LiveLine(problem, action: .syncGitHub, isProblem: true) }
            return LiveLine(activity == nil ? "Getting your first counts." : "Getting today’s counts.")
        }
    }

    /// "Updated 13:50", with the day when it was not today.
    public static func updated(_ moment: Date?, isSyncing: Bool, at date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        if isSyncing { return "Updating" }
        guard let moment else { return "Not updated yet" }
        let time = moment.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).hour().minute())
        let day = Day(moment, calendar: calendar), today = Day(date, calendar: calendar)
        return "Updated \(day == today ? time : "\(day.short(today: today, locale: locale)), \(time)")"
    }
}

/// The contributions of a year as columns of weeks, and how many they are together: the number GitHub shows as well.
public struct GitHubYear: Sendable {
    public let weeks: [[HabitGrid.Cell]]
    public let total: Int

    public init(_ activity: GitHubActivity, on today: Day, firstWeekday: Int) {
        let days = Dictionary(activity.days.map { ($0.day, $0) }, uniquingKeysWith: { $1 })
        // GitHub's year begins on a Sunday. When the weeks here begin on another day, its first days need one more column.
        let offset = (today.weekday - firstWeekday + 7) % 7, known = days.keys.min().map { $0.days(to: today) } ?? 0
        let count = min(54, max(53, (max(0, known - offset) + 6) / 7 + 1))
        weeks = HabitGrid(today: today, weeks: count, firstWeekday: firstWeekday) { Double(days[$0]?.level ?? 0) / 4 }.weeks
        total = weeks.joined().reduce(0) { $0 + ($1.fraction == nil ? 0 : days[$1.day]?.contributions ?? 0) }
    }

    public func words(locale: Locale = .current) -> String {
        "\(total.formatted(.number.locale(locale))) contribution\(total == 1 ? "" : "s") in a year"
    }
}
