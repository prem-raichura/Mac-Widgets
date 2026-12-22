import Foundation

/// What the Greeting widget says: "hi Prem [DEC|21] Mon / It's (clock) 10:43 and [22°C] / GATE in [47 days]".
public struct Greeting: Equatable, Sendable {
    /// "hi" and the first name, or "hi" alone.
    public let hello: String
    public let month: String
    public let day: Int
    public let weekday: String
    /// In the Mac's 12 or 24 hour clock, without AM or PM.
    public let time: String
    public let hands: ClockHands
    /// Nil without weather, or when it is old.
    public let weather: GreetingWeather?
    /// Nil with no focus and no goal ahead.
    public let third: GreetingThird?

    public static func make(name: String, data: AppData, weather: Weather?, at date: Date,
                            calendar: Calendar = .current, locale: Locale = .current) -> Greeting {
        let first = firstName(from: name)
        let parts = calendar.dateComponents([.day, .hour, .minute], from: date)
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        return Greeting(
            hello: first.isEmpty ? "hi" : "hi \(first)",
            month: date.formatted(style.month(.abbreviated)).uppercased(with: locale),
            day: parts.day ?? 1,
            weekday: date.formatted(style.weekday(.abbreviated)),
            time: date.formatted(style.hour(.defaultDigits(amPM: .omitted)).minute(.twoDigits)),
            hands: ClockHands(hour: parts.hour ?? 0, minute: parts.minute ?? 0),
            weather: weather.flatMap { weather in data.weather.place.flatMap { GreetingWeather(weather, at: date, for: $0) } },
            third: third(data, at: date, calendar: calendar))
    }

    /// The first word, so a long name never breaks the sentence.
    public static func firstName(from fullName: String) -> String {
        fullName.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
    }

    /// One picture a minute, from the next whole minute on.
    public static func minuteDates(from now: Date, hours: Int, calendar: Calendar = .current) -> [Date] {
        guard let next = calendar.nextDate(after: now, matching: DateComponents(second: 0), matchingPolicy: .nextTime)
        else { return [] }
        return (0..<hours * 60).map { next.addingTimeInterval(Double($0) * 60) }
    }

    /// The minutes, and the other moments that fall among them. A timeline that ends with its minutes is asked for
    /// again, so the clock never waits for a midnight a week away.
    public static func timelineDates(adding others: [Date], from now: Date, hours: Int, calendar: Calendar = .current) -> [Date] {
        let minutes = minuteDates(from: now, hours: hours, calendar: calendar)
        guard let last = minutes.last else { return others.sorted() }
        return Array(Set(minutes + others.filter { $0 <= last })).sorted()
    }

    /// The focus while it runs or waits, otherwise the nearest goal that has not passed.
    private static func third(_ data: AppData, at date: Date, calendar: Calendar) -> GreetingThird? {
        let timer = data.focusTimer
        if timer.phase == .focus, let left = timer.remaining ?? timer.endsAt.map({ $0.timeIntervalSince(date) }), left > 0 {
            return .focus(minutes: Int((left / 60).rounded(.up)))
        }
        let today = Day(date, calendar: calendar)
        let next = data.dateGoals.map { (goal: $0, days: today.days(to: $0.target)) }.filter { $0.days >= 0 }
            .min { ($0.days, $0.goal.title) < ($1.days, $1.goal.title) }
        return next.map { .goal(id: $0.goal.id, title: $0.goal.title, days: $0.days) }
    }
}

/// Angles in degrees, clockwise from 12.
public struct ClockHands: Equatable, Sendable {
    public let hourAngle: Double
    public let minuteAngle: Double

    public init(hour: Int, minute: Int) {
        hourAngle = Double(hour % 12) * 30 + Double(minute) * 0.5
        minuteAngle = Double(minute) * 6
    }
}

public struct GreetingWeather: Equatable, Sendable {
    /// "22°C", in the unit the weather came in.
    public let text: String
    public let symbol: String

    /// Nil when it is old, or still from the city before.
    init?(_ weather: Weather, at date: Date, for place: WeatherPlace) {
        guard weather.isFor(place), !weather.isStale(at: date) else { return nil }
        let now = weather.now(at: date)
        guard let degrees = Weather.wholeDegrees(now.temperature) else { return nil }
        text = "\(degrees)\(weather.unit.symbol)"
        symbol = WeatherCondition(code: now.code).symbol(isDay: now.isDay)
    }
}

extension Weather {
    /// "22°C, clear", for the chip on Today. Nil when it is old or from another city.
    public func words(at date: Date, for place: WeatherPlace?) -> String? {
        place.flatMap { GreetingWeather(self, at: date, for: $0) }.map { "\($0.text), \(WeatherCondition(code: now(at: date).code).name.lowercased())" }
    }
}

public enum GreetingThird: Equatable, Sendable {
    case goal(id: UUID, title: String, days: Int)
    case focus(minutes: Int)
}
