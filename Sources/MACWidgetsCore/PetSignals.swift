import Foundation

/// What Nimbus carries: an umbrella in the rain, nothing on a clear day.
public enum PetWeather: Equatable, Sendable {
    case clear, rain, snow

    /// Open-Meteo weather codes.
    public init(code: Int) {
        switch code {
        case 51...67, 80...82, 95...99: self = .rain
        case 71...77, 85...86: self = .snow
        default: self = .clear
        }
    }
}

/// Everything Nimbus notices, read once a second. Changes between two readings are its events.
public struct PetSignals: Equatable, Sendable {
    public var habitsDone, habitsTotal, goalsReached, commitsToday: Int
    public var songPlaying: Bool
    public var focus: FocusTimer.Phase
    public var paused: Bool
    /// Seconds left in a running focus.
    public var focusLeft: Double?
    public var feeling: MoodLevel?
    public var weather: PetWeather
    /// In °C, whatever unit the city's weather uses.
    public var temperature: Double?
    public var hour: Int
    public var snowTheme: Bool
    /// Seconds since the last key press or mouse move.
    public var awaySeconds: Double
    /// 0...1, nil without a battery.
    public var battery: Double?
    public var charging: Bool

    public init(habitsDone: Int, habitsTotal: Int, goalsReached: Int, commitsToday: Int, songPlaying: Bool, focus: FocusTimer.Phase, paused: Bool,
                focusLeft: Double?, feeling: MoodLevel?, weather: PetWeather, temperature: Double?, hour: Int, snowTheme: Bool, awaySeconds: Double,
                battery: Double?, charging: Bool) {
        self.habitsDone = habitsDone; self.habitsTotal = habitsTotal; self.goalsReached = goalsReached; self.commitsToday = commitsToday
        self.songPlaying = songPlaying; self.focus = focus; self.paused = paused; self.focusLeft = focusLeft; self.feeling = feeling
        self.weather = weather; self.temperature = temperature; self.hour = hour; self.snowTheme = snowTheme; self.awaySeconds = awaySeconds
        self.battery = battery; self.charging = charging
    }

    public static let awayAfter: Double = 300
    public var isNight: Bool { hour >= 23 || hour < 7 }
    /// The owner lets Nimbus sleep at night (Vibe › Pet). Not part of what is read; the app sets it.
    public var nightSleep = true
    /// Night, and sleeping at night is on.
    public var sleepsNow: Bool { nightSleep && sleepSchedule.contains(hour) }
    public var sleepSchedule = PetSleepSchedule()
    /// The app supplies these along with the power source.
    public var thermal = 0
    public var lowPower = false
    /// The Mac shows dark mode.
    public var dark = false
    public var quality: PetQuality.Level {
        PetQuality.choose(thermal: thermal, lowPower: lowPower, battery: battery, charging: charging)
    }
    /// Keep the sleepy reaction at 15% even though rendering gets lighter at 20%.
    public var energySaving: Bool { lowPower || thermal >= 2 || ((battery ?? 1) <= 0.15 && !charging) }
    /// A focus round that runs. A paused round is not focusing: Nimbus puts the book away.
    /// macOS Focus is on (told by the owner's Shortcuts automation). Not saved: a fresh start assumes it is off.
    public var macFocus = false
    public var isFocusing: Bool { (focus == .focus && !paused) || macFocus }
    private var allHabitsDone: Bool { habitsTotal > 0 && habitsDone >= habitsTotal }

