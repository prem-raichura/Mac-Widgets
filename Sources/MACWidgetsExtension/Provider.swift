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

    func placeholder(in context: Context) -> GoalEntry {
        GoalEntry(date: .now, data: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (GoalEntry) -> Void) {
        let data = context.isPreview ? AppData.sample : try? Store().load()
        completion(GoalEntry(date: .now, data: data, photo: background(data)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GoalEntry>) -> Void) {
        let data = try? Store().load()
        let photo = background(data)
        let entries = Day.refreshDates(from: .now).map { GoalEntry(date: $0, data: data, photo: photo) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}
