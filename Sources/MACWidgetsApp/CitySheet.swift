import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Looks for a city while its name is typed.
@MainActor @Observable
final class CitySearch {
    var text = ""
    private(set) var places: [WeatherPlace] = []
    /// Why there are no places.
    private(set) var message: String?
    private(set) var canRetry = false
    /// Which place the Return key takes.
    private(set) var mark = 0
    /// Goes up with every answer. VoiceOver then hears `spoken`, also when it says the same again.
    private(set) var answers = 0
    /// The name that the places and the message belong to.
    private var searched: String?
    @ObservationIgnored private let pause: @MainActor () async -> Void
    @ObservationIgnored private let ask: @MainActor (String) async throws -> [WeatherPlace]

    /// `pause` comes before each question, so that not every letter goes out.
    init(pause: @escaping @MainActor () async -> Void = { try? await Task.sleep(for: .milliseconds(450)) },
         ask: @escaping @MainActor (String) async throws -> [WeatherPlace]) {
        self.pause = pause
        self.ask = ask
    }

    private var name: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// False while another name has been typed and its answer is not there yet.
    var isCurrent: Bool { name == searched }
    var choice: WeatherPlace? { isCurrent && places.indices.contains(mark) ? places[mark] : nil }
    /// With the first city, because Return takes it.
    var spoken: String? { message ?? places.first.map { "\(places.count == 1 ? "1 city" : "\(places.count) cities") found. \($0.label)." } }

    /// After every change of the text.
    func run() async {
        let name = name
        guard name.count >= 2 else {
            places = []
            message = nil
            canRetry = false
            searched = nil
            return
        }
        guard name != searched else { return }
        await pause()
        if !Task.isCancelled, name == self.name { await look(for: name) }
    }

    func retry() async { await look(for: name) }

    func move(_ step: Int) {
        guard isCurrent, !places.isEmpty else { return }
        mark = min(max(mark + step, 0), places.count - 1)
    }

    private func look(for name: String) async {
        let answer: Result<[WeatherPlace], any Error>
        do { answer = .success(try await ask(name)) } catch { answer = .failure(error) }
        guard !Task.isCancelled, name == self.name else { return }
        switch answer {
        case .success(let found):
            places = Array(found.prefix(8))
            message = found.isEmpty ? "No city found. Try its English name." : nil
            canRetry = false
        case .failure(let error):
            places = []
            // Whatever else went wrong, its answer was of no use.
            message = WeatherLines.words(WeatherProblem(error) == .offline ? .offline : .service(""))
            canRetry = true
        }
        mark = 0
        searched = name
        answers += 1
    }
}

/// Chooses the city of the weather.
struct CitySheet: View {
    let model: AppModel
    let service: WeatherService?
    @State private var search: CitySearch
    @FocusState private var hasFocus: Bool
    @Environment(\.designAppearance) private var appearance

    init(model: AppModel, service: WeatherService?, search: CitySearch? = nil) {
        self.model = model
        self.service = service
        _search = State(initialValue: search ?? CitySearch { try await service?.search($0) ?? [] })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CrystalField("City", text: $search.text, prompt: "Pune")
                .focused($hasFocus)
                .onSubmit { if let place = search.choice { choose(place) } }
                .onKeyPress(.downArrow) { move(1) }
                .onKeyPress(.upArrow) { move(-1) }
            if !search.places.isEmpty { results }
            if search.isCurrent, let message = search.message {
                HStack(spacing: 12) {
                    Text(message).designType(.body).foregroundStyle(Color.token(search.canRetry ? .urgentText : .textPrimary, in: appearance))
                    Spacer(minLength: 0)
                    if search.canRetry { Button("Try again") { Task { await search.retry() } }.crystalButton(.secondary, small: true) }
                }
            }
            Text("What you type here goes to Open-Meteo to find the city. After that only its position is sent, about once an hour.")
                .designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                if model.data.weather.place != nil { Button("Remove city") { Self.remove(model: model, service: service) }.crystalButton(.destructive) }
                Spacer(minLength: 0)
                Button("Cancel") { model.closeEditor() }.crystalButton(.secondary).keyboardShortcut(.cancelAction)
            }
        }
        .onAppear { hasFocus = true }
        .task(id: search.text) { await search.run() }
        .onChange(of: search.answers) { if let spoken = search.spoken { AccessibilityNotification.Announcement(spoken).post() } }
    }

    /// The keyboard stays in the field, so VoiceOver hears here which city Return would take.
    private func move(_ step: Int) -> KeyPress.Result {
        search.move(step)
        if let place = search.choice { AccessibilityNotification.Announcement(place.label).post() }
        return .handled
    }

    private var results: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Array(search.places.enumerated()), id: \.element.id) { index, place in
                        // The arrow keys choose, so the Tab key goes on to the buttons.
                        ChoiceRow(title: place.label, isChosen: place == model.data.weather.place, isMarked: search.isCurrent && index == search.mark) { choose(place) }
                            .focusable(false)
                            .help(place.label)
                    }
                }
                .padding(5)   // Room for the ring.
            }
            .onChange(of: search.mark) { if let place = search.choice { scroll.scrollTo(place.id) } }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: 220)
        .fixedSize(horizontal: false, vertical: search.places.count < 5)
        .disabled(!search.isCurrent)
        .opacity(search.isCurrent ? 1 : 0.4)
    }

    private func choose(_ place: WeatherPlace) { Self.choose(place, model: model, service: service) }

    @discardableResult
    static func choose(_ place: WeatherPlace, model: AppModel, service: WeatherService?) -> Task<Void, Never> {
        model.closeEditor()
        return Task { await service?.choose(place) }
    }

    static func remove(model: AppModel, service: WeatherService?) {
        model.closeEditor()
        service?.forget()
    }
}
