import MACWidgetsCore
import MACWidgetsCards
import WidgetKit
import CoreGraphics
import Foundation

/// Feeds every widget. The days are worked out ahead, so widgets stay right while the app is closed.
struct GoalProvider: TimelineProvider {
    let kind: StudioKind

    private func background(_ data: AppData?) -> CGImage? {
        guard let look = data?.studio.look(kind), look.background == .photo else { return nil }
        return Store().photo(look.photo)
    }

    private var song: Song? { kind == .song ? Store().loadSong() : nil }
    private var weather: Weather? { kind.usesWeather ? Store().loadWeather() : nil }
    private var activity: GitHubActivity? { kind.usesGitHub ? Store().loadGitHub() : nil }

    func placeholder(in context: Context) -> GoalEntry {
        GoalEntry(date: .now, data: .sample, github: .sample, song: .sample, weather: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (GoalEntry) -> Void) {
        let data = context.isPreview ? AppData.sample : try? Store().load()
        completion(GoalEntry(date: .now, data: data, photo: background(data), github: context.isPreview ? .sample : activity,
                             song: context.isPreview ? .sample : song, cover: context.isPreview ? nil : Store().cover(song),
                             weather: context.isPreview ? .sample : weather))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GoalEntry>) -> Void) {
        let data = try? Store().load()
        let photo = background(data)
        let github = activity
        var dates = Day.refreshDates(from: .now)
        // From then on the widget says when the counts were updated.
        if let stale = github?.staleDate, stale > .now { dates = (dates + [stale]).sorted() }
        let song = song, cover = Store().cover(song)
        // After its end, the song is over, also when nobody tells the widget.
        if let end = song?.span?.upperBound.addingTimeInterval(3), end > .now { dates = (dates + [end]).sorted() }
        // Faded and tinted widgets show a bar that stands still, so it moves on in steps.
        if let song { dates += song.progressDates(from: .now) }
        let weather = weather
        // The kept forecast for the next hours, and the moment from which it counts as old.
        if let weather { dates += weather.refreshDates(from: .now) }
        if kind == .focus || kind == .greeting, let data, let end = data.focusTimer.endsAt {
            // At the end of the focus the rest begins, also when the app is closed.
            dates += [end, end.addingTimeInterval(Double(data.focusSettings.restMinutes) * 60)]
        }
        // A sentence that says a running focus's minutes moves on with them.
        if let data { dates += Sentences.refreshDates(kind, data: data, from: .now) }
        // The Greeting's clock and time move on once a minute.
        if kind == .greeting { dates = Greeting.timelineDates(adding: dates, from: .now, hours: 3) }
        dates = Array(Set(dates.filter { $0 >= .now.addingTimeInterval(-60) })).sorted()
        let entries = dates.map { GoalEntry(date: $0, data: data, photo: photo, github: github, song: song, cover: cover, weather: weather) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}
