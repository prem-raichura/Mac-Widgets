import CoreGraphics
import Foundation

/// One line about something that just happened, or that needs somebody (D-035).
public struct Notice: Identifiable, Equatable, Sendable {
    /// The one thing somebody can do about it.
    public enum Action: String, Equatable, Sendable {
        case undo, github, reconnect, update, startFocus, music

        public var title: String {
            switch self {
            case .undo: "Undo"
            case .github: "Allow access"
            case .reconnect: "Reconnect GitHub"
            case .update: "Update"
            case .startFocus: "Start focus"
            case .music: "Open Music"
            }
        }
    }

    public let id = UUID()
    public let text: String
    public var action: Action?
    /// Until somebody does something about it or sends it away. The others leave by themselves.
    public var stays: Bool
    /// Not for Nimbus: it has just celebrated something else.
    public var isQuiet: Bool

    public init(text: String, action: Action? = nil, stays: Bool = false, isQuiet: Bool = false) {
        self.text = text
        self.action = action
        self.stays = stays
        self.isQuiet = isQuiet
    }

    public var canUndo: Bool { action == .undo }

    /// A title short enough for one line.
    public static func name(_ title: String) -> String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.count <= 40 ? title : title.prefix(39).trimmingCharacters(in: .whitespaces) + "…"
    }
}

/// All notices there are. One shows at a time: what just happened goes before what waits.
public struct NoticeBoard: Equatable, Sendable {
    public private(set) var quick: Notice?
    /// Comes after an Undo, which nobody may lose to good news.
    private var next: Notice?
    public private(set) var waiting: [Notice] = []

    public init() {}

    public var shown: Notice? { quick ?? waiting.first }

    public mutating func add(_ notice: Notice) {
        if notice.stays {
            waiting.removeAll { $0.action == notice.action }
            // The end of a break is only worth something now.
            waiting.insert(notice, at: notice.action == .startFocus ? 0 : waiting.endIndex)
        } else if notice.isGoodNews, quick?.canUndo == true {
            next = notice
        } else {
            quick = notice
            next = nil
        }
    }

    public mutating func end(_ id: Notice.ID) {
        waiting.removeAll { $0.id == id }
        if quick?.id == id {
            quick = next
            next = nil
        }
    }

    /// What it was about has been settled elsewhere.
    public mutating func clear(_ action: Notice.Action) {
        waiting.removeAll { $0.action == action }
        if quick?.action == action, let id = quick?.id { end(id) }
    }
}

private extension Notice {
    var isGoodNews: Bool { action == nil }
}

/// Who tells a notice. Nimbus if it can, else the window, else the menu bar (D-035).
public enum NoticePlace: Equatable, Sendable {
    case nimbus, window, menuBar

    public static func of(_ notice: Notice, nimbusSpeaks: Bool, windowIsSeen: Bool) -> NoticePlace {
        if nimbusSpeaks, !notice.isQuiet { return .nimbus }
        return windowIsSeen ? .window : .menuBar
    }
}

/// Something worth celebrating (D-038): a goal reached, a round streak, the last focus session of a round.
public struct Win: Equatable, Sendable {
    public static let streaks: Set<Int> = [7, 30, 100, 365]
    /// Nimbus celebrates at most this often.
    public static let pause: TimeInterval = 600

    /// The same win is told once, also when somebody unticks and ticks again.
    public let id: String
    public let text: String

    /// What one change did. Something new on a list has not been reached.
    public static func first(from old: AppData, to new: AppData, on today: Day) -> Win? {
        for goal in new.numberGoals where goal.target > 0 && goal.current >= goal.target {
            guard let before = old.numberGoals.first(where: { $0.id == goal.id }), before.target == goal.target, before.current < before.target else { continue }
            return Win(id: "goal-\(goal.id)-\(goal.target)", text: "\(Notice.name(goal.title)) reached. Well done.")
        }
        for habit in new.habits where habit.doneDays.contains(today) {
            guard let before = old.habits.first(where: { $0.id == habit.id }), !before.doneDays.contains(today) else { continue }
            let streak = habit.streak(on: today)
            if streaks.contains(streak) { return Win(id: "streak-\(habit.id)-\(streak)", text: "\(streak) days of \(Notice.name(habit.title)). Proud of you.") }
        }
        let done = new.focusTimer.rounds(on: today), before = old.focusTimer.rounds(on: today)
        if done > before, done % new.focusSettings.sessionsPerRound == 0 {
            return Win(id: "focus-\(today)-\(done)", text: done == 1 ? "Your focus session is done. Well done." : "\(done) focus sessions done. Well done.")
        }
        return nil
    }
}

