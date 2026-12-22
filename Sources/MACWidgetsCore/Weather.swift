import Foundation

public enum TemperatureUnit: String, Codable, CaseIterable, Sendable {
    case celsius, fahrenheit

    public static var local: TemperatureUnit { Locale.current.measurementSystem == .us ? .fahrenheit : .celsius }
    public var symbol: String { self == .celsius ? "°C" : "°F" }
    public var name: String { self == .celsius ? "Celsius" : "Fahrenheit" }
}

/// A city from the search of Open-Meteo, which uses GeoNames.
public struct WeatherPlace: Codable, Equatable, Identifiable, Sendable {
    public let id: Int
    public let name: String
    public let region: String?
    public let country: String?
    public let latitude: Double
    public let longitude: Double
    public let timezone: String?

    public init(id: Int, name: String, region: String?, country: String?, latitude: Double, longitude: Double, timezone: String?) {
        self.id = id
        self.name = name
        self.region = region
        self.country = country
        self.latitude = latitude
        self.longitude = longitude
        self.timezone = timezone
    }

    /// Such as "Mumbai, Maharashtra, India".
    public var label: String {
        ([name] + [region, country].compactMap { $0 }.filter { !$0.isEmpty && $0 != name }).joined(separator: ", ")
    }
}

public struct WeatherSettings: Codable, Equatable, Sendable {
    /// Nothing is sent anywhere before a city is chosen.
    public var place: WeatherPlace?
    public var unit = TemperatureUnit.local

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        place = values.value(.place, or: nil as WeatherPlace?)
        unit = values.value(.unit, or: TemperatureUnit.local)
    }
}

public enum WeatherProblem: Error, Equatable, Sendable {
    /// This Mac has no connection.
    case offline
    /// Open-Meteo did not answer, or answered with an error.
    case service(String)
    case unreadable
    /// The answer is good but could not be kept, so the widgets do not have it.
    case unsaved

    public init(_ error: any Error) {
        switch error {
        case let problem as WeatherProblem: self = problem
        case let error as URLError:
            let atHome: [URLError.Code] = [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .cannotFindHost, .dnsLookupFailed]
            self = atHome.contains(error.code) ? .offline : .service(error.localizedDescription)
        default: self = .unreadable
        }
    }
}

/// Words and a symbol for a WMO weather code, as Open-Meteo documents them.
public struct WeatherCondition: Equatable, Sendable {
    public let name: String
    /// False for a code that is not in the list. Its name does not fit into a sentence.
    public let isKnown: Bool
    private let day: String
    private let night: String

    public init(code: Int) {
        (name, day, night) = switch code {
        case 0: ("Clear", "sun.max.fill", "moon.stars.fill")
        case 1: ("Mainly clear", "sun.max", "moon")
        case 2: ("Partly cloudy", "cloud.sun.fill", "cloud.moon.fill")
        case 3: ("Overcast", "cloud.fill", "cloud.fill")
        case 45, 48: ("Fog", "cloud.fog.fill", "cloud.fog.fill")
        case 51, 53: ("Drizzle", "cloud.drizzle.fill", "cloud.drizzle.fill")
        case 55: ("Heavy drizzle", "cloud.drizzle.fill", "cloud.drizzle.fill")
        case 56, 57: ("Freezing drizzle", "cloud.sleet.fill", "cloud.sleet.fill")
        case 61: ("Light rain", "cloud.rain.fill", "cloud.rain.fill")
        case 63: ("Rain", "cloud.rain.fill", "cloud.rain.fill")
        case 65: ("Heavy rain", "cloud.heavyrain.fill", "cloud.heavyrain.fill")
        case 66, 67: ("Freezing rain", "cloud.sleet.fill", "cloud.sleet.fill")
        case 71: ("Light snow", "cloud.snow.fill", "cloud.snow.fill")
        case 73: ("Snow", "cloud.snow.fill", "cloud.snow.fill")
        case 75: ("Heavy snow", "snowflake", "snowflake")
        case 77: ("Snow grains", "cloud.snow.fill", "cloud.snow.fill")
        case 80, 81: ("Rain showers", "cloud.sun.rain.fill", "cloud.moon.rain.fill")
        case 82: ("Heavy showers", "cloud.heavyrain.fill", "cloud.heavyrain.fill")
        case 85, 86: ("Snow showers", "cloud.snow.fill", "cloud.snow.fill")
        case 95: ("Thunderstorm", "cloud.bolt.rain.fill", "cloud.bolt.rain.fill")
        case 96, 97, 99: ("Thunderstorm with hail", "cloud.hail.fill", "cloud.hail.fill")
        default: ("Unknown weather", "thermometer.medium", "thermometer.medium")
        }
        isKnown = day != "thermometer.medium"
    }

