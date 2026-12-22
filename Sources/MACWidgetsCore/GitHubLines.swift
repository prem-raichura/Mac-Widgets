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
    public private(set) var streak: String?
    public private(set) var week: String?

    public static func make(stage: GitHubStage, activity: GitHubActivity?, goal: GitHubGoal, firstWeekday: Int, isAvailable: Bool, isConnecting: Bool,
                            isAskingMac: Bool, isSyncing: Bool, signInProblem: String?, problem: String?, at date: Date, locale: Locale = .current) -> GitHubLines {
        var lines = GitHubLines()
        guard isAvailable else {
            lines.hero = LiveLine("This copy of the app has no GitHub ID.", detail: "The README explains how to add one.")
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
            if streak > 1 { lines.streak = "\(streak) days\(streak >= max(300, counts.knownDays) ? " or more" : "") in a row with contributions." }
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
            return LiveLine("Your GitHub sign-in has ended.", detail: activity.map { _ in "The last counts stay until you connect again." },
                            action: .reconnectGitHub, isProblem: true)
        case .waiting: return nil
        case .connected:
            if hasCounts { return nil }
            if let problem, !isSyncing { return LiveLine(problem, action: .syncGitHub, isProblem: true) }
            return LiveLine(activity == nil ? "Getting your first counts." : "Getting today’s counts.")
        }
    }
}
