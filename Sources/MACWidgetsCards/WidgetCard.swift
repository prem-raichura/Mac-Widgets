import MACWidgetsCore
import SwiftUI
import WidgetKit

public extension StudioKind {
    var sizes: [WidgetFamily] { cardSizes.map(\.family) }
}

public extension CardSize {
    var family: WidgetFamily {
        switch self {
        case .small: .systemSmall
        case .medium: .systemMedium
        case .large: .systemLarge
        }
    }

    /// The size of a card in the app.
    var points: CGSize { CGSize(width: self == .small ? 164 : 344, height: self == .large ? 344 : 164) }
}

public extension WidgetLook.Face {
    var design: Font.Design {
        switch self {
        case .system, .caveat: .default
        case .rounded, .mixed: .rounded
        case .serif: .serif
        case .mono: .monospaced
        }
    }

    /// Caveat writes smaller than the system faces, so it is drawn a fifth larger to sit beside them.
    func font(size: CGFloat, weight: Font.Weight, script: Bool = false) -> Font {
        guard isHandwritten(script: script, size: size) else { return .system(size: size, weight: weight, design: design) }
        CardFonts.ensureRegistered()
        return .custom(CardFonts.caveat, size: size * 1.2).weight(weight)
    }
}

public extension WidgetLook.Face {
    /// Below this, handwriting is hard to read.
    static var smallestHandwriting: CGFloat { 12 }

    /// `script` is a greeting, a word of a sentence, or "Playing" (D-030).
    func isHandwritten(script: Bool, size: CGFloat) -> Bool { self == .caveat || (self == .mixed && script && size >= Self.smallestHandwriting) }
}

/// Caveat leans out of its own width, and a text in a window is cut off there. This gives its ink the room it needs, without
/// moving anything.
struct Handwriting: TextRenderer {
    let size: CGFloat
    var displayPadding: EdgeInsets { EdgeInsets(top: size * 0.1, leading: size * 0.15, bottom: size * 0.1, trailing: size * 0.4) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) { for line in layout { context.draw(line) } }
}

private struct InAppKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// A card that the app draws itself. Nothing says that macOS keeps a text renderer in a widget on the desktop.
    var cardIsInApp: Bool {
        get { self[InAppKey.self] }
        set { self[InAppKey.self] = newValue }
    }
}

private struct HandwritingRoom: ViewModifier {
    let size: CGFloat
    @Environment(\.cardIsInApp) private var isInApp

    func body(content: Content) -> some View { if isInApp { content.textRenderer(Handwriting(size: size * 1.2)) } else { content } }
}

extension View {
    /// Room for the ink of Caveat in this size.
    func handwriting(size: CGFloat) -> some View { modifier(HandwritingRoom(size: size)) }
}

private struct CardFont: ViewModifier {
    @Environment(\.widgetLook) private var look
    let size: CGFloat
    let emphasis: Bool
    let isFigure: Bool
    let script: Bool
    func body(content: Content) -> some View {
        // A figure is bold in every case, and the chosen weight goes up from there.
        let weight: Font.Weight = switch look.weight {
        case .regular: isFigure ? .bold : emphasis ? .medium : .regular
        case .medium: isFigure ? .heavy : emphasis ? .semibold : .medium
        case .bold: isFigure ? .black : .bold
        }
        let styled = content.font(look.font.font(size: size, weight: weight, script: script))
        if look.font.isHandwritten(script: script, size: size) { styled.handwriting(size: size) } else { styled }
    }
}

private struct SmallPrint: ViewModifier {
    @Environment(\.widgetLook) private var look
    let size: CGFloat
    let weight: Font.Weight
    func body(content: Content) -> some View { content.font(.system(size: size, weight: weight, design: look.font == .caveat ? .rounded : look.font.design)) }
}

