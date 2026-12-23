import CoreGraphics
import Foundation

/// How big Nimbus is on the screen, in points.
public enum PetSize: String, Codable, CaseIterable, Sendable {
    case small, medium, large
    public var points: CGFloat { switch self { case .small: 64; case .medium: 88; case .large: 120 } }
}

public enum PetRange: String, Codable, Sendable { case oneDisplay, all }
public enum PetRest: String, Codable, Sendable { case anywhere, favourite, corner }
/// How much Nimbus says: everything, or only what somebody has to answer (D-051).
public enum PetChattiness: String, Codable, Sendable { case everything, needed }
public enum PetVisibility: String, Codable, Sendable { case always, contextual }

public struct PetSleepSchedule: Codable, Equatable, Sendable {
    public var start: Int
    public var end: Int

    public init(start: Int = 23, end: Int = 7) {
        self.start = start
        self.end = end
    }

    private enum CodingKeys: String, CodingKey { case start, end }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        if let hour = try? values.decode(Int.self, forKey: .start), (0...23).contains(hour) { start = hour }
        if let hour = try? values.decode(Int.self, forKey: .end), (0...23).contains(hour) { end = hour }
    }

    public func contains(_ hour: Int) -> Bool {
        start > end ? hour >= start || hour < end : hour >= start && hour < end
    }
}

public struct PetSettings: Codable, Equatable, Sendable {
    public static let standardName = "Nimbus"
    public static let longestName = 16

    private var storedName = PetSettings.standardName
    /// Nimbus walks on the screen while the app runs.
    public var roams = true
    public var size = PetSize.medium
    /// Nimbus sits and reads while you focus, instead of moving about.
    public var quietFocus = true
    /// Hidden for a while, from the menu bar panel.
    public var hiddenUntil: Date?
    /// A fixed look and shape; nil follows the situation.
    public var look: PetLook?
    public var shape: PetShape?
    /// Nimbus sleeps on the screen saver and the lock screen.
    public var sleepsOnSaver = true
    /// "Let Nimbus see the Dock and text cursor": the only switch that asks macOS for a permission (Accessibility). Off unless switched on.
    public var seesSystem = false
    /// Where Nimbus may go: Window tops, Widget tops, up Walls and under the Ceiling.
    public var usesWindows = true
    public var usesWidgets = true
    public var climbs = true
    /// "Show what Nimbus sees": its Room, Route and state drawn over the screen, for checking.
    public var showsWhatItSees = false
    /// Nimbus sleeps from 23:00 to 7:00. Off: it stays awake at night.
    public var sleepsAtNight = true
    /// Calm: lively at most about two minutes in every ten, which saves battery.
    public var calm = false
    /// How Nimbus arrives on another desktop; nil picks one at random, never the same twice in a row.
    public var entrance: PetEntrance?
    /// After 90 minutes of work without a break, Nimbus suggests a stretch. Off unless switched on.
    public var breakReminder = false
    /// "Hide while I share my screen": Nimbus is not shown at all while this is on (macOS gives no sure way to
    /// keep a window out of sharing and recordings, so it simply hides).
    public var hidesWhileSharing = false
    /// The app version seen at the last start: a newer one gets a small celebration, once.
    public var seenVersion: String?
    /// Nimbus's character (Vibe › Pet).
    public var personality = PetPersonality.curious
    public var movement = 1.0
    public var intensity = 1.0
    public var gravity = 1.0
    public var range = PetRange.all
    public var cursorPlay = true
    public var typingReactions = true
    public var appReactions = true
    public var sleepSchedule = PetSleepSchedule()
    public var sounds = false
    public var quietMode = false
    public var batterySaving = false
    public var privacyMode = false
    public var restingPlace = PetRest.anywhere
    public var visibility = PetVisibility.contextual
    public var chattiness = PetChattiness.everything
    /// A hop for a goal, a streak or the last focus session. The words come in either case.
    public var celebratesWins = true

    public var followsPointer: Bool { cursorPlay && !privacyMode && !quietMode }
    public var followsTyping: Bool { typingReactions && !privacyMode && !quietMode }
    public var followsApps: Bool { appReactions && !privacyMode && !quietMode }
    public var fallAcceleration: CGFloat { 2400 * gravity }

