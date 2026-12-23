import Foundation

/// A small glass tile of the lock screen: what it is about, and one value to read from across the room (D-031).
public struct LockTile: Equatable, Identifiable, Sendable {
    public let kind: StudioKind
    public let label: String
    public let value: String
    public var id: StudioKind { kind }

    public init(kind: StudioKind, label: String, value: String) {
        self.kind = kind
        self.label = label
        self.value = value
    }

    /// The tiles of `kinds`, in their order. A widget with nothing to say has none, and nothing is said twice.
    public static func all(_ kinds: [StudioKind], data: AppData, at date: Date, today: Day, github: GitHubActivity?, weather: Weather?) -> [LockTile] {
        var tiles: [LockTile] = []
        for tile in kinds.compactMap({ make($0, data: data, at: date, today: today, github: github, weather: weather) })
        where !tiles.contains(where: { $0.label == tile.label && $0.value == tile.value }) { tiles.append(tile) }
        return tiles
    }

    /// Nil when there is nothing to say yet.
    public static func make(_ kind: StudioKind, data: AppData, at date: Date, today: Day, github: GitHubActivity?, weather: Weather?) -> LockTile? {
        func tile(_ label: String, _ value: String) -> LockTile { LockTile(kind: kind, label: label, value: value) }
        func countdown(_ goal: DateGoal) -> LockTile { tile(goal.title, value(goal.status(on: today))) }
        switch kind {
        case .goal1, .goal2, .goal3: return StudioKind.countdowns.firstIndex(of: kind).flatMap(data.countdown).map(countdown)
        case .heatmap: return data.mainGoal.map(countdown)
        case .study:
            guard let goal = data.studyGoal else { return nil }
            guard goal.target > today else { return countdown(goal) }
            let left = data.studio.study.remaining(for: goal, on: today)
            return tile(goal.title, "\(left) study \(left == 1 ? "day" : "days")")
        case .list: return data.deadlines(from: today).first.map { tile($0.title, value(in: today.days(to: $0.date))) }
        case .deadlines:
            guard !data.dateGoals.isEmpty || !data.numberGoals.isEmpty else { return nil }
            let next = data.deadlines(from: today, days: 7).first
            return next.map { tile($0.title, value(in: today.days(to: $0.date))) } ?? tile("Next 7 days", "Nothing due")
        case .milestone:
            guard let milestone = data.milestones.leading(data.studio.pin(for: .milestone)).first else { return nil }
            return tile("Since \(milestone.title)", Sentences.days(milestone.elapsed(on: today)))
        case .streak:
            guard let habit = data.selectedHabits(for: .streak).first else { return nil }
            return tile(habit.title, "\(habit.streak(on: today))-day streak")
        case .weekly:
            guard let habit = data.selectedHabits(for: .weekly).first else { return nil }
            let week = data.week(for: habit, on: today)
            return tile("\(habit.title) this week", "\(week.completed) of \(week.target)")
        case .habitMap, .calendar: return data.habits.isEmpty ? nil : tile("Habits", "\(data.completedHabits(on: today)) of \(data.habits.count)")
        case .today:
            if !data.habits.isEmpty { return tile("Habits", "\(data.completedHabits(on: today)) of \(data.habits.count)") }
            return data.deadlines(from: today).first.map { tile($0.title, value(in: today.days(to: $0.date))) }
        case .number:
            guard let goal = data.numberGoals.leading(data.studio.pin(for: .number)).first else { return nil }
            return tile(goal.title, "\(goal.current.short) of \(goal.target.short)")
        case .year: return tile(String(today.year), "\(YearProgress(on: today).yearFraction.wholePercent)%")
        case .commits:
            guard let github else { return nil }
            let done = github.progress(data.studio.github, on: today, firstWeekday: data.studio.weekStart.weekday).today
            return tile(data.studio.github.measure == .commits ? "Commits" : "Contributions", "\(done) today")
        case .contributions: return github.map { tile("Contributions", $0.total.formatted()) }
        case .weather:
            guard let place = data.weather.place, let weather, weather.isFor(place), let degrees = Weather.wholeDegrees(weather.now(at: date).temperature) else { return nil }
            return tile("Weather", "\(degrees)°")
        case .moon:
            let (next, left) = Moon(at: date).upcoming(from: date), name = next == .new ? "New" : "Full"
            return tile("Moon", left > 0 ? "\(name) in \(Sentences.days(left))" : "\(name) tonight")
        case .focus:
            let timer = data.focusTimer.settled(at: date, settings: data.focusSettings)
            return timer.phase == .idle ? nil : tile(timer.phase == .focus ? "Focus" : "Break", timer.isPaused ? "Paused" : LockSentence.minutes(timer, at: date))
        case .moods: return data.mood(on: today).map { tile("Mood", $0.name) }
        case .song, .greeting: return nil
        }
    }