private struct NumberMotion: ViewModifier {
    @Environment(\.widgetLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduce
    let value: String
    func body(content: Content) -> some View {
        let animate = !reduce && look.motion != .off
        content
            .contentTransition(animate ? (look.motion == .roll ? .numericText() : .opacity) : .identity)
            .animation(animate ? .smooth(duration: 0.36) : nil, value: value)
    }
}

extension View {
    /// `isFigure` is the one thing a widget says loudest: its number, or the name of a song.
    func cardFont(_ size: CGFloat, emphasis: Bool = false, isFigure: Bool = false, script: Bool = false) -> some View {
        modifier(CardFont(size: size, emphasis: emphasis, isFigure: isFigure, script: script))
    }
    /// Letters too small to be written by hand, whatever typeface somebody chose.
    func smallPrint(_ size: CGFloat, weight: Font.Weight = .regular) -> some View { modifier(SmallPrint(size: size, weight: weight)) }
    func numberMotion(_ text: String) -> some View { modifier(NumberMotion(value: text)) }
}

/// Crystal glass, drawn (D-029). A widget cannot blur what is behind it, so nothing of the wallpaper comes through, and the
/// words read the same over every one.
struct Frost: View {
    /// In the app the card has its own corners; on the desktop macOS gives them.
    let isPreview: Bool
    /// On the lock screen and the screen saver, where the theme or the wallpaper may shine through a little.
    var isOnPicture = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark || isOnPicture, shades = isOnPicture ? [WidgetFrost.onPicture, WidgetFrost.onPicture] : WidgetFrost.shades(dark: dark)
        GeometryReader { space in
            let reach = max(space.size.width, space.size.height), peach = Color(WidgetFrost.peach(dark: dark)), blue = Color(WidgetFrost.blue(dark: dark))
            LinearGradient(colors: shades.map { Color($0) }, startPoint: .top, endPoint: .bottom)
            if !isOnPicture {
                RadialGradient(colors: [peach, peach.opacity(0)], center: UnitPoint(x: 0.08, y: 0), startRadius: 0, endRadius: reach * 0.8)
                RadialGradient(colors: [blue, blue.opacity(0)], center: UnitPoint(x: 1, y: 1), startRadius: 0, endRadius: reach * 0.8)
            }
            // The light that the edge catches.
            Capsule().fill(.white.opacity(dark ? 0.18 : 0.85)).frame(width: max(space.size.width * 0.58 - 16, 0), height: 2).offset(x: 16, y: 6)
        }
        .overlay {
            let rim = Color.white.opacity(isOnPicture ? 0.2 : dark ? 0.18 : 0.95)
            if isPreview { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(rim) } else { ContainerRelativeShape().strokeBorder(rim) }
        }
    }
}

/// SwiftUI draws the same layout for the Studio preview and for the desktop.
public struct WidgetCard: View {
    public let kind: StudioKind
    public let entry: GoalEntry
    public let family: WidgetFamily
    private let preview: Bool
    private let isInteractive: Bool
    /// On the lock screen, over a wallpaper that can have any colour.
    private let isOnPicture: Bool
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(kind: StudioKind, entry: GoalEntry, family: WidgetFamily, preview: Bool = false, isInteractive: Bool = false,
                isOnPicture: Bool = false) {
        self.kind = kind
        self.entry = entry
        self.family = family
        self.preview = preview
        self.isInteractive = isInteractive
        self.isOnPicture = isOnPicture
    }

    private var theme: VibeTheme { entry.data?.studio.vibe.theme(on: entry.today) ?? .none }

    /// The season by day, behind a widget in light mode whose words are then dark.
    private func light(_ style: WidgetLook) -> Daylight? { style.background == .theme && scheme == .light ? theme.daylight : nil }

    var look: WidgetLook {
        var value = entry.data?.studio.look(kind, themed: !isOnPicture) ?? WidgetLook()
        if (!preview && (mode != .fullColor || !showsBackground)) || (value.background == .photo && entry.photo == nil)
            || (value.background == .theme && (theme == .none || isOnPicture)) || (value.background == .cover && entry.song?.tint == nil) {
            value.background = .plain
        }
        // Blue would fight with the colour of most covers.
        if value.background == .cover, value.accent == .blue { value.accent = .graphite }
        return value
    }

