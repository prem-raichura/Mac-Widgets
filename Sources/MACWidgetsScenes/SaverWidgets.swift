import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The widgets of the lock screen on the screen saver, in the same layout and places (D-031, D-045). Any key or click ends
/// a screen saver, so nothing here can be pressed. macOS draws the clock itself, if the person wants one.
public struct SaverWidgets: View {
    private let model: SaverModel
    private let isLocked: Bool

    public init(model: SaverModel, isLocked: Bool) {
        self.model = model
        self.isLocked = isLocked
    }

    /// Once the Mac is locked, the app shows them in front of the screen saver, and twice would be one too many.
    static func shows(_ settings: LockScreenSettings, isLocked: Bool) -> Bool {
        settings.isOn && !isLocked && !settings.items.isEmpty
    }

    public var body: some View {
        let settings = model.data.lockScreen
        if Self.shows(settings, isLocked: isLocked) {
            GeometryReader { proxy in
                let grid = LockScreenGrid(size: proxy.size)
                TimelineView(.everyMinute) { time in
                    ZStack(alignment: .topLeading) {
                        ForEach(settings.shown) { item in card(item, on: grid, at: time.date) }
                        if !settings.said.isEmpty { sentence(settings.said, on: grid, at: time.date) }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    .offset(LockScreenGrid.wander(minute: (time.date.timeIntervalSinceReferenceDate / 60).rounded(.down)))
                }
            }
            .environment(\.colorScheme, .dark)
        }
    }

    private func card(_ item: LockScreenSettings.Item, on grid: LockScreenGrid, at date: Date) -> some View {
        let frame = grid.frame(of: item), own = item.size.points
        let entry = GoalEntry(date: date, data: model.data, photo: model.data.studio.look(item.kind).photo.flatMap { model.photos[$0] },
                              github: model.gitHub, song: model.song, cover: model.cover, weather: model.weather)
        return WidgetCard(kind: item.kind, entry: entry, family: item.size.family, preview: true, isOnPicture: true)
            .frame(width: own.width, height: own.height)
            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.primary.opacity(0.09)) }
            .scaleEffect(grid.scale, anchor: .topLeading)
            .frame(width: frame.width, height: frame.height, alignment: .topLeading)
            .offset(x: frame.minX, y: frame.minY)
    }

    private func sentence(_ kinds: [StudioKind], on grid: LockScreenGrid, at date: Date) -> some View {
        let area = grid.frame(of: LockScreenSettings.sentenceArea)
        let said = LockSentence.make(kinds, data: model.data, at: date, today: Day(date), github: model.gitHub, weather: model.weather).sentence
        return LockSentenceView(said, scale: grid.scale, textSize: model.data.appearance.textSize)
            .frame(width: area.width, height: area.height)
            .offset(x: area.minX, y: area.minY)
    }
}
