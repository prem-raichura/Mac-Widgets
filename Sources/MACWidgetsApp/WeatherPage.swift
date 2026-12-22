import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

struct WeatherPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    @Environment(WeatherService.self) private var service: WeatherService?
    @State private var text = ""
    @State private var results: [WeatherPlace] = []
    @State private var searched = ""
    @State private var searchProblem: String?

    private var settings: WeatherSettings { model.data.weather }

    var body: some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 18) {
                LiveCard(kind: .weather, family: .systemMedium, model: model, gitHub: gitHub)
                HStack(spacing: 16) {
                    LiveCard(kind: .weather, family: .systemSmall, model: model, gitHub: gitHub)
                    LiveCard(kind: .moon, family: .systemSmall, model: model, gitHub: gitHub)
                }
                Button("Style these widgets", systemImage: "slider.horizontal.3") { model.openStudio(.weather) }
                    .buttonStyle(AddLinkStyle())
            }
            .frame(width: 344)
            panel.frame(maxWidth: 380, alignment: .leading).vibePanel(model.data.studio.vibe)
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "Your city")
            if let place = settings.place {
                HStack(spacing: 10) {
                    Label(place.label, systemImage: "mappin.and.ellipse").lineLimit(2)
                    Spacer(minLength: 8)
                    Button("Remove") { service?.forget() }
                }
            }
            TextField(settings.place == nil ? "Search for your city" : "Search for another city", text: $text)
                .textFieldStyle(.roundedBorder)
                .task(id: text) { await search() }
            if !results.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(results) { place in
                        Button { choose(place) } label: {
                            Text(place.label).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 5).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else if let searchProblem {
                Label(searchProblem, systemImage: "exclamationmark.circle").font(.callout)
            } else if searched.count >= 2, searched == text.trimmingCharacters(in: .whitespaces) {
                Text("No city found. Try another spelling.").font(.callout).foregroundStyle(.quiet)
            }
            Divider()
            Picker("Temperature", selection: Binding(get: { settings.unit }, set: { unit in Task { await service?.setUnit(unit) } })) {
                ForEach(TemperatureUnit.allCases, id: \.self) { Text($0.symbol).tag($0) }
            }
            .pickerStyle(.segmented).fixedSize()
            if let problem = service?.problem {
                Label(words(problem), systemImage: "exclamationmark.circle").font(.callout).fixedSize(horizontal: false, vertical: true)
            } else if let weather = service?.weather, settings.place != nil {
                Text("Updated \(weather.fetchedAt.formatted(date: .omitted, time: .shortened))").font(.callout).foregroundStyle(.quiet)
            }
            Divider()
            Text("Only the position of your city goes to Open-Meteo, about once an hour. Nothing is sent before you choose a city.")
                .font(.callout).foregroundStyle(.quiet).fixedSize(horizontal: false, vertical: true)
            // The licences of the data ask for both.
            Link("Weather data by Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!).font(.callout)
            Link("Location data based on GeoNames", destination: URL(string: "https://www.geonames.org/")!).font(.callout)
        }
    }

    private func words(_ problem: WeatherProblem) -> String {
        switch problem {
        case .offline: "No internet connection."
        case .service: "Open-Meteo is not answering."
        case .unreadable: "The weather could not be read."
        case .unsaved: "The weather could not be saved for the widgets."
        }
    }

    /// After a short pause in typing, so that not every letter goes out.
    private func search() async {
        let name = text.trimmingCharacters(in: .whitespaces)
        guard name.count >= 2 else {
            results = []
            searched = ""
            searchProblem = nil
            return
        }
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled, let service else { return }
        do {
            let found = try await service.search(name)
            guard !Task.isCancelled else { return }
            results = found
            searchProblem = nil
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            searchProblem = "The search did not work. Check your internet connection."
        }
        searched = name
    }

    private func choose(_ place: WeatherPlace) {
        results = []
        text = ""
        searched = ""
        Task { await service?.choose(place) }
    }
}
