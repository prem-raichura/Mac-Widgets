import Foundation

/// A widget said as one sentence: words, chips that stand out, and the widget's button.
public struct Sentence: Equatable, Sendable {
    public enum Tone: Equatable, Sendable { case accent, weather, urgent }

    public enum Part: Equatable, Sendable {
        case words(String)
        /// `after` is punctuation drawn against the chip, so a line never starts with it.
        case chip(String, symbol: String? = nil, tone: Tone = .accent, after: String = "")
        case button(String, symbol: String, link: DeepLink)
    }

    public let parts: [Part]
    /// What a click on the card opens: the same page as the Standard widget.
    public let opens: DeepLink

    public init(_ parts: [Part], opens: DeepLink = .open) {
        self.parts = parts
        self.opens = opens
    }

    /// The sentence as plain text, chips and buttons in brackets.
    public var text: String {
        parts.map {
            switch $0 {
            case .words(let words): words
            case .chip(let label, _, _, let after): "[\(label)]\(after)"
            case .button(let label, _, _): "[\(label)]"
            }
        }.joined(separator: " ")
    }

    /// The sentence as VoiceOver says it: no brackets, and no buttons, which are read on their own.
    public var spoken: String {
        parts.compactMap {
            switch $0 {
            case .words(let words): words
            case .chip(let label, _, _, let after): label + after
            case .button: nil
            }
        }.joined(separator: " ")
    }