    public func symbol(isDay: Bool) -> String { isDay ? day : night }
}

/// One answer of Open-Meteo, kept so that widgets can draw the next hours without a network.
public struct Weather: Codable, Equatable, Sendable {
    public struct Hour: Codable, Equatable, Sendable {
        public let time: Date
        public let temperature: Double
        public let code: Int
        public let isDay: Bool

        public init(time: Date, temperature: Double, code: Int, isDay: Bool) {
            self.time = time
            self.temperature = temperature
            self.code = code
            self.isDay = isDay
        }
    }

    public struct Forecast: Codable, Equatable, Sendable {
        /// The start of the day in the city.
        public let date: Date
        public let high: Double
        public let low: Double
        public let code: Int
        public let sunrise: Date?
        public let sunset: Date?

        /// For its name: `date` can be an hour off midnight when the clocks change within the forecast.
        public var noon: Date { date.addingTimeInterval(12 * 3600) }

        public init(date: Date, high: Double, low: Double, code: Int, sunrise: Date?, sunset: Date?) {
            self.date = date
            self.high = high
            self.low = low
            self.code = code
            self.sunrise = sunrise
            self.sunset = sunset
        }
    }

    public let place: String
    /// The search's number of the city. Two cities can have the same name.
    public let placeID: Int
    public let timezone: String
    public let unit: TemperatureUnit
    public let fetchedAt: Date
    public let temperature: Double
    public let code: Int
    public let isDay: Bool
    public let hours: [Hour]
    public let days: [Forecast]

    public init(place: String, placeID: Int = 0, timezone: String, unit: TemperatureUnit, fetchedAt: Date, temperature: Double, code: Int, isDay: Bool,
                hours: [Hour], days: [Forecast]) {
        self.place = place
        self.placeID = placeID
        self.timezone = timezone
        self.unit = unit
        self.fetchedAt = fetchedAt
        self.temperature = temperature
        self.code = code
        self.isDay = isDay
        self.hours = hours
        self.days = days
    }

    private struct Answer: Decodable {
        struct Current: Decodable { var temperature_2m: Double?; var weather_code: Int?; var is_day: Int? }
        struct Hourly: Decodable { var time: [Double]?; var temperature_2m: [Double?]?; var weather_code: [Int?]?; var is_day: [Int?]? }
        struct Daily: Decodable {
            var time: [Double]?; var weather_code: [Int?]?; var temperature_2m_max: [Double?]?; var temperature_2m_min: [Double?]?
            var sunrise: [Double?]?; var sunset: [Double?]?
        }
        var error: Bool?
        var reason: String?
        var timezone: String?
        var current: Current?
        var hourly: Hourly?
        var daily: Daily?
    }

    /// Reads an answer asked for with `timeformat=unixtime`. Arrays of different lengths are cut to the shortest.
    public init(forecast data: Data, place: WeatherPlace, unit: TemperatureUnit, fetchedAt: Date) throws {
        let answer = try JSONDecoder().decode(Answer.self, from: data)
        if answer.error == true { throw WeatherProblem.service(answer.reason ?? "") }
        guard let current = answer.current, let temperature = current.temperature_2m, Self.isPossible(temperature),
              let code = current.weather_code else {
            throw WeatherProblem.unreadable
        }
        self.place = place.name
        placeID = place.id
        self.unit = unit
        self.fetchedAt = fetchedAt
        timezone = answer.timezone ?? TimeZone.current.identifier
        self.temperature = temperature
        self.code = code
        isDay = current.is_day != 0
        let hourly = answer.hourly, times = hourly?.time ?? []
        hours = times.indices.compactMap { index in
            guard let temperature = hourly?.temperature_2m?[safe: index] ?? nil, Self.isPossible(temperature),
                  let code = hourly?.weather_code?[safe: index] ?? nil,
                  let day = hourly?.is_day?[safe: index] ?? nil else { return nil }
            return Hour(time: Date(timeIntervalSince1970: times[index]), temperature: temperature, code: code, isDay: day != 0)
        }
        let daily = answer.daily, dates = daily?.time ?? []
        days = dates.indices.compactMap { index in
            guard let high = daily?.temperature_2m_max?[safe: index] ?? nil, let low = daily?.temperature_2m_min?[safe: index] ?? nil,
                  Self.isPossible(high), Self.isPossible(low), let code = daily?.weather_code?[safe: index] ?? nil else { return nil }
            let rise = daily?.sunrise?[safe: index] ?? nil, set = daily?.sunset?[safe: index] ?? nil
            return Forecast(date: Date(timeIntervalSince1970: dates[index]), high: high, low: low, code: code,
                            sunrise: rise.map(Date.init(timeIntervalSince1970:)), sunset: set.map(Date.init(timeIntervalSince1970:)))
        }
    }

