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

/// One row, or two by two. On an upright display one below the other.
struct LockScreenLayout {
    static let gap = 18.0
    /// How far the cards move up and down at most.
    static let drift = 4.0
    let rows: [[StudioKind]]
    let scale: Double
    /// The room that all cards take together.
    let cards: CGSize
    /// Half way between the clock that macOS draws at the top and the person's picture at the bottom.
    let middle: Double

    init(_ kinds: [StudioKind], in size: CGSize) {
        let perRow = size.width < size.height ? 1 : kinds.count == 4 ? 2 : max(1, kinds.count)
        rows = stride(from: 0, to: kinds.count, by: perRow).map { Array(kinds[$0..<min(kinds.count, $0 + perRow)]) }
        let widths = rows.map { row in row.reduce(0) { $0 + Self.width(of: $1) } + Self.gap * Double(row.count - 1) }
        let width = widths.max() ?? 0, height = rows.isEmpty ? 0 : 164 * Double(rows.count) + Self.gap * Double(rows.count - 1)
        // Larger than on the desktop, to be read from a distance. Fewer cards have more room.
        let usual = min(size.width, size.height) / 956 * (kinds.count == 1 ? 1.6 : kinds.count == 2 ? 1.45 : 1.25)
        scale = min(usual, size.width * 0.88 / max(1, width), size.height * 0.46 / max(1, height))
        cards = CGSize(width: width * scale, height: height * scale)
        middle = size.height * 0.53
    }

    static func family(of kind: StudioKind) -> WidgetFamily { kind.sizes.contains(.systemMedium) ? .systemMedium : .systemSmall }
    static func width(of kind: StudioKind) -> Double { family(of: kind) == .systemMedium ? 344 : 164 }
}

/// The chosen widgets over a picture. macOS draws its own clock above them.
public struct LockScreenView: View {
    private let content: LockScreenContent
    private let rules: MotionRules
    private let showsClock: Bool

    /// With a clock only in the app's preview, where macOS draws none.
    public init(content: LockScreenContent, rules: MotionRules, showsClock: Bool = false) {
        self.content = content
        self.rules = rules
        self.showsClock = showsClock
    }

    private var settings: LockScreenSettings { content.data?.lockScreen ?? LockScreenSettings() }

    public var body: some View {
        GeometryReader { proxy in
            TimelineView(.everyMinute) { time in
                ZStack {
                    background(on: Day(time.date))
                    front(at: time.date, in: proxy.size)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .background(.black)
        .clipped()
    }

    @ViewBuilder private func background(on today: Day) -> some View {
        let rules = rules.allowing(battery: content.data?.studio.vibe.movesOnBattery ?? false)
        ThemeArt(settings.theme, scene: settings.scene, day: today, showsFlakes: rules.isPaused)
        SceneView(theme: settings.theme, intensity: content.data?.studio.vibe.intensity ?? VibeSettings().intensity,
                  isPaused: rules.isPaused)
    }

    private func front(at date: Date, in size: CGSize) -> some View {
        let layout = LockScreenLayout(settings.widgets, in: size)
        return ZStack {
            if showsClock { clock(at: date, unit: min(size.width, size.height) / 956).position(x: size.width / 2, y: size.height * 0.165) }
            VStack(spacing: LockScreenLayout.gap * layout.scale) {
                ForEach(layout.rows, id: \.self) { row in
                    HStack(spacing: LockScreenLayout.gap * layout.scale) {
                        ForEach(row) { card($0, at: date, scale: layout.scale) }
                    }
                }
            }
            .position(x: size.width / 2, y: layout.middle)
            .offset(drift(at: date))
            .animation(rules.reduceMotion ? nil : .smooth(duration: 3), value: date)
        }
    }

    /// In the place and the size of the one that macOS draws.
    private func clock(at date: Date, unit: Double) -> some View {
        VStack(spacing: 0) {
            Text(date, format: .dateTime.weekday().day().month()).font(.system(size: 25 * unit, weight: .semibold)).opacity(0.8)
            Text(date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                .font(.system(size: 124 * unit, weight: .semibold)).lineLimit(1)
        }
        .foregroundStyle(.white)
    }

    /// Nothing stays in one spot for hours, which some displays would remember.
    private func drift(at date: Date) -> CGSize {
        let minute = (date.timeIntervalSinceReferenceDate / 60).rounded(.down)
        return CGSize(width: sin(minute * 0.7) * 3 * LockScreenLayout.drift, height: cos(minute * 0.9) * LockScreenLayout.drift)
    }

    private func card(_ kind: StudioKind, at date: Date, scale: Double) -> some View {
        let photo = content.data?.studio.look(kind).photo.flatMap { content.photos[$0] }
        return WidgetCard(kind: kind, entry: GoalEntry(date: date, data: content.data, photo: photo, github: content.github,
                                                      song: content.song, cover: content.cover),
                          family: LockScreenLayout.family(of: kind), preview: true, isOnPicture: true)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: LockScreenLayout.width(of: kind) * scale, height: 164 * scale, alignment: .topLeading)
    }
}
