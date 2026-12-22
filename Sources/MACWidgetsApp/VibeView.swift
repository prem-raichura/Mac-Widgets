import AppKit
import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI
import WidgetKit

/// What is on each page, in one scrolling frame.
struct PageContent: View {
    let page: AppPage
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    let updates: Updates
    /// Why the theme stands still, or nil while it moves.
    let rest: String?
    @Environment(\.pageMargin) private var margin

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                Group {
                    switch page {
                    case .github: GitHubPage(model: model, gitHub: gitHub)
                    case .music: SongsPage(model: model, gitHub: gitHub, songs: songs)
                    case .weather: WeatherPage(model: model, gitHub: gitHub)
                    case .focus: FocusPage(model: model)
                    case .nimbus: PetPage(model: model, gitHub: gitHub)
                    case .moods: MoodsPage(model: model, gitHub: gitHub)
                    case .lockScreen: LockScreenPage(model: model, gitHub: gitHub, songs: songs, rest: rest)
                    case .themes: ThemesPage(model: model, rest: rest)
                    case .widgets: WidgetsPage(model: model, gitHub: gitHub, songs: songs)
                    case .settings: SettingsPage(model: model, updates: updates)
                    case .today: TodayView(model: model, gitHub: gitHub, songs: songs)
                    case .dates: DatesPage(model: model)
                    case .numbers: NumbersPage(model: model)
                    case .habits: HabitsPage(model: model)
                    case .milestones: MilestonesPage(model: model)
                    }
                }
                .frame(maxWidth: page.contentWidth, alignment: .topLeading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, margin)
                .padding(.top, 24)
                .padding(.bottom, 96)   // Keeps the hills of a theme in view.
                .reportsRoom()
            }
            .scrollBounceBehavior(.basedOnSize)
            .environment(\.pageScroll, scroll)
        }
    }
}

/// The theme's pictures are dark in light mode too, so the window follows them while one is shown.
struct WindowLook: NSViewRepresentable {
    let isDark: Bool

    final class Anchor: NSView {
        var isDark = false { didSet { follow() } }
        override func viewDidMoveToWindow() { follow() }
        private func follow() {
            guard let window else { return }
            let name: NSAppearance.Name? = isDark ? .darkAqua : nil
            if window.appearance?.name != name { window.appearance = name.flatMap(NSAppearance.init(named:)) }
        }
    }

    func makeNSView(context: Context) -> Anchor { Anchor() }
    func updateNSView(_ view: Anchor, context: Context) { if view.isDark != isDark { view.isDark = isDark } }
}

/// The picture of the theme with the moving part in front, or nothing, which leaves the window's glass.
struct VibeBackdrop: View {
    let vibe: VibeSettings
    let today: Day
    let rules: MotionRules

    var body: some View {
        if vibe.shows(.app, on: today) {
            let theme = vibe.theme(on: today)
            ZStack {
                ThemeArt(theme, scene: vibe.scene, day: today, showsFlakes: rules.isPaused)
                SceneView(theme: theme, intensity: vibe.intensity, isPaused: rules.isPaused, tracksVisibility: true)
                // Scrolling can place a label over the sun or a moving light.
                if theme.skyPalette != nil { Color.black.opacity(0.75) }   // Skies and festivals.
            }
            .accessibilityHidden(true)
        }
    }
}

/// A widget as a button. A click opens the page it belongs to.
struct LiveCard: View {
    let kind: StudioKind
    let family: WidgetFamily
    let model: AppModel
    let gitHub: GitHubAccount
    var songs: SongWatcher?
    /// Compared with the size on the desktop.
    var scale = 1.0
    /// On the lock screen.
    var isOnPicture = false
    var hasMusicButtons = true
    var action: (() -> Void)?
    @State private var photo: CGImage?
    @State private var cover: CGImage?
    @State private var storedWeather: Weather?
    @Environment(WeatherService.self) private var weatherService: WeatherService?
    @Environment(FocusController.self) private var focus: FocusController?

    var body: some View {
        let width = family == .systemSmall ? 164.0 : 344, height = family == .systemLarge ? 344.0 : 164
        // Draws again from time to time, because a card also says when its counts are old.
        // The Greeting's clock moves on each minute.
        let card = TimelineView(.periodic(from: .now, by: kind == .greeting ? 60 : 300)) { time in
            WidgetCard(kind: kind, entry: GoalEntry(date: time.date, data: model.data, photo: photo, github: gitHub.activity,
                                                   song: songs?.song, cover: cover, weather: weatherService?.weather ?? storedWeather),
                       family: family, preview: true, isInteractive: (kind == .song && hasMusicButtons) || ((kind == .focus || kind == .moods) && !isOnPicture),
                       isOnPicture: isOnPicture)
        }
            .task(id: model.data.studio.look(kind).photo) { photo = model.photo(model.data.studio.look(kind).photo) }
            .task(id: songs?.song?.cover) { cover = model.cover(songs?.song) }
            // Without the service, as on the lock screen, the kept weather.
            .task(id: kind) { if kind == .weather || kind == .greeting { storedWeather = Store().loadWeather() } }
            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.primary.opacity(0.09)) }
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: width * scale, height: height * scale, alignment: .topLeading)
        // The song card has buttons of its own. They work here as on the desktop.
        let live = card.environment(\.openURL, OpenURLAction { url in
            switch DeepLink(url: url) {
            case .song(let command)?:
                songs?.perform(command)
                return .handled
            case .focus(let action)?:
                focus?.perform(action)
                return .handled
            case .mood(let level)?:
                model.setMood(level)
                return .handled
            default:
                return .systemAction
            }
        })
        if let action {
            Button(action: action) { live.contentShape(.rect(cornerRadius: 24 * scale)) }.buttonStyle(CardButtonStyle())
        } else {
            live
        }
    }
}