    /// Earth's records lie well inside this in both units, so anything outside it is a broken or hostile answer.
    private static func isPossible(_ temperature: Double) -> Bool { (-200...200).contains(temperature) }

    /// A temperature as a whole number, or nil when it cannot be one (a broken value kept on disk must not crash a widget).
    public static func wholeDegrees(_ temperature: Double) -> Int? {
        guard temperature.isFinite, abs(temperature) < 1_000_000 else { return nil }
        return Int(temperature.rounded())
    }

    /// The weather at a moment. Later than half an hour after the answer, the forecast for that hour.
    public func now(at date: Date) -> (temperature: Double, code: Int, isDay: Bool) {
        guard abs(date.timeIntervalSince(fetchedAt)) > 30 * 60, let hour = hours.last(where: { $0.time <= date }) else {
            return (temperature, code, isDay)
        }
        return (hour.temperature, hour.code, hour.isDay)
    }

    public func hours(after date: Date, count: Int) -> [Hour] { Array(hours.filter { $0.time > date }.prefix(count)) }

    /// Today in the city first. A day ends where the next one begins: with a change of the clock it has 23 or 25 hours.
    public func days(from date: Date) -> [Forecast] {
        days.indices.filter { index in
            let start = days[index].date
            let next = index + 1 < days.count ? min(days[index + 1].date, start.addingTimeInterval(25 * 3600)) : start.addingTimeInterval(24 * 3600)
            return next > date
        }.map { days[$0] }
    }

    /// True after the last hour of the forecast, when nothing kept says anything about now.
    public func isOver(at date: Date) -> Bool {
        date >= (hours.last?.time.addingTimeInterval(3600) ?? fetchedAt.addingTimeInterval(24 * 3600))
    }

    /// The same weather in another unit, worked out here.
    public func converted(to unit: TemperatureUnit) -> Weather {
        guard unit != self.unit else { return self }
        func value(_ degrees: Double) -> Double { unit == .fahrenheit ? degrees * 9 / 5 + 32 : (degrees - 32) * 5 / 9 }
        return Weather(
            place: place, placeID: placeID, timezone: timezone, unit: unit, fetchedAt: fetchedAt, temperature: value(temperature), code: code, isDay: isDay,
            hours: hours.map { Hour(time: $0.time, temperature: value($0.temperature), code: $0.code, isDay: $0.isDay) },
            days: days.map { Forecast(date: $0.date, high: value($0.high), low: value($0.low), code: $0.code, sunrise: $0.sunrise, sunset: $0.sunset) })
    }

    public func isStale(at date: Date) -> Bool { date.timeIntervalSince(fetchedAt) > 3 * 3600 }

    public func isFor(_ place: WeatherPlace) -> Bool { placeID == place.id }

    /// When a widget should draw again without the app: at every full hour of the next day, and when this turns old.
    public func refreshDates(from now: Date) -> [Date] {
        let nextHour = (now.timeIntervalSince1970 / 3600).rounded(.down) * 3600 + 3600
        let hourly = (0..<24).map { Date(timeIntervalSince1970: nextHour + Double($0) * 3600) }
        let stale = fetchedAt.addingTimeInterval(3 * 3600 + 60)
        return Array(Set(hourly + (stale > now && stale <= now.addingTimeInterval(24 * 3600) ? [stale] : []))).sorted()
    }
}

public enum Geocoding {
    private struct Answer: Decodable {
        struct Result: Decodable {
            var id: Int; var name: String; var latitude: Double; var longitude: Double
            var timezone: String?; var country: String?; var admin1: String?
        }
        /// Missing when nothing was found.
        var results: [Result]?
    }

    public static func places(from data: Data) throws -> [WeatherPlace] {
        try JSONDecoder().decode(Answer.self, from: data).results?.map {
            WeatherPlace(id: $0.id, name: $0.name, region: $0.admin1, country: $0.country, latitude: $0.latitude,
                         longitude: $0.longitude, timezone: $0.timezone)
        } ?? []
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

extension Store {
    public var weatherURL: URL { directory.appending(path: "weather.json") }

    public func loadWeather() -> Weather? {
        (try? Data(contentsOf: weatherURL)).flatMap { try? JSONDecoder().decode(Weather.self, from: $0) }
    }

    public func saveWeather(_ weather: Weather) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(weather).write(to: weatherURL, options: .atomic)
    }

    public func deleteWeather() throws {
        guard FileManager.default.fileExists(atPath: weatherURL.path) else { return }
        try FileManager.default.removeItem(at: weatherURL)
    }
}
