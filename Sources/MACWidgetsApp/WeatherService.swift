import AppKit
import MACWidgetsCore
import Observation
import WidgetKit

/// Asks Open-Meteo for the weather of the chosen city, at most once in 50 minutes, and only the position of the city.
@MainActor @Observable
final class WeatherService {
    private(set) var weather: Weather?
    /// Why the last try failed. The last weather stays.
    private(set) var problem: WeatherProblem?
    private(set) var isLoading = false
    /// Counts the requests. Only the newest one says when loading is over.
    @ObservationIgnored private var newest = 0
    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let store: Store
    @ObservationIgnored private let transport: Network.Transport
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let sleep: @MainActor (Duration) async -> Void
    @ObservationIgnored private let reloadWidgets: @MainActor () -> Void

    init(model: AppModel, store: Store = Store(), transport: @escaping Network.Transport = Network.live,
         now: @escaping @MainActor () -> Date = { .now },
         sleep: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) },
         reloadWidgets: @escaping @MainActor () -> Void = {
             for kind in StudioKind.allCases where kind.usesWeather { WidgetCenter.shared.reloadTimelines(ofKind: kind.rawValue) }
         }) {
        self.model = model
        self.store = store
        self.transport = transport
        self.now = now
        self.sleep = sleep
        self.reloadWidgets = reloadWidgets
        weather = store.loadWeather()
    }

    /// Looks every quarter of an hour, and after the Mac wakes. `refresh` decides whether to ask.
    func start() {
        Task { [weak self] in
            while let self {
                await look()
                try? await Task.sleep(for: .seconds(15 * 60))
            }
        }
        Task { [weak self] in
            for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification).map({ _ in }) {
                await self?.look()
            }
        }
    }

    /// Without a connection, once more after half a minute: right after waking up, the network is often not there yet.
    func look() async {
        await refresh()
        guard problem == .offline else { return }
        await sleep(.seconds(30))
        await refresh()
    }

    func search(_ text: String) async throws -> [WeatherPlace] {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // The service finds nothing for one letter.
        guard name.count >= 2 else { return [] }
        var address = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        address.queryItems = [URLQueryItem(name: "name", value: name), URLQueryItem(name: "count", value: "8"),
                              URLQueryItem(name: "language", value: "en"), URLQueryItem(name: "format", value: "json")]
        let (data, response) = try await transport(request(address))
        guard response.statusCode == 200 else { throw WeatherProblem.service(Self.reason(data) ?? "HTTP \(response.statusCode)") }
        return try Geocoding.places(from: data)
    }

    func choose(_ place: WeatherPlace) async {
        guard model.update({ $0.weather.place = place }) else { return }
        problem = nil
        await refresh(force: true)
    }

    /// The kept weather is worked out in the new unit. Nothing is sent for it.
    func setUnit(_ unit: TemperatureUnit) async {
        guard unit != model.data.weather.unit, model.update({ $0.weather.unit = unit }) else { return }
        // An answer on its way is converted when it comes.
        if let weather { keep(weather.converted(to: unit)) } else if !isLoading { await refresh() }
    }

    /// Also deletes the weather that was kept.
    func forget() {
        guard model.update({ $0.weather.place = nil }) else { return }
        try? store.deleteWeather()
        weather = nil
        problem = nil
        newest += 1
        isLoading = false
        reloadWidgets()
    }

    func refresh(force: Bool = false) async {
        guard let place = model.data.weather.place else { return }
        let unit = model.data.weather.unit
        if !force, let weather, weather.isFor(place), weather.unit == unit,
           now().timeIntervalSince(weather.fetchedAt) < 50 * 60 {
            if problem == .unsaved { keep(weather) }   // There may be room on the disk again.
            return
        }
        var address = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        address.queryItems = [
            URLQueryItem(name: "latitude", value: String(place.latitude)), URLQueryItem(name: "longitude", value: String(place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset"),
            URLQueryItem(name: "timezone", value: "auto"), URLQueryItem(name: "forecast_days", value: "4"),
            URLQueryItem(name: "timeformat", value: "unixtime"), URLQueryItem(name: "temperature_unit", value: unit.rawValue),
        ]
        newest += 1
        let number = newest
        isLoading = true
        let answer: Result<Weather, any Error>
        do {
            let (data, response) = try await transport(request(address))
            guard response.statusCode == 200 else { throw WeatherProblem.service(Self.reason(data) ?? "HTTP \(response.statusCode)") }
            answer = .success(try Weather(forecast: data, place: place, unit: unit, fetchedAt: now()))
        } catch {
            answer = .failure(error)
        }
        if number == newest { isLoading = false }
        // The city may have changed or gone while the answer was on its way. Then neither the answer nor its trouble counts.
        guard model.data.weather.place == place else { return }
        switch answer {
        case .success(let new):
            problem = nil
            keep(new.converted(to: model.data.weather.unit))   // The unit may have changed as well.
        case .failure(let error): problem = WeatherProblem(error)
        }
    }

    /// The window shows it in any case; the widgets need the file.
    private func keep(_ new: Weather) {
        weather = new
        do {
            try store.saveWeather(new)
            if problem == .unsaved { problem = nil }
            reloadWidgets()
        } catch { problem = .unsaved }
    }

    private func request(_ address: URLComponents) -> URLRequest {
        var request = URLRequest(url: address.url!)
        request.setValue("MAC Widgets", forHTTPHeaderField: "User-Agent")
        return request
    }

    private static func reason(_ data: Data) -> String? {
        (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["reason"] as? String
    }
}