    /// Which parts share a line: as many as fit, in order. A part wider than a line gets a line of its own.
    public static func rows(widths: [Double], maxWidth: Double, spacing: Double) -> [[Int]] {
        var rows: [[Int]] = [], current: [Int] = [], used = 0.0
        for (index, width) in widths.enumerated() {
            let needed = current.isEmpty ? width : used + spacing + width
            if !current.isEmpty && needed > maxWidth {
                rows.append(current)
                current = [index]
                used = width
            } else {
                current.append(index)
                used = needed
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }
}

/// What each widget says in the Sentence layout. Nil where the widget has no sentence, or shows a notice instead.
public enum Sentences {
    public static func make(_ kind: StudioKind, data: AppData, at date: Date, today: Day,
                            github: GitHubActivity?, song: Song?, weather: Weather?) -> Sentence? {
        guard let said = say(kind, data: data, at: date, today: today, github: github, song: song, weather: weather) else { return nil }
        return Sentence(said.parts, opens: opens(kind, data: data))
    }

    /// Extra pictures a sentence needs: a running focus says its minutes, so it is drawn again each minute until the rest ends.
    public static func refreshDates(_ kind: StudioKind, data: AppData, from now: Date) -> [Date] {
        guard kind == .focus, data.studio.look(.focus).layout == .sentence, let end = data.focusTimer.endsAt, end > now else { return [] }
        let last = data.focusTimer.phase == .focus ? end.addingTimeInterval(Double(data.focusSettings.restMinutes) * 60) : end
        let hours = max(1, Int((last.timeIntervalSince(now) / 3600).rounded(.up)))
        return Greeting.minuteDates(from: now, hours: hours).filter { $0 <= last }
    }

    private static func opens(_ kind: StudioKind, data: AppData) -> DeepLink {
        switch kind {
        case .goal1, .goal2, .goal3, .study: .show(.dates)
        case .milestone: .show(.milestones)
        case .number: .show(.numbers)
        case .today: .show(.today)
        // The Done chip marks the day; a click elsewhere opens the habits.
        case .streak: .show(.habits)
        // Like the Standard widget, which has no button: a click marks today.
        case .weekly: data.selectedHabits(for: .weekly).first.map { .markHabitDone($0.id) } ?? .show(.habits)
        case .commits: .vibe(.github)
        case .song: .vibe(.songs)
        case .weather, .moon: .vibe(.weather)
        case .focus: .vibe(.focus)
        default: .open
        }
    }

    private static func say(_ kind: StudioKind, data: AppData, at date: Date, today: Day,
                            github: GitHubActivity?, song: Song?, weather: Weather?) -> Sentence? {
        switch kind {
        case .goal1, .goal2, .goal3:
            guard let slot = StudioKind.countdowns.firstIndex(of: kind), let goal = data.countdown(slot) else { return nil }
            return Sentence(countdown(goal.title, goal.status(on: today)))
        case .milestone:
            guard let milestone = data.milestones.leading(data.studio.pin(for: .milestone)).first else { return nil }
            return Sentence([.chip(days(milestone.elapsed(on: today))), .words("since \(milestone.title)")])
        case .streak:
            guard let habit = data.selectedHabits(for: .streak).first else { return nil }
            let streak = habit.streak(on: today)
            let done = Sentence.Part.button(habit.doneDays.contains(today) ? "Done" : "Mark done", symbol: habit.doneDays.contains(today) ? "checkmark.circle.fill" : "circle",
                                            link: .markHabitDone(habit.id))
            return Sentence(streak > 0 ? [.chip(days(streak)), .words("of \(habit.title) in a row"), done]
                                       : [.words("No streak on \(habit.title) yet"), done])
        case .number:
            guard let goal = data.numberGoals.leading(data.studio.pin(for: .number)).first else { return nil }
            let unit = goal.unit.trimmingCharacters(in: .whitespaces)
            return Sentence([.chip("\(goal.current.short) of \(goal.target.short)"),
                             .words(unit.isEmpty ? "for \(goal.title)" : "\(unit) for \(goal.title)")])
        case .weekly:
            guard let habit = data.selectedHabits(for: .weekly).first else { return nil }
            let week = data.week(for: habit, on: today), count = "\(week.completed) of \(week.target)"
            return Sentence(week.remaining == 0 ? [.words("\(habit.title):"), .chip(count, after: ","), .words("target met")]
                                                : [.words("\(habit.title):"), .chip(count), .words(week.target == 1 ? "day this week" : "days this week")])
        case .study:
            guard let goal = data.studyGoal else { return nil }
            guard goal.target > today else { return Sentence(countdown(goal.title, goal.status(on: today))) }
            let left = data.studio.study.remaining(for: goal, on: today)
            return Sentence([.chip("\(left)"), .words("study \(left == 1 ? "day" : "days") left until \(goal.title)")])
        case .today:
            var parts: [Sentence.Part] = []
            let next = data.deadlines(from: today).first
            if !data.habits.isEmpty {
                parts += [.chip("\(data.completedHabits(on: today)) of \(data.habits.count)"), .words(next == nil ? "habits done" : "habits done,")]
            }
            if let next { parts += upcoming(next.title, in: today.days(to: next.date)) }
            return Sentence(parts.isEmpty ? [.words("Nothing due today")] : parts)
        case .year:
            let year = YearProgress(on: today)
            return Sentence([.chip(days(year.daysLeftInYear)), .words("left in \(today.year),"),
                             .chip("\(year.yearFraction.wholePercent)%"), .words("gone")])
        case .commits:
            guard let github else { return nil }
            let progress = github.progress(data.studio.github, on: today, firstWeekday: data.studio.weekStart.weekday)
            let noun = data.studio.github.measure == .commits ? "commits" : "contributions"
            return Sentence([.chip("\(progress.today) of \(progress.goal.daily)"), .words("\(noun) today,"),
                             .chip("\(progress.week)"), .words("this week")])
        case .song:
            guard data.showsSongs, let song else { return nil }
            let playing = song.isPlaying(at: date)
            var parts: [Sentence.Part] = [.words(playing ? "Playing" : "Paused"), .chip(song.title)]
            if let artist = song.artist, !artist.isEmpty { parts.append(.words("by \(artist)")) }
            parts.append(.button(playing ? "Pause" : "Play", symbol: playing ? "pause.fill" : "play.fill", link: .song(.playPause)))
            return Sentence(parts)
        case .weather:
            guard let place = data.weather.place, let weather, weather.isFor(place) else { return nil }
            let now = weather.now(at: date)
            let degrees = Weather.wholeDegrees(now.temperature).map { "\($0)\(weather.unit.symbol)" } ?? "–°"
            let chip = Sentence.Part.chip(degrees, symbol: WeatherCondition(code: now.code).symbol(isDay: now.isDay), tone: .weather)
            guard let day = weather.days(from: date).first, let high = Weather.wholeDegrees(day.high), let low = Weather.wholeDegrees(day.low)
            else { return Sentence([chip, .words("in \(weather.place)")]) }
            return Sentence([chip, .words("in \(weather.place),"), .chip("\(high)° / \(low)°"), .words("today")])
        case .moon:
            let moon = Moon(at: date)
            let (kind, left) = moon.upcoming(from: date)
            let name = kind == .new ? "new moon" : "full moon"
            guard left > 0 else { return Sentence([.chip(name.prefix(1).uppercased() + name.dropFirst()), .words("tonight")]) }
            return Sentence([.chip(moon.phase.name, after: ","), .words("\(name) in"), .chip(days(left))])
        case .focus:
            let timer = data.focusTimer.settled(at: date, settings: data.focusSettings)
            let toggle = Sentence.Part.button(timer.phase == .idle ? "Start" : timer.isPaused ? "Resume" : "Pause",
                                              symbol: timer.phase != .idle && !timer.isPaused ? "pause.fill" : "play.fill", link: .focus(.toggle))
            let left = timer.remaining ?? timer.endsAt.map { $0.timeIntervalSince(date) } ?? 0
            let minutes = "\(max(1, Int((left / 60).rounded(.up)))) min"
            let parts: [Sentence.Part] = switch timer.phase {
            case .idle: [.words("Ready to focus"), toggle]
            case .focus: [.chip(minutes), .words("of focus left"), toggle]
            case .rest: [.chip(minutes), .words("of rest left"), toggle]
            }
            return Sentence(parts)
        default:
            return nil
        }
    }

    static func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }

    /// Close dates stand out in red.
    private static func tone(_ days: Int) -> Sentence.Tone { days <= 7 ? .urgent : .accent }

    private static func countdown(_ title: String, _ status: GoalStatus) -> [Sentence.Part] {
        switch status {
        case .upcoming(let left): [.words("\(title) is"), .chip(days(left), tone: tone(left)), .words("away")]
        case .today: [.words("\(title) is"), .chip("today", tone: .urgent)]
        case .past(let ago): [.words("\(title) was"), .chip(days(ago)), .words("ago")]
        }
    }

    private static func upcoming(_ title: String, in left: Int) -> [Sentence.Part] {
        left <= 0 ? [.words("\(title) is"), .chip("today", tone: .urgent)] : [.words("\(title) in"), .chip(days(left), tone: tone(left))]
    }
}

/// The chosen widgets of the lock screen, said in one go (D-031). Everybody near a locked Mac can read it, so it greets
/// without a name.
public enum LockSentence {
    /// More would be a text to read and no longer a glance.
    public static let most = 4

