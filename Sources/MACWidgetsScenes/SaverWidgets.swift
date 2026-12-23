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
                        if !settings.tiles.isEmpty { part(settings.tilesArea, on: grid) { tiles(settings, on: grid, at: time.date) } }
                        if settings.layout == .sentence { part(LockScreenSettings.sentenceArea, on: grid) { sentence(settings, on: grid, at: time.date) } }
                        if settings.hasPill, let song = model.song { part(settings.pillArea, on: grid) { pill(song, settings, on: grid, at: time.date) } }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    .offset(LockScreenGrid.wander(minute: (time.date.timeIntervalSinceReferenceDate / 60).rounded(.down)))
                }
            }
            .environment(\.colorScheme, .dark)
            .environment(\.designBackdrop, settings.backdrop(model.data.studio.vibe, on: Day(.now), inSaver: true))
            .environment(\.highContrastGlass, model.data.appearance.highContrastGlass)
        }
    }

    private func part(_ area: LockScreenSettings.Area, on grid: LockScreenGrid, @ViewBuilder _ content: () -> some View) -> some View {
        let frame = grid.frame(of: area)
        return content().frame(width: frame.width, height: frame.height).offset(x: frame.minX, y: frame.minY)
    }

    private func tiles(_ settings: LockScreenSettings, on grid: LockScreenGrid, at date: Date) -> some View {
        LockTiles(LockTile.all(settings.tiles, data: model.data, at: date, today: Day(date), github: model.gitHub, weather: model.weather), isColumn: settings.layout == .corner, scale: grid.scale) {
            LockTileView($0, scale: $1, width: $2, textSize: model.data.appearance.textSize)
        }
    }

    private func pill(_ song: Song, _ settings: LockScreenSettings, on grid: LockScreenGrid, at date: Date) -> some View {
        let isInCorner = settings.layout == .corner
        return LockPill(song, cover: model.cover, isRecord: SongCover.Style(model.data.studio.vibe, in: .widgets, on: Day(date)) == .vinyl, isPlaying: song.isPlaying(at: date),
                        isShort: isInCorner, scale: grid.scale, textSize: model.data.appearance.textSize)
            .padding(isInCorner ? .leading : .horizontal, 20 * grid.scale).padding(.bottom, 12 * grid.scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isInCorner ? .bottomLeading : .bottom)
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

    private func sentence(_ settings: LockScreenSettings, on grid: LockScreenGrid, at date: Date) -> some View {
        LockSentenceView(LockSentence.make(settings.said, name: settings.saysName ? model.data.studio.greetingName : nil, data: model.data, at: date, today: Day(date), github: model.gitHub, weather: model.weather),
                         scale: grid.scale, textSize: model.data.appearance.textSize)
    }
}