struct CardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .shadow(color: .black.opacity(hovering ? 0.22 : 0.1), radius: hovering ? 12 : 6, y: hovering ? 6 : 3)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .animation(reduceMotion ? nil : .smooth(duration: 0.18), value: hovering)
            .onHover { hovering = $0 }
    }
}

/// What runs right now, as cards that open their page. Part of Today.
struct LiveCards: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    /// Without the room for a scroll bar.
    let width: Double

    /// Two medium cards fill a row, whatever the width of the window.
    private var scale: Double { min(1.3, max(0.85, (width - 18) / 688)) }

    var body: some View {
        FlowLayout(spacing: 18) {
            LiveCard(kind: .greeting, family: .systemMedium, model: model, gitHub: gitHub, scale: scale) { model.openStudio(.greeting) }
            LiveCard(kind: .commits, family: .systemMedium, model: model, gitHub: gitHub, scale: scale) { model.show(.github) }
            LiveCard(kind: .contributions, family: .systemMedium, model: model, gitHub: gitHub, scale: scale) { model.show(.github) }
            LiveCard(kind: .song, family: .systemMedium, model: model, gitHub: gitHub, songs: songs, scale: scale) { model.show(.music) }
            LiveCard(kind: .weather, family: .systemMedium, model: model, gitHub: gitHub, scale: scale) { model.show(.weather) }
            LiveCard(kind: .focus, family: .systemMedium, model: model, gitHub: gitHub, scale: scale) { model.show(.focus) }
            LiveCard(kind: .moods, family: .systemMedium, model: model, gitHub: gitHub, scale: scale) { model.show(.moods) }
            Button { model.show(.themes) } label: {
                themeCard.scaleEffect(scale, anchor: .topLeading)
                    .frame(width: 344 * scale, height: 164 * scale, alignment: .topLeading)
            }
            .buttonStyle(CardButtonStyle())
        }
    }

    private var themeCard: some View {
        let vibe = model.data.studio.vibe
        let theme = vibe.theme(on: model.today)
        return ZStack(alignment: .topLeading) {
            ThemeArt(theme == .none ? .snow : theme, scene: vibe.scene, day: model.today)
            VStack(alignment: .leading, spacing: 4) {
                Text("Themes").font(.system(size: 13, weight: .medium)).opacity(0.92)
                Spacer()
                Text(theme == .none ? "Let it snow" : theme.name).font(.system(size: 28))
                Text(theme == .none ? "Choose a theme for your Mac" : "Change the theme").font(.system(size: 12)).opacity(0.92)
            }
            .foregroundStyle(.white)
            .padding(16)
            .padding(.bottom, 10)
        }
        .frame(width: 344, height: 164)
        .clipShape(.rect(cornerRadius: 24))
        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.primary.opacity(0.09)) }
        .contentShape(.rect(cornerRadius: 24))
    }
}

private struct GitHubPage: View {
    let model: AppModel
    let gitHub: GitHubAccount

    var body: some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 18) {
                LiveCard(kind: .commits, family: .systemMedium, model: model, gitHub: gitHub)
                LiveCard(kind: .contributions, family: .systemMedium, model: model, gitHub: gitHub)
                Button("Style these widgets", systemImage: "slider.horizontal.3") { model.openStudio(.commits) }
                    .buttonStyle(AddLinkStyle())
            }
            .frame(width: 344)
            GitHubPanel(account: gitHub, goal: Binding(
                get: { model.data.studio.github }, set: { goal in model.update { $0.studio.github = goal } }), showsGoal: true)
                .frame(maxWidth: 380, alignment: .leading)
                .vibePanel(model.data.studio.vibe)
        }
    }
}

extension View {
    /// Keeps text calm in front of a moving theme.
    func vibePanel(_ vibe: VibeSettings) -> some View {
        padding(20).background(vibe.surface, in: .rect(cornerRadius: 20))
    }
}

extension VibeSettings {
    /// Nearly solid with a theme, so that nothing moves behind text.
    var surface: Color {
        // With festivals only, there is a theme on some days and no colours of its own.
        shows(.app) && colors.count > 1 ? colors[1].opacity(0.9) : .primary.opacity(0.035)
    }
}

/// Puts views next to each other and starts a new row when the width is used up.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let spots = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? spots.map(\.maxX).max() ?? 0, height: spots.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, spot) in zip(subviews, arrange(subviews, width: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + spot.minX, y: bounds.minY + spot.minY), proposal: ProposedViewSize(spot.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        return subviews.map { view in
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width + 0.5 {   // Sizes that fill a row exactly may be a hair wider.
                x = 0
                y += row + spacing
                row = 0
            }
            defer {
                x += size.width + spacing
                row = max(row, size.height)
            }
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
}