    public var body: some View {
        let style = look
        let card = content
            .foregroundStyle(.ink)
            .contentTransition(reduce || style.motion == .off ? .identity : .opacity)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.widgetLook, style)
            .environment(\.cardIsInApp, preview)
            .environment(\.colorScheme, style.background == .plain || light(style) != nil ? scheme : .dark)
            .transaction { transaction in
                if reduce || style.motion == .off { transaction.animation = nil; transaction.disablesAnimations = true }
            }
        if preview {
            card.padding(style.margin)
                .frame(width: family == .systemSmall ? 164 : 344, height: family == .systemLarge ? 344 : 164)
                .background { backdrop(style) }
                .clipShape(.rect(cornerRadius: 24))
                .allowsHitTesting(isInteractive)
        } else {
            // macOS has its own margin around it already.
            card.padding(style.margin - 16).containerBackground(for: .widget) { backdrop(style) }
        }
    }

    private func backdrop(_ style: WidgetLook) -> some View {
        // Behind dark words a picture gets calmer by becoming lighter.
        ground(style).overlay {
            if [.gradient, .theme, .cover].contains(style.background) { Color(light(style) == nil ? .black : .white).opacity(style.shade) }
        }
    }

    @ViewBuilder private func ground(_ style: WidgetLook) -> some View {
        // A theme background on a day without a theme (festivals only): the plain one.
        switch style.background == .theme && theme == .none ? .plain : style.background {
        case .plain:
            Frost(isPreview: preview, isOnPicture: isOnPicture)
        case .gradient:
            let tint = style.accent.color(dark: false)
            LinearGradient(colors: [tint.opacity(0.85), tint.opacity(0.32), .black.opacity(0.96)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .background(.black)
                .overlay(.black.opacity(0.22))
        case .cover:
            if Self.coverFillsBackground(kind, look: style), let cover = entry.cover {
                // Covers are kept small, so a little blur hides their pixels; the dark keeps white words readable.
                GeometryReader { proxy in
                    Image(decorative: cover, scale: 1)
                        .resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .blur(radius: 3, opaque: true)
                        .clipped()
                        .overlay(.black.opacity(0.55))
                        .overlay(LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.35)], startPoint: .top, endPoint: .bottom))
                }
            } else {
                (entry.song?.tintColor ?? .black).overlay {
                    LinearGradient(colors: [.white.opacity(0.04), .black.opacity(0.42)], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
        case .theme:
            ThemeArt(theme, scene: entry.data?.studio.vibe.scene ?? .dusk, day: entry.today, inDaylight: light(style) != nil)
                .overlay { if let light = light(style) { Color(light.mist) } }
        case .photo:
            if let photo = entry.photo {
                let anchor: Alignment = style.position == .start ? .topLeading : style.position == .end ? .bottomTrailing : .center
                GeometryReader { proxy in
                    Image(decorative: photo, scale: 1)
                        .resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: anchor)
                        .clipped()
                        .overlay(.black.opacity(style.dim))
                        .overlay(LinearGradient(colors: [.black.opacity(0.18), .clear, .black.opacity(0.25)],
                                                startPoint: .top, endPoint: .bottom))
                }
            }
        }
    }

    /// The sentence this card shows, or nil for the Standard card: also when the widget would show a notice.
    /// A song said as a sentence stands on its cover, darkened, instead of on the cover's colour.
    nonisolated public static func coverFillsBackground(_ kind: StudioKind, look: WidgetLook) -> Bool {
        kind == .song && look.layout == .sentence && look.background == .cover
    }

    nonisolated public static func sentence(_ kind: StudioKind, entry: GoalEntry, look: WidgetLook) -> Sentence? {
        guard look.layout == .sentence, kind.hasSentence, let data = entry.data else { return nil }
        return Sentences.make(kind, data: data, at: entry.date, today: entry.today, github: entry.github, song: entry.song,
                              weather: entry.weather)
    }

    @ViewBuilder private var content: some View {
        if let sentence = Self.sentence(kind, entry: entry, look: look) {
            SentenceCard(sentence: sentence, hasButtons: !isOnPicture || isInteractive, linksWork: !preview || isInteractive,
                         isSmall: family == .systemSmall)
        } else {
            standard
        }
    }

    @ViewBuilder private var standard: some View {
        switch kind {
        case .heatmap: GoalHeatmapView(entry: entry, family: family)
        case .goal1, .goal2, .goal3:
            CountdownView(entry: entry, slot: StudioKind.countdowns.firstIndex(of: kind) ?? 0)
        case .calendar: HabitCalendarView(entry: entry, family: family)
        case .habitMap: HeatmapView(entry: entry, family: family)
        case .streak: HabitView(entry: entry, family: family)
        case .number: NumberView(entry: entry, family: family)
        case .today: TodaySummary(entry: entry, family: family)
        case .greeting: GreetingCard(entry: entry, hasLinks: !preview)
        case .year: YearView(today: entry.today, family: family)
        case .list: GoalListView(entry: entry, family: family)
        case .deadlines: WeeklyDeadlines(entry: entry, family: family)
        case .milestone: MilestoneSummary(entry: entry, family: family)
        case .study: StudyDaysCard(entry: entry, family: family)
        case .weekly: WeeklyTargetCard(entry: entry, family: family)
        case .commits: GitHubCommitsCard(entry: entry, family: family)
        case .contributions: GitHubContributionsCard(entry: entry, family: family)
        case .weather: WeatherCard(entry: entry, family: family)
        case .moon: MoonCard(entry: entry)
        case .focus: FocusCard(entry: entry, family: family, hasButtons: !isOnPicture || isInteractive)
        case .song: SongCard(entry: entry, family: family, isInApp: preview, hasButtons: !isOnPicture || isInteractive)
        case .moods: MoodsCard(entry: entry, family: family, hasButtons: !isOnPicture || isInteractive)
        }
    }
}
