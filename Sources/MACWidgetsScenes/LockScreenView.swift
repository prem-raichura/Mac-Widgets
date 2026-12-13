import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import WidgetKit

extension MotionRules {
    /// The lock screen is there because the Mac is locked.
    public var forLockScreen: MotionRules {
        var rules = self
        rules.isLocked = false
        return rules
    }
}

/// The cells of the lock screen on one display. They fill it, whatever its shape, and the cards stay in proportion.
public struct LockScreenGrid {
    private let size: CGSize

    public init(size: CGSize) { self.size = size }

    /// macOS shows the battery and Wi-Fi here.
    private var top: Double { size.height * 0.032 }

    public var cell: CGSize {
        CGSize(width: size.width / Double(LockScreenSettings.columns), height: (size.height - top) / Double(LockScreenSettings.rows))
    }

    /// Two cells hold a small card of 164 points and the gap around it.
    public var scale: Double { min(cell.width, cell.height) * 2 / 182 }

    /// How far the cards wander at most, so that nothing stays in one spot for hours.
    public var drift: Double { min(size.width, size.height) / 956 * 4 }

    public func frame(of item: LockScreenSettings.Item) -> CGRect { frame(item.size, column: item.column, row: item.row) }

    public func frame(_ card: CardSize, column: Int, row: Int) -> CGRect {
        let area = frame(of: LockScreenSettings.Area(card, column: column, row: row)), own = card.points
        return CGRect(x: area.midX - own.width * scale / 2, y: area.midY - own.height * scale / 2,
                      width: own.width * scale, height: own.height * scale)
    }

    public func frame(of area: LockScreenSettings.Area) -> CGRect {
        CGRect(x: Double(area.columns.lowerBound) * cell.width, y: top + Double(area.rows.lowerBound) * cell.height,
               width: Double(area.columns.count) * cell.width, height: Double(area.rows.count) * cell.height)
    }
}

/// One widget as it looks on the lock screen.
public struct LockScreenCard: View {
    private let kind: StudioKind
    private let size: CardSize
    private let content: LockScreenContent
    private let date: Date
    private let scale: Double

    public init(_ item: LockScreenSettings.Item, content: LockScreenContent, date: Date, scale: Double) {
        kind = item.kind
        size = item.size
        self.content = content
        self.date = date
        self.scale = scale
    }

    public var body: some View {
        let photo = content.data?.studio.look(kind).photo.flatMap { content.photos[$0] }
        WidgetCard(kind: kind, entry: GoalEntry(date: date, data: content.data, photo: photo, github: content.github,
                                               song: content.song, cover: content.cover),
                   family: size.family, preview: true, isOnPicture: true)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: size.points.width * scale, height: size.points.height * scale, alignment: .topLeading)
            .environment(\.colorScheme, .dark)
    }
}

/// The chosen widgets over a picture. macOS draws its own clock and the person's picture on top.
public struct LockScreenView: View {
    private let content: LockScreenContent
    private let rules: MotionRules
    private let showsWidgets: Bool

    /// The app draws the widgets itself while somebody arranges them.
    public init(content: LockScreenContent, rules: MotionRules, showsWidgets: Bool = true) {
        self.content = content
        self.rules = rules
        self.showsWidgets = showsWidgets
    }

    private var settings: LockScreenSettings { content.data?.lockScreen ?? LockScreenSettings() }

    public var body: some View {
        GeometryReader { proxy in
            TimelineView(.everyMinute) { time in
                ZStack {
                    background(on: Day(time.date))
                    if showsWidgets { widgets(at: time.date, on: LockScreenGrid(size: proxy.size)) }
                }
            }
        }
        .background(.black)
        .clipped()
    }

    @ViewBuilder private func background(on today: Day) -> some View {
        let rules = rules.allowing(battery: content.data?.studio.vibe.movesOnBattery ?? false)
        ThemeArt(settings.theme, scene: settings.scene, day: today, showsFlakes: rules.isPaused)
        SceneView(theme: settings.theme, intensity: content.data?.studio.vibe.intensity ?? VibeSettings().intensity,
                  isPaused: rules.isPaused)
    }

    private func widgets(at date: Date, on grid: LockScreenGrid) -> some View {
        let minute = (date.timeIntervalSinceReferenceDate / 60).rounded(.down)
        return ZStack {
            ForEach(settings.items) { item in
                let frame = grid.frame(of: item)
                LockScreenCard(item, content: content, date: date, scale: grid.scale).position(x: frame.midX, y: frame.midY)
            }
        }
        .offset(x: sin(minute * 0.7) * grid.drift, y: cos(minute * 0.9) * grid.drift)
        .animation(rules.reduceMotion ? nil : .smooth(duration: 3), value: date)
    }
}
