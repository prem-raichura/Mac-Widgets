import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Weather: now and the next hours in the chosen city (D-021).
struct WeatherPage: View {
    let model: AppModel
    @Environment(WeatherService.self) private var service: WeatherService?
    @Environment(\.designAppearance) private var appearance
    @Environment(\.designIsSeen) private var isSeen
    /// After a press on Try again, until its answer. The button stays, and so does the keyboard on it.
    @State private var isTrying = false
    /// The button that opened the search: in the hero while there is no city, in the row from then on.
    @FocusState private var heroHasFocus: Bool
    @FocusState private var cityHasFocus: Bool

    var body: some View {
        // Hours pass while the page is open.
        TimelineView(.periodic(from: .now, by: isSeen ? 60 : 86_400)) { _ in content }
            .onChange(of: model.focusReturn) { _, new in if new == .city { returnFocus() } }
            // The first city arrives after its sheet has closed.
            .onChange(of: model.data.weather.place == nil) { if model.focusReturn == .city { returnFocus() } }
    }

    private func returnFocus() {
        // Once what is behind the sheet can take it again.
        Task { if model.data.weather.place == nil { heroHasFocus = true } else { cityHasFocus = true } }
    }

    private var content: some View {
        let settings = model.data.weather, date = model.date
        let lines = WeatherLines.make(settings: settings, weather: service?.weather, problem: service?.problem, isLoading: service?.isLoading ?? false, at: date)
        return VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 8) {
                HeroBlock {
                    if let line = lines.hero.map(answering) {
                        LiveLineView(line, inHero: true, perform: perform).focused($heroHasFocus)
                    } else {
                        WeatherSign(symbol: lines.symbol ?? "", size: 58).frame(width: 84, height: 84)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(lines.degrees ?? "").designType(.display).foregroundStyle(Color.token(.textPrimary, in: appearance))
                            Text(lines.sentence ?? "").designType(.body).foregroundStyle(Color.token(.textSecondary, in: appearance))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(lines.spoken ?? "")
                        .accessibilityAddTraits(.isHeader)
                    }
                }
                if let note = lines.note.map(answering) { LiveLineView(note, inHero: false, perform: perform) }
            }
            .padding(.bottom, 8)
            .arrives(0)
            if let place = settings.place {
                SettingRow("City") {
                    Button { model.ask(.city, from: .city) } label: { Text(place.name).lineLimit(1) }
                        .crystalButton(.secondary, small: true)
                        .focused($cityHasFocus)
                        .help(place.label)
                        .accessibilityLabel("City, \(place.label), choose another")
                }
                .arrives(1)
            }
            SettingRow("Unit") {
                CrystalSegmented("Unit", selection: Binding(get: { settings.unit }, set: choose), options: TemperatureUnit.allCases.map { ($0, $0.name) }).fixedSize()
            }
            .arrives(2)
            if !lines.hours.isEmpty { SlotRow(title: "Next hours", slots: lines.hours).arrives(3) }
            sources(lines.updated).onPage(over: model.hasPictureBehindPages).arrives(4)
        }
    }

    /// The licences of the data ask for both names.
    private func sources(_ updated: String?) -> some View {
        HStack(spacing: 16) {
            if let updated { Text(updated).foregroundStyle(Color.token(.textSecondary, in: appearance)) }
            source("Weather data by Open-Meteo.com", "https://open-meteo.com/")
            source("Location data based on GeoNames", "https://www.geonames.org/")
            Spacer(minLength: 0)
        }
        .designType(.caption)
        .lineLimit(1)
        .padding(.vertical, -5)   // The links are 28 pt high, and the line stays a quiet one.
    }

    private func source(_ title: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) {
            Text(title).foregroundStyle(Color.token(.textSecondary, in: appearance)).underline().frame(minHeight: 28).contentShape(Rectangle())
        }
    }

    private func choose(_ unit: TemperatureUnit) { Task { await service?.setUnit(unit) } }

    private func perform(_ action: LiveAction) {
        switch action {
        case .chooseCity: model.ask(.city, from: .city)
        case .tryWeather:
            guard !isTrying else { return }
            isTrying = true
            Task {
                // Long enough to be seen: without a network, the answer is there at once.
                async let pause: ()? = try? await Task.sleep(for: .seconds(0.5))
                await service?.refresh(force: true)
                _ = await pause
                isTrying = false
            }
        default: break
        }
    }

    private func answering(_ line: LiveLine) -> LiveLine {
        guard isTrying, let place = model.data.weather.place else { return line }
        return LiveLine("Getting the weather for \(place.name).", action: .tryWeather)
    }
}

/// The sky in the two colours of the design's symbols: the sun and the moon in peach, clouds and what falls in blue.
struct WeatherSign: View {
    let symbol: String
    let size: Double
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let blue = Color.token(.brandBlue, in: appearance), peach = Color.token(.brandPeach, in: appearance)
        let isSkyAlone = symbol.hasPrefix("sun.") || symbol.hasPrefix("moon"), isMixed = symbol.contains("cloud.sun") || symbol.contains("cloud.moon")
        Image(systemName: symbol)
            .symbolRenderingMode(isMixed ? .palette : .hierarchical)
            .foregroundStyle(isSkyAlone ? peach : blue, peach, blue)
            .font(.system(size: size))
            .accessibilityHidden(true)   // The words say it.
    }
}

/// Three of the next hours.
private struct SlotRow: View {
    let title: String
    let slots: [WeatherLines.Slot]

    var body: some View {
        SettingRow(title) {
            HStack(spacing: 6) {
                ForEach(slots, id: \.title) { slot in
                    CrystalChip("\(slot.title)  \(slot.value)", tone: .quiet)
                        .accessibilityElement(children: .ignore)
                        .accessibilityAddTraits(.isStaticText)
                        .accessibilityLabel(slot.spoken)
                }
            }
            .fixedSize()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}