    private static func value(_ status: GoalStatus) -> String {
        switch status {
        case .upcoming(let left): Sentences.days(left)
        case .today: "Today"
        case .past(let ago): "\(Sentences.days(ago)) ago"
        }
    }

    private static func value(in left: Int) -> String { left <= 0 ? "Today" : Sentences.days(left) }
}

/// The glass of the tiles and the music pill. The app cannot blur what is behind it on the lock screen, so it stays thin, and
/// is only as dark as white words need over the brightest colour there.
public enum LockGlass {
    public static let value = RGBA(hex: 0xFFFFFF)
    public static let label = RGBA(hex: 0xFFFFFF, alpha: 0.86)
    public static let shineTop = RGBA(hex: 0xFFFFFF, alpha: 0.14)
    public static let shineBottom = RGBA(hex: 0xFFFFFF, alpha: 0.06)

    public static func tint(over backdrop: RGBA) -> RGBA {
        // Never thinner than this: snow falls behind it.
        for alpha in stride(from: 0.3, to: 1, by: 0.02) {
            let tint = RGBA(hex: 0x121722, alpha: alpha), surface = shineTop.over(tint.over(backdrop))
            if RGBA.contrast(label.over(surface), surface) >= 4.7 { return tint }
        }
        return RGBA(hex: 0x121722)
    }
}

/// The chosen widgets of the lock screen, said in one sentence after a greeting (D-031):
/// "Evening, Prem. GATE is 47 days away, and 3 of 4 habits are done."
public struct LockSentence: Equatable, Sendable {
    /// More would be a text to read and no longer a glance.
    public static let most = 4

    /// The only words written by hand.
    public let greeting: String
    public let parts: [Sentence.Part]
    /// No room for these in the sentence.
    public let crowded: [StudioKind]
    /// These have nothing to say yet.
    public let silent: [StudioKind]
    /// Another widget says the same.
    public let twice: [StudioKind]

    public var spoken: String { parts.isEmpty ? greeting : "\(greeting) \(Sentence(parts).spoken)" }

    public init(greeting: String, parts: [Sentence.Part], crowded: [StudioKind] = [], silent: [StudioKind] = [], twice: [StudioKind] = []) {
        self.greeting = greeting
        self.parts = parts
        self.crowded = crowded
        self.silent = silent
        self.twice = twice
    }

    /// `name` is nil when the lock screen shall not say it.
    public static func make(_ kinds: [StudioKind], name: String?, data: AppData, at date: Date, today: Day, github: GitHubActivity?, weather: Weather?,
                            calendar: Calendar = .current) -> LockSentence {
        var said: [[Sentence.Part]] = [], count = 0, crowded: [StudioKind] = [], silent: [StudioKind] = [], twice: [StudioKind] = []
        for kind in kinds {
            let clauses = clauses(kind, data: data, at: date, today: today, github: github, weather: weather), new = clauses.filter { !said.contains($0) }
            if clauses.isEmpty { silent.append(kind) } else if new.isEmpty { twice.append(kind) } else if count == most { crowded.append(kind) } else {
                said += new
                count += 1
            }
        }
        return LockSentence(greeting: greeting(name: name, hour: calendar.component(.hour, from: date)), parts: joined(said), crowded: crowded, silent: silent, twice: twice)
    }

