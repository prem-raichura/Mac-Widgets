import Foundation

/// What the Focus page and the floating timer say (D-022).
public enum FocusLines {
    public static func sentence(_ data: AppData, at date: Date) -> PageLine {
        let settings = data.focusSettings, timer = data.focusTimer.settled(at: date, settings: settings)
        let title = data.focusGoalTitle.map(PageLine.shortened)
        let left = PageLine.Part.chip(clock(timer, settings, at: date), timer.phase == .rest ? .peach : .accent)
        switch timer.phase {
        case .idle:
            return PageLine((title.map { [.words("Ready to focus on"), .goal($0), .words("for")] } ?? [.words("Ready to focus for")])
                + [.chip("\(settings.focusMinutes) min", .accent, after: ".")])
        case .focus:
            let verb = timer.isPaused ? "Paused" : "Focusing"
            return PageLine((title.map { [.words("\(verb) on"), .goal($0, after: ".")] } ?? [.words("\(verb).")])
                + [.lineBreak, left, .words("left, then \(article(settings.restMinutes))"), .chip("\(settings.restMinutes) min", .peach), .words("break.")])
        case .rest:
            return PageLine([.words(timer.isPaused ? "Break paused." : "Break."), .lineBreak, left, .words("of rest left.")])
        }
    }

    /// What is told at the end of a session or break: what happened, and what comes next.
    public static func ending(_ event: FocusTimer.Event, _ settings: FocusSettings) -> (what: String, next: String) {
        switch event {
        case .focusDone: ("Session done", breakTime(settings.restMinutes))
        case .restDone: ("Break over", "Ready when you are.")
        }
    }

    public static func breakTime(_ minutes: Int) -> String { "Time for \(article(minutes)) \(minutes) min break." }

    /// "a 5", but "an 8". A break is at most 60 minutes long.
    private static func article(_ minutes: Int) -> String { [8, 11, 18].contains(minutes) ? "an" : "a" }

    /// "Session 2 of 4". The break after a session still belongs to it.
    public static func session(_ data: AppData, at date: Date) -> String {
        let settings = data.focusSettings, timer = data.focusTimer.settled(at: date, settings: settings)
        let done = timer.rounds(on: Day(date)), total = settings.sessionsPerRound
        let number = timer.phase == .rest && !timer.followsSkip ? max(done - 1, 0) % total + 1 : done % total + 1
        return "Session \(number) of \(total)"
    }

    /// How much of the session or break is over, from 0 to 1.
    public static func fraction(_ data: AppData, at date: Date) -> Double {
        let settings = data.focusSettings, timer = data.focusTimer.settled(at: date, settings: settings)
        guard timer.phase != .idle else { return 0 }
        return min(max(1 - left(timer, at: date) / timer.length(settings), 0), 1)
    }

    /// "18:42", or "1:30:00" from an hour on. The full length while nothing runs.
    public static func clock(_ timer: FocusTimer, _ settings: FocusSettings, at date: Date) -> String {
        clock(timer.phase == .idle ? Double(settings.focusMinutes) * 60 : left(timer, at: date))
    }

    private static func clock(_ time: Double) -> String {
        let seconds = Int(time.rounded(.up))
        let minutes = String(format: "%d:%02d", seconds / 60 % 60, seconds % 60)
        return seconds < 3600 ? minutes : String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }

    /// The clock at its longest in this session or break, so that its place does not change with every second.
    public static func widestClock(_ data: AppData, at date: Date) -> String {
        let settings = data.focusSettings, timer = data.focusTimer.settled(at: date, settings: settings)
        return timer.phase == .idle ? clock(timer, settings, at: date) : clock(max(timer.length(settings), left(timer, at: date)))
    }

    private static func left(_ timer: FocusTimer, at date: Date) -> Double {
        max(0, timer.remaining ?? timer.endsAt?.timeIntervalSince(date) ?? 0)
    }
}

extension AppData {
    /// The date or number that Focus is linked to. Nil when there is none, or it was deleted.
    public var focusGoalTitle: String? {
        guard let id = focusSettings.goal else { return nil }
        return dateGoals.first { $0.id == id }?.title ?? numberGoals.first { $0.id == id }?.title
    }
}