    /// Never empty, never too long.
    public var name: String {
        get { storedName }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            storedName = trimmed.isEmpty ? Self.standardName : String(trimmed.prefix(Self.longestName))
        }
    }

    public init() {}

    /// The same visibility rules apply on regular desktops and over full-screen apps.
    public func isShown(at date: Date, locked: Bool) -> Bool {
        roams && !locked && !hidesWhileSharing && (hiddenUntil.map { $0 <= date } ?? true)
    }

    private enum CodingKeys: String, CodingKey { case name, roams, size, quietFocus, hiddenUntil, look, shape, sleepsOnSaver, seesSystem, usesWindows, usesWidgets, climbs, showsWhatItSees, sleepsAtNight, calm, entrance, breakReminder, hidesWhileSharing, seenVersion, personality,
        movement, intensity, gravity, range, cursorPlay, typingReactions, appReactions, sleepSchedule, sounds, quietMode, batterySaving, privacyMode, restingPlace, visibility, chattiness, celebratesWins
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let saved: String = values.value(.name, or: Self.standardName)
        // "Mochi" was the default of a test build only; that pet is Nimbus now.
        name = saved == "Mochi" && !values.contains(.roams) ? Self.standardName : saved
        roams = values.value(.roams, or: true)
        size = values.value(.size, or: PetSize.medium)
        quietFocus = values.value(.quietFocus, or: true)
        hiddenUntil = try? values.decodeIfPresent(Date.self, forKey: .hiddenUntil)
        look = try? values.decodeIfPresent(PetLook.self, forKey: .look)
        shape = try? values.decodeIfPresent(PetShape.self, forKey: .shape)
        sleepsOnSaver = values.value(.sleepsOnSaver, or: true)
        seesSystem = values.value(.seesSystem, or: false)
        usesWindows = values.value(.usesWindows, or: true)
        usesWidgets = values.value(.usesWidgets, or: true)
        climbs = values.value(.climbs, or: true)
        showsWhatItSees = values.value(.showsWhatItSees, or: false)
        sleepsAtNight = values.value(.sleepsAtNight, or: true)
        calm = values.value(.calm, or: false)
        entrance = try? values.decodeIfPresent(PetEntrance.self, forKey: .entrance)
        breakReminder = values.value(.breakReminder, or: false)
        hidesWhileSharing = values.value(.hidesWhileSharing, or: false)
        seenVersion = try? values.decodeIfPresent(String.self, forKey: .seenVersion)
        personality = (try? values.decodeIfPresent(PetPersonality.self, forKey: .personality)) ?? .curious
        movement = min(1, max(0, values.value(.movement, or: 1.0)))
        intensity = min(1, max(0, values.value(.intensity, or: 1.0)))
        gravity = min(1.5, max(0.5, values.value(.gravity, or: 1.0)))
        range = values.value(.range, or: PetRange.all)
        cursorPlay = values.value(.cursorPlay, or: true)
        typingReactions = values.value(.typingReactions, or: true)
        appReactions = values.value(.appReactions, or: true)
        sleepSchedule = values.value(.sleepSchedule, or: PetSleepSchedule())
        sounds = values.value(.sounds, or: false)
        quietMode = values.value(.quietMode, or: false)
        batterySaving = values.value(.batterySaving, or: false)
        privacyMode = values.value(.privacyMode, or: false)
        restingPlace = values.value(.restingPlace, or: PetRest.anywhere)
        visibility = values.value(.visibility, or: PetVisibility.contextual)
        chattiness = values.value(.chattiness, or: PetChattiness.everything)
        celebratesWins = values.value(.celebratesWins, or: true)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(name, forKey: .name)
        try values.encode(roams, forKey: .roams)
        try values.encode(size, forKey: .size)
        try values.encode(quietFocus, forKey: .quietFocus)
        try values.encodeIfPresent(hiddenUntil, forKey: .hiddenUntil)
        try values.encodeIfPresent(look, forKey: .look)
        try values.encodeIfPresent(shape, forKey: .shape)
        try values.encode(sleepsOnSaver, forKey: .sleepsOnSaver)
        try values.encode(seesSystem, forKey: .seesSystem)
        try values.encode(usesWindows, forKey: .usesWindows)
        try values.encode(usesWidgets, forKey: .usesWidgets)
        try values.encode(climbs, forKey: .climbs)
        try values.encode(showsWhatItSees, forKey: .showsWhatItSees)
        try values.encode(sleepsAtNight, forKey: .sleepsAtNight)
        try values.encode(calm, forKey: .calm)
        try values.encodeIfPresent(entrance, forKey: .entrance)
        try values.encode(breakReminder, forKey: .breakReminder)
        try values.encode(hidesWhileSharing, forKey: .hidesWhileSharing)
        try values.encodeIfPresent(seenVersion, forKey: .seenVersion)
        try values.encode(personality, forKey: .personality)
        try values.encode(movement, forKey: .movement)
        try values.encode(intensity, forKey: .intensity)
        try values.encode(gravity, forKey: .gravity)
        try values.encode(range, forKey: .range)
        try values.encode(cursorPlay, forKey: .cursorPlay)
        try values.encode(typingReactions, forKey: .typingReactions)
        try values.encode(appReactions, forKey: .appReactions)
        try values.encode(sleepSchedule, forKey: .sleepSchedule)
        try values.encode(sounds, forKey: .sounds)
        try values.encode(quietMode, forKey: .quietMode)
        try values.encode(batterySaving, forKey: .batterySaving)
        try values.encode(privacyMode, forKey: .privacyMode)
        try values.encode(restingPlace, forKey: .restingPlace)
        try values.encode(visibility, forKey: .visibility)
        try values.encode(chattiness, forKey: .chattiness)
        try values.encode(celebratesWins, forKey: .celebratesWins)
    }
}

/// How the pet feels. There is no sad pet: a slow day only makes it calm.
public enum PetMood: String, Codable, Sendable { case asleep, calm, happy, celebrating }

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