    /// What one widget says, as a sentence of its own. Nil when it has nothing to say yet.
    public static func line(_ kind: StudioKind, data: AppData, at date: Date, today: Day, github: GitHubActivity?, weather: Weather?) -> String? {
        let clauses = clauses(kind, data: data, at: date, today: today, github: github, weather: weather)
        return clauses.isEmpty ? nil : Sentence(joined(clauses)).spoken
    }

    static func greeting(name: String?, hour: Int) -> String {
        let part = part(of: hour), name = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "Good \(part)." : "\(part.prefix(1).uppercased() + part.dropFirst()), \(name)."
    }

    static func part(of hour: Int) -> String {
        switch hour {
        case 5..<12: "morning"
        case 12..<17: "afternoon"
        default: "evening"
        }
    }

    static func minutes(_ timer: FocusTimer, at date: Date) -> String {
        let left = timer.remaining ?? timer.endsAt.map { $0.timeIntervalSince(date) } ?? 0
        return "\(max(1, Int((left / 60).rounded(.up)))) min"
    }

    // MARK: Words

    /// "A.", "A, and B." or "A, B, and C."
    private static func joined(_ clauses: [[Sentence.Part]]) -> [Sentence.Part] {
        clauses.enumerated().flatMap { index, clause in
            let isLast = index == clauses.count - 1
            return ended(index == 0 ? capitalized(clause) : isLast ? after("and", clause) : clause, with: isLast ? "." : ",")
        }
    }

    private static func capitalized(_ clause: [Sentence.Part]) -> [Sentence.Part] {
        guard case .words(let words)? = clause.first else { return clause }
        return [.words(words.prefix(1).uppercased() + words.dropFirst())] + clause.dropFirst()
    }

    private static func after(_ word: String, _ clause: [Sentence.Part]) -> [Sentence.Part] {
        guard case .words(let words)? = clause.first else { return [.words(word)] + clause }
        return [.words("\(word) \(words)")] + clause.dropFirst()
    }

    private static func ended(_ clause: [Sentence.Part], with mark: String) -> [Sentence.Part] {
        var clause = clause
        switch clause.popLast() {
        case .words(let words): clause.append(.words(words + mark))
        case .chip(let label, let symbol, let tone, _): clause.append(.chip(label, symbol: symbol, tone: tone, after: mark))
        case .button, nil: break   // Nothing can be pressed in this sentence.
        }
        return clause
    }

