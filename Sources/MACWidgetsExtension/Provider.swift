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

    private var activity: GitHubActivity? { kind.isGitHub ? Store().loadGitHub() : nil }

    func placeholder(in context: Context) -> GoalEntry {
        GoalEntry(date: .now, data: .sample, github: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (GoalEntry) -> Void) {
        let data = context.isPreview ? AppData.sample : try? Store().load()
        completion(GoalEntry(date: .now, data: data, photo: background(data), github: context.isPreview ? .sample : activity))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GoalEntry>) -> Void) {
        let data = try? Store().load()
        let photo = background(data)
        let github = activity
        var dates = Day.refreshDates(from: .now)
        // From then on the widget says when the counts were updated.
        if let stale = github?.staleDate, stale > .now { dates = (dates + [stale]).sorted() }
        let entries = dates.map { GoalEntry(date: $0, data: data, photo: photo, github: github) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}
