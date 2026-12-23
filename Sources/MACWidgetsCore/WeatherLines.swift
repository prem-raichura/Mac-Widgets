import Foundation

/// What the Weather page shows and says. Hours and days are the city's, the time of the last answer is this Mac's.
public struct WeatherLines: Equatable, Sendable {
    /// One of the next hours or days.
    public struct Slot: Equatable, Sendable {
        /// "17:00" or "Wed".
        public let title: String
        public let value: String
        public let symbol: String
        public let spoken: String
    }

    /// Nil while there is weather for the city.
    public private(set) var hero: LiveLine?
    public private(set) var note: LiveLine?
    public private(set) var degrees: String?
    public private(set) var sentence: String?
    public private(set) var symbol: String?
    public private(set) var spoken: String?
    public private(set) var hours: [Slot] = []
    public private(set) var days: [Slot] = []
    /// Nil when the note says it already.
    public private(set) var updated: String?

    public static func make(settings: WeatherSettings, weather: Weather?, problem: WeatherProblem?, isLoading: Bool, at date: Date,
                            calendar: Calendar = .current, locale: Locale = .current) -> WeatherLines {
        var lines = WeatherLines()
        guard let place = settings.place else {
            lines.hero = LiveLine("No city yet.", action: .chooseCity)
            return lines
        }
        let ofCity = weather.flatMap { $0.isFor(place) ? $0 : nil }
        guard let weather = ofCity.flatMap({ $0.isOver(at: date) ? nil : $0.converted(to: settings.unit) }) else {
            lines.hero = waiting(for: place, last: ofCity?.fetchedAt, problem: problem, isLoading: isLoading, at: date, calendar: calendar, locale: locale)
            return lines
        }
        var city = calendar
        city.timeZone = TimeZone(identifier: weather.timezone) ?? calendar.timeZone
        let now = weather.now(at: date), condition = WeatherCondition(code: now.code)
        let today = weather.days(from: date).first.flatMap { day in
            Weather.wholeDegrees(day.high).flatMap { high in Weather.wholeDegrees(day.low).map { (high: high, low: $0) } }
        }
        let where_ = condition.isKnown ? "\(condition.name) in \(place.name)." : "In \(place.name)."
        let degrees = Weather.wholeDegrees(now.temperature)
        lines.degrees = degrees.map { "\($0)°" } ?? "–°"
        lines.symbol = condition.symbol(isDay: now.isDay)
        lines.sentence = where_ + (today.map { " High \($0.high)°, low \($0.low)°." } ?? "")
        lines.spoken = (degrees.map { "\($0) \(abs($0) == 1 ? "degree" : "degrees") \(settings.unit.name). " } ?? "") + where_ + (today.map { " High \($0.high), low \($0.low)." } ?? "")
        lines.hours = hours(weather, at: date, calendar: city, locale: locale)
        lines.days = days(weather, at: date, calendar: city, locale: locale)
        let time = moment(weather.fetchedAt, seenFrom: date, calendar: calendar, locale: locale)
        if weather.isStale(at: date) {
            lines.note = LiveLine([problem.map(words), "This is the weather from \(time)."].compactMap { $0 }.joined(separator: " "), action: .tryWeather, isProblem: true)
        } else {
            lines.updated = "Updated \(time)"
            // Without a connection for a moment, nothing is wrong yet.
            if problem == .unsaved { lines.note = LiveLine(words(.unsaved), isProblem: true) }
        }
        return lines
    }

    public static func words(_ problem: WeatherProblem) -> String {
        switch problem {
        case .offline: "No internet connection."
        case .service: "Open-Meteo is not answering."
        case .unreadable: "The weather could not be read."
        case .unsaved: "Your widgets could not get this weather. Check that your disk has free space."
        }
    }

    private static func waiting(for place: WeatherPlace, last: Date?, problem: WeatherProblem?, isLoading: Bool, at date: Date,
                                calendar: Calendar, locale: Locale) -> LiveLine {
        if isLoading { return LiveLine("Getting the weather for \(place.name).") }
        if let last {
            let day = Day(last, calendar: calendar).short(today: Day(date, calendar: calendar), locale: locale)
            return LiveLine("No weather since \(day).", detail: problem.map(words), action: .tryWeather, isProblem: true)
        }
        return problem.map { LiveLine(words($0), action: .tryWeather, isProblem: true) } ?? LiveLine("No weather for \(place.name) yet.", action: .tryWeather)
    }

    /// In about 3, 6 and 9 hours. At the end of the forecast, the hour that is left.
    private static func hours(_ weather: Weather, at date: Date, calendar: Calendar, locale: Locale) -> [Slot] {
        let coming = weather.hours(after: date, count: 9)
        let chosen = coming.count > 2 ? [2, 5, 8].filter { $0 < coming.count }.map { coming[$0] } : Array(coming.prefix(1))
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        let isShort = [.oneToTwelve, .zeroToEleven].contains(locale.hourCycle)
        return chosen.compactMap { hour in
            guard let degrees = Weather.wholeDegrees(hour.temperature) else { return nil }
            let title = hour.time.formatted(isShort ? style.hour() : style.hour().minute()), condition = WeatherCondition(code: hour.code)
            return Slot(title: title, value: "\(degrees)°", symbol: condition.symbol(isDay: hour.isDay), spoken: "\(title), \(degrees) \(abs(degrees) == 1 ? "degree" : "degrees"), \(condition.name.lowercased())")
        }
    }

    private static func days(_ weather: Weather, at date: Date, calendar: Calendar, locale: Locale) -> [Slot] {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        return weather.days(from: date).dropFirst().prefix(3).compactMap { day in
            guard let high = Weather.wholeDegrees(day.high), let low = Weather.wholeDegrees(day.low) else { return nil }
            let condition = WeatherCondition(code: day.code), noon = day.noon
            return Slot(title: noon.formatted(style.weekday(.abbreviated)), value: "\(high)° / \(low)°", symbol: condition.symbol(isDay: true),
                        spoken: "\(noon.formatted(style.weekday(.wide))), high \(high), low \(low), \(condition.name.lowercased())")
        }
    }

    /// "14:05", or "Mon 21 Dec, 14:05" on another day.
    private static func moment(_ moment: Date, seenFrom date: Date, calendar: Calendar, locale: Locale) -> String {
        // Written like the next hours: the short style of macOS would say 9:35 next to 09:00.
        let time = moment.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).hour().minute())
        let day = Day(moment, calendar: calendar), today = Day(date, calendar: calendar)
        return day == today ? time : "\(day.short(today: today, locale: locale)), \(time)"
    }
}

extension Moon {
    /// The next new or full moon, whichever comes first, and the days until then. From the full moon on, that is the new one.
    public func upcoming(from date: Date) -> (kind: Kind, days: Int) {
        let kind: Kind = !isWaxing || phase == .full ? .new : .full
        return (kind, Day(date).days(to: Day(kind == .new ? nextNew : nextFull)))
    }

    /// "Waxing gibbous, full moon in 3 days".
    public func line(at date: Date) -> String {
        let (kind, days) = upcoming(from: date), next = kind == .new ? Phase.new : .full
        let when = switch days {
        case ...0: "today"
        case 1: "tomorrow"
        default: "in \(days) days"
        }
        return phase == next ? "\(next.name) \(when)" : "\(phase.name), \(next.name.lowercased()) \(when)"
    }
}