/// Where Nimbus's speech bubble goes, in screen coordinates with y upwards.
public struct BubblePlace: Equatable, Sendable {
    public let origin: CGPoint
    /// From the left edge of the bubble to the tip of its tail.
    public let tail: CGFloat
    public let isAbove: Bool

    /// `body` is Nimbus. The bubble goes off to the right, its tail near its left end. It stays on the screen, and its tail
    /// still points at Nimbus.
    public static func make(size: CGSize, body: CGRect, screen: CGRect, margin: CGFloat = 8, corner: CGFloat = 26, lead: CGFloat = 40) -> BubblePlace {
        let isAbove = body.maxY + size.height <= screen.maxY || body.minY - size.height < screen.minY
        let x = min(max(body.midX - min(lead, size.width / 2), screen.minX + margin), screen.maxX - margin - size.width)
        let y = isAbove ? min(body.maxY, screen.maxY - size.height) : body.minY - size.height
        return BubblePlace(origin: CGPoint(x: x.rounded(), y: y.rounded()), tail: min(max(body.midX - x, corner), size.width - corner), isAbove: isAbove)
    }
}

/// What the app knows about Nimbus on the desktop. Without Nimbus there, it does not speak.
public struct NimbusPresence: Equatable, Sendable {
    public var speaks = false
    public var isAsleep = false
    public var feeling = PetFeeling.relaxed

    public init(speaks: Bool = false, isAsleep: Bool = false, feeling: PetFeeling = .relaxed) {
        self.speaks = speaks
        self.isAsleep = isAsleep
        self.feeling = feeling
    }
}

/// The sentence next to Nimbus on its page (D-025).
public struct NimbusStatus: Equatable, Sendable {
    public let headline: String
    public let detail: String
    /// Hidden for one reason or another. The page then offers to show it.
    public let isHidden: Bool

    public static func make(_ pet: PetSettings, presence: NimbusPresence, isFocusing: Bool, at date: Date, calendar: Calendar = .current, locale: Locale = .current) -> NimbusStatus {
        func time(_ date: Date) -> String { date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).hour().minute()) }
        func time(_ hour: Int) -> String { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date).map(time) ?? "\(hour):00" }
        func hidden(_ why: String) -> NimbusStatus { NimbusStatus(headline: "\(pet.name) is resting.", detail: why, isHidden: true) }
        func here(_ state: String, _ detail: String) -> NimbusStatus { NimbusStatus(headline: "\(pet.name) is \(state).", detail: detail, isHidden: false) }

        if !pet.roams { return hidden("Hidden from the desktop.") }
        if pet.hidesWhileSharing { return hidden("Hidden by “Hide while I share my screen”.") }
        if let until = pet.hiddenUntil, until > date { return hidden("Hidden until \(time(until)).") }
        // In Quiet mode Nimbus takes no book out, and sleeps when it is time.
        let reads = isFocusing && pet.quietFocus && !pet.quietMode
        let schedule = pet.sleepSchedule, sleeps = pet.sleepsAtNight && schedule.start != schedule.end
        if sleeps, !reads, schedule.contains(calendar.component(.hour, from: date)) { return here("asleep", "Wakes at \(time(schedule.end)).") }
        let later = sleeps ? " Sleeps at \(time(schedule.start))." : ""
        if presence.isAsleep { return here("napping", "Wakes in a moment.") }
        if reads { return here("reading", "Quiet while you focus.") }
        if pet.quietMode { return here("quiet", "Quiet mode is on.") }
        return here(presence.feeling.word, "Watching you work.\(later)")
    }
}

extension PetFeeling {
    var word: String {
        switch self {
        case .relaxed: "content"
        case .happy, .affectionate: "happy"
        case .curious: "curious"
        case .surprised: "surprised"
        case .excited: "excited"
        case .tired: "sleepy"
        case .confused: "puzzled"
        case .concentrating: "busy"
        }
    }
}

public extension PetEvent {
    /// Nimbus feels these and keeps still. It celebrates the big ones, which the app tells it (D-038).
    var isOnlyFelt: Bool { [.habitDone, .allHabitsDone, .goalReached].contains(self) }
}