    /// What a widget has to say, each part able to stand between two commas.
    private static func clauses(_ kind: StudioKind, data: AppData, at date: Date, today: Day, github: GitHubActivity?, weather: Weather?) -> [[Sentence.Part]] {
        func countdown(_ goal: DateGoal?) -> [[Sentence.Part]] { goal.map { [Sentences.countdown($0.title, $0.status(on: today))] } ?? [] }
        func next(_ item: Deadline?) -> [[Sentence.Part]] {
            item.map { let left = today.days(to: $0.date); return [Sentences.countdown($0.title, left <= 0 ? .today : .upcoming(left))] } ?? []
        }
        var habits: [[Sentence.Part]] {
            data.habits.isEmpty ? [] : [[.chip("\(data.completedHabits(on: today)) of \(data.habits.count)", tone: .warm), .words(data.habits.count == 1 ? "habit is done" : "habits are done")]]
        }
        switch kind {
        case .goal1, .goal2, .goal3: return countdown(StudioKind.countdowns.firstIndex(of: kind).flatMap(data.countdown))
        case .heatmap: return countdown(data.mainGoal)
        case .study:
            guard let goal = data.studyGoal else { return [] }
            guard goal.target > today else { return countdown(goal) }
            let left = data.studio.study.remaining(for: goal, on: today)
            return [[.chip("\(left)"), .words("study \(left == 1 ? "day is" : "days are") left until \(goal.title)")]]
        case .list: return next(data.deadlines(from: today).first)
        case .deadlines:
            guard !data.dateGoals.isEmpty || !data.numberGoals.isEmpty else { return [] }
            let soon = next(data.deadlines(from: today, days: 7).first)
            return soon.isEmpty ? [[.words("nothing is due in the next 7 days")]] : soon
        case .milestone:
            guard let milestone = data.milestones.leading(data.studio.pin(for: .milestone)).first else { return [] }
            let past = milestone.elapsed(on: today)
            return [past > 0 ? [.words("\(milestone.title) was"), .chip(Sentences.days(past)), .words("ago")] : [.words("\(milestone.title) is"), .chip("today")]]
        case .streak:
            guard let habit = data.selectedHabits(for: .streak).first else { return [] }
            let streak = habit.streak(on: today)
            return [streak > 0 ? [.words("\(habit.title) has a streak of"), .chip(Sentences.days(streak), tone: .warm)] : [.words("\(habit.title) has no streak yet")]]
        case .weekly:
            guard let habit = data.selectedHabits(for: .weekly).first else { return [] }
            let week = data.week(for: habit, on: today)
            return [[.words("\(habit.title) is at"), .chip("\(week.completed) of \(week.target)", tone: .warm), .words(week.target == 1 ? "day this week" : "days this week")]]
        case .habitMap, .calendar: return habits
        case .today: return habits + next(data.deadlines(from: today).first)
        case .number:
            guard let goal = data.numberGoals.leading(data.studio.pin(for: .number)).first else { return [] }
            let unit = goal.unit.trimmingCharacters(in: .whitespaces), chip = Sentence.Part.chip("\(goal.current.short) of \(goal.target.short)")
            return [[.words("\(goal.title) is at"), chip] + (unit.isEmpty ? [] : [.words(unit)])]
        case .year: return [[.chip("\(YearProgress(on: today).yearFraction.wholePercent)%"), .words("of \(today.year) is gone")]]
        case .commits:
            guard let github else { return [] }
            let done = github.progress(data.studio.github, on: today, firstWeekday: data.studio.weekStart.weekday).today
            let noun = data.studio.github.measure == .commits ? "commit" : "contribution"
            return [[.words("you made"), .chip("\(done)"), .words("\(noun)\(done == 1 ? "" : "s") today")]]
        case .contributions: return github.map { [[.words("you made"), .chip($0.total.formatted()), .words("contributions in a year")]] } ?? []
        case .weather:
            guard let place = data.weather.place, let weather, weather.isFor(place) else { return [] }
            let now = weather.now(at: date)
            guard let degrees = Weather.wholeDegrees(now.temperature) else { return [] }
            return [[.words("it is"), .chip("\(degrees)\(weather.unit.symbol)", symbol: WeatherCondition(code: now.code).symbol(isDay: now.isDay), tone: .warm), .words("in \(weather.place)")]]
        case .moon:
            let (next, left) = Moon(at: date).upcoming(from: date), name = next == .new ? "new moon" : "full moon"
            return [left > 0 ? [.words("the \(name) is in"), .chip(Sentences.days(left))] : [.words("tonight is a"), .chip(name)]]
        case .focus:
            let timer = data.focusTimer.settled(at: date, settings: data.focusSettings), left = minutes(timer, at: date), noun = timer.phase == .focus ? "focus" : "break"
            guard timer.phase != .idle else { return [] }
            return [timer.isPaused ? [.words("your \(noun) is paused with"), .chip(left), .words("left")]
                                   : [.chip(left), .words("of \(noun) \(left == "1 min" ? "is" : "are") left")]]
        case .moods: return data.mood(on: today).map { [[.words("today feels"), .chip($0.name.lowercased(), tone: .warm)]] } ?? []
        case .song, .greeting: return []
        }
    }
}