    /// `crowded` has no room in the sentence, and `silent` has nothing to say yet.
    public static func make(_ kinds: [StudioKind], data: AppData, at date: Date, today: Day, github: GitHubActivity?, weather: Weather?,
                            calendar: Calendar = .current) -> (sentence: Sentence, crowded: [StudioKind], silent: [StudioKind]) {
        var parts = [Sentence.Part.words("Good \(part(of: calendar.component(.hour, from: date))).")], said = 0, crowded: [StudioKind] = [], silent: [StudioKind] = []
        for kind in kinds {
            if let sentence = Sentences.make(kind, data: data, at: date, today: today, github: github, song: nil, weather: weather) {
                if said < most { parts += ended(sentence.parts); said += 1 } else { crowded.append(kind) }
            } else {
                silent.append(kind)
            }
        }
        return (Sentence(parts), crowded, silent)
    }

    /// Which of the chosen widgets are not in the sentence, and why.
    public static func hint(unsaid: [StudioKind], crowded: [StudioKind], silent: [StudioKind]) -> String {
        func names(_ kinds: [StudioKind]) -> String { kinds.map(\.name).formatted(.list(type: .and)) }
        var lines: [String] = []
        if !unsaid.isEmpty { lines.append("\(names(unsaid)) \(unsaid.count == 1 ? "has no sentence, so it is" : "have no sentence, so they are") not shown.") }
        if !crowded.isEmpty { lines.append("There is room for \(most) widgets. \(names(crowded)) \(crowded.count == 1 ? "is" : "are") not shown.") }
        if !silent.isEmpty { lines.append("\(names(silent)) \(silent.count == 1 ? "has" : "have") nothing to say yet.") }
        return lines.isEmpty ? "Your widgets read as one sentence." : lines.joined(separator: " ")
    }

    static func part(of hour: Int) -> String {
        switch hour {
        case 5..<12: "morning"
        case 12..<17: "afternoon"
        default: "evening"
        }
    }

    /// Without its buttons, which nobody may press on a locked Mac, and with a full stop.
    private static func ended(_ parts: [Sentence.Part]) -> [Sentence.Part] {
        var parts = parts.filter { if case .button = $0 { false } else { true } }
        switch parts.popLast() {
        case .words(let words): parts.append(.words(words + "."))
        case .chip(let label, let symbol, let tone, _): parts.append(.chip(label, symbol: symbol, tone: tone, after: "."))
        case .button, nil: break
        }
        return parts
    }
}
