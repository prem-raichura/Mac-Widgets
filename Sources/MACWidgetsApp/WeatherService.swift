import AppKit
import MACWidgetsCore
import Observation
import WidgetKit

/// Asks Open-Meteo for the weather of the chosen city, at most once in 50 minutes, and only the position of the city.
@MainActor @Observable
final class WeatherService {
    private(set) var weather: Weather?
    /// Why the last try failed. The last weather stays.
    private(set) var problem: String?
    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let store: Store
    @ObservationIgnored private let transport: Network.Transport
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let reloadWidgets: @MainActor () -> Void

    init(model: AppModel, store: Store = Store(), transport: @escaping Network.Transport = Network.live,
         now: @escaping @MainActor () -> Date = { .now },
         reloadWidgets: @escaping @MainActor () -> Void = {
             for kind in StudioKind.allCases where kind.usesWeather { WidgetCenter.shared.reloadTimelines(ofKind: kind.rawValue) }
         }) {
        self.model = model
        self.store = store
        self.transport = transport
        self.now = now
        self.reloadWidgets = reloadWidgets
        weather = store.loadWeather()
    }

    /// Looks every quarter of an hour, and after the Mac wakes. `refresh` decides whether to ask.
    func start() {
        Task { [weak self] in
            while let self {
                await refresh()
                try? await Task.sleep(for: .seconds(15 * 60))
            }
        }
        Task { [weak self] in
            for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification).map({ _ in }) {
                await self?.refresh()
            }
        }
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
        model.update { $0.weather.place = place }
        await refresh(force: true)
    }

    func setUnit(_ unit: TemperatureUnit) async {
        model.update { $0.weather.unit = unit }
        await refresh(force: true)
    }

    /// Also deletes the weather that was kept.
    func forget() {
        model.update { $0.weather.place = nil }
        try? store.deleteWeather()
        weather = nil
        problem = nil
        reloadWidgets()
    }

    func refresh(force: Bool = false) async {
        guard let place = model.data.weather.place else { return }
        let unit = model.data.weather.unit
        if !force, let weather, weather.isFor(place), weather.unit == unit,
           now().timeIntervalSince(weather.fetchedAt) < 50 * 60 { return }
        var address = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        address.queryItems = [
            URLQueryItem(name: "latitude", value: String(place.latitude)), URLQueryItem(name: "longitude", value: String(place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset"),
            URLQueryItem(name: "timezone", value: "auto"), URLQueryItem(name: "forecast_days", value: "4"),
            URLQueryItem(name: "timeformat", value: "unixtime"), URLQueryItem(name: "temperature_unit", value: unit.rawValue),
        ]
        do {
            let (data, response) = try await transport(request(address))
            guard response.statusCode == 200 else { throw WeatherProblem.service(Self.reason(data) ?? "HTTP \(response.statusCode)") }
            // The city or the unit may have changed, or the city was removed, while the answer was on its way.
            guard model.data.weather.place == place, model.data.weather.unit == unit else { return }
            let new = try Weather(forecast: data, place: place, unit: unit, fetchedAt: now())
            try store.saveWeather(new)
            weather = new
            problem = nil
            reloadWidgets()
        } catch WeatherProblem.service(let reason) {
            problem = "Open-Meteo answered: \(reason)"
        } catch let error as URLError {
            problem = "The weather could not be loaded. \(error.localizedDescription)"
        } catch {
            problem = "The weather could not be read. It is tried again later."
        }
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