    /// Most important first: focus, then goals and habits, commits, mood, music, presence, time, battery.
    public static func events(from old: PetSignals, to new: PetSignals) -> [PetEvent] {
        var events: [PetEvent] = []
        if old.focus != .focus && new.focus == .focus { events.append(.focusStarted) }
        if old.focus == .focus && new.focus == .focus, let left = new.focusLeft, left <= 60, (old.focusLeft ?? .infinity) > 60 { events.append(.focusEnding) }
        if old.focus == .focus && new.focus == .rest { events.append(.roundDone) }
        if old.focus != .rest && new.focus == .rest { events.append(.restStarted) }
        if new.allHabitsDone && !old.allHabitsDone && new.habitsDone > old.habitsDone { events.append(.allHabitsDone) }
        else if new.habitsDone > old.habitsDone { events.append(.habitDone) }
        if new.goalsReached > old.goalsReached { events.append(.goalReached) }
        if new.commitsToday > old.commitsToday { events.append(.commitsPushed) }
        if let feeling = new.feeling, feeling != old.feeling { events.append(feeling <= .bad ? .sadMood : feeling >= .good ? .goodMood : nil) }
        if !old.songPlaying && new.songPlaying { events.append(.songStarted) }
        if old.songPlaying && !new.songPlaying { events.append(.songStopped) }
        if old.awaySeconds < awayAfter && new.awaySeconds >= awayAfter { events.append(.wentAway) }
        if old.awaySeconds >= awayAfter && new.awaySeconds < 5 { events.append(.welcomeBack) }
        if !old.sleepsNow && new.sleepsNow { events.append(.bedtime) }
        if old.sleepsNow && !new.sleepsNow { events.append(.morning) }
        if old.hour < 21 && new.hour >= 21 && !new.isNight { events.append(.evening) }
        if (old.battery ?? 1) >= 0.2, let level = new.battery, level < 0.2, !new.charging { events.append(.lowBattery) }
        if !old.charging && new.charging { events.append(.charging) }
        if new.charging, (old.battery ?? 1) < 0.99, (new.battery ?? 0) >= 0.99 { events.append(.batteryFull) }
        if old.energySaving != new.energySaving { events.append(.energySaving(new.energySaving)) }
        if old.dark != new.dark { events.append(new.dark ? .darkMode : .lightMode) }
        return events
    }
}

public enum PetEvent: Equatable, Sendable {
    case focusStarted, focusEnding, roundDone, restStarted, habitDone, allHabitsDone, goalReached, commitsPushed, sadMood, goodMood,
         songStarted, songStopped, wentAway, welcomeBack, bedtime, morning, evening, lowBattery, charging
    // The Mac's own Events.
    case appLaunched, appQuit, batteryFull, energySaving(Bool), darkMode, lightMode, displayAdded, displayRemoved, settingsOpened, startup,
         longWork, appUpdated
}

extension Array where Element == PetEvent {
    fileprivate mutating func append(_ event: PetEvent?) { if let event { append(event) } }
}

extension AppData {
    public func petSignals(at date: Date, github: GitHubActivity?, songPlaying: Bool, weather: Weather?, awaySeconds: Double,
                           battery: Double?, charging: Bool, calendar: Calendar = .current) -> PetSignals {
        let today = Day(date, calendar: calendar), timer = focusTimer.settled(at: date, settings: focusSettings)
        let connected = github.flatMap { $0.needsReconnect ? nil : $0 }
        // Weather kept for another city does not count.
        // Nor does an answer older than a day; later than the answer, the forecast for the hour.
        let current = weather.flatMap { kept in self.weather.place.map(kept.isFor) == true && date.timeIntervalSince(kept.fetchedAt) <= 24 * 3600 ? kept : nil }
        let now = current.map { $0.now(at: date) }
        let left: Double? = timer.phase == .focus ? (timer.endsAt.map { $0.timeIntervalSince(date) } ?? timer.remaining) : nil
        return PetSignals(
            habitsDone: completedHabits(on: today), habitsTotal: habits.count,
            goalsReached: numberGoals.count { $0.target > 0 && $0.current >= $0.target },
            commitsToday: connected.map { $0.progress(studio.github, on: today).today } ?? 0,
            songPlaying: songPlaying, focus: timer.phase, paused: timer.isPaused, focusLeft: left, feeling: mood(on: today),
            weather: now.map { PetWeather(code: $0.code) } ?? .clear,
            temperature: current.flatMap { kept in now.map { kept.unit == .fahrenheit ? ($0.temperature - 32) * 5 / 9 : $0.temperature } },
            hour: calendar.component(.hour, from: date), snowTheme: studio.vibe.theme(on: today) == .snow,
            awaySeconds: awaySeconds, battery: battery, charging: charging)
    }
}
