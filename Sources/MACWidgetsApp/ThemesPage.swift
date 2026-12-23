import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI
import WidgetKit

/// Themes: one big moving picture with a widget on it, and all of them in a strip below (D-023).
struct ThemesPage: View {
    let model: AppModel
    /// Why motion stands still, or nil.
    let rest: String?
    /// What the big picture shows. Nil follows the theme of today.
    @State private var picked: VibeTheme?
    @FocusState private var focus: Stop?
    @Environment(\.designAppearance) private var appearance

    private enum Stop: Hashable { case action, automatic, strip }

    private var vibe: VibeSettings { model.data.studio.vibe }
    private var shown: VibeTheme { picked ?? vibe.theme(on: model.today) }

    var body: some View {
        let header = ThemeHeader.make(shown, vibe: vibe, today: model.today, rest: rest)
        VStack(alignment: .leading, spacing: 14) {
            top(header).arrives(0)
            ThemePreview(theme: shown, model: model, isResting: rest != nil)
                .aspectRatio(2.2, contentMode: .fit)
                .clipShape(.rect(cornerRadius: RadiusToken.tile.rawValue))
                .overlay { RoundedRectangle(cornerRadius: RadiusToken.tile.rawValue, style: .continuous).strokeBorder(Color(GlassMaterial.resolve(.reading, in: appearance).rim)) }
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(shown == .none ? "Your desktop without a theme" : "\(shown.name) on your desktop")
                .arrives(1)
            ThemeStrip(shown: shown, used: vibe.theme(on: model.today), vibe: vibe, today: model.today) { picked = $0 }
                .focused($focus, equals: .strip)
                .arrives(2)
            if !header.notes.isEmpty {
                Text(header.notes.joined(separator: " ")).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
                    .fixedSize(horizontal: false, vertical: true).arrives(3)
            }
        }
    }

    private func top(_ header: ThemeHeader) -> some View {
        HStack(spacing: 8) {
            Text(header.title).designType(.title).foregroundStyle(Color.token(.textPrimary, in: appearance)).lineLimit(1).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            if header.action == .inUse {
                // A state and not a button: a faded one could not be read.
                HStack(spacing: 5) {
                    Image(systemName: "checkmark").fontWeight(.bold).accessibilityHidden(true)
                    Text(header.action.title)
                }
                .designType(.chip).foregroundStyle(Color(SidebarLook.look(in: appearance).selectedText))
                .padding(.horizontal, 12).frame(minHeight: 28)
                .background(Color.token(.brandBlue, in: appearance).opacity(0.14), in: Capsule())
            } else {
                Button(header.action.title) { act(header.action) }
                    .crystalButton(header.action.leads ? .primary : .secondary, small: true)
                    .focused($focus, equals: .action)
            }
            Button("Automatic") { toggleAutomatic() }
                .crystalButton(vibe.theme == .automatic ? .primary : .secondary, small: true)
                .focused($focus, equals: .automatic)
                .help("Follow the season and festivals")
                .accessibilityAddTraits(vibe.theme == .automatic ? .isSelected : [])
            Button("Options") { model.ask(.themeOptions(shown), from: .themeOptions) }
                .crystalButton(.secondary, small: true)
                .takesFocusBack(model, as: .themeOptions)
                .help("Where the theme shows, and how much of it")
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(minHeight: 32)
    }

    private func act(_ action: ThemeHeader.Action) {
        switch action {
        case .use:
            let theme = shown
            guard model.update({ $0.studio.vibe.theme = theme }) else { return }
            // "In use" is no button, and so cannot keep the keyboard.
            if focus == .action { focus = .strip }
            model.say(Notice(text: "Theme changed."))
        case .inUse: break
        case .showFestival(let festival): model.update { $0.studio.vibe.set(festival, shown: true) }
        case .hideFestival(let festival): model.update { $0.studio.vibe.set(festival, shown: false) }
        }
    }

    /// Turned off, the picture that somebody is looking at stays.
    private func toggleAutomatic() {
        let turnsOn = vibe.theme != .automatic, today = model.today
        if model.update({ $0.studio.vibe.setAutomatic(turnsOn, on: today) }) { picked = nil }
    }
}

/// A piece of the desktop with `theme` on it, whatever theme is in use.
private struct ThemePreview: View {
    let theme: VibeTheme
    let model: AppModel
    let isResting: Bool
    @Environment(\.designIsSeen) private var isSeen
    @Environment(\.colorScheme) private var scheme

    /// On a festival's own day, because some of its pictures differ from night to night.
    private var day: Day { theme.festival.map { Festival.previewDay($0, from: model.today) } ?? model.today }

    var body: some View {
        let vibe = model.data.studio.vibe
        // The desktop follows the Mac, whatever the app itself was told to be.
        let isLight = DesktopColours.scheme(model.data.appearance.scheme, own: scheme, macIsDark: MacColours.shared.isDark) == .light
        ZStack(alignment: .topLeading) {
            if theme == .none {
                Wallpaper(file: Wallpaper.current)
            } else {
                // Drawn as for a whole screen and made small: in the size of a widget the pictures are darker and simpler.
                GeometryReader { box in
                    ThemeArt(theme, scene: vibe.scene, day: day, showsFlakes: isResting, inDaylight: isLight).frame(width: 1320, height: 600)
                        .scaleEffect(box.size.width / 1320, anchor: .topLeading)
                }
                SceneView(theme: theme, intensity: vibe.intensity, isPaused: isResting || !isSeen, tracksVisibility: true, inDaylight: isLight).id(theme)
            }
            widget.scaleEffect(0.9, anchor: .topLeading).padding(20)
        }
        .clipped()
    }

    private var widget: some View {
        var data = model.data.dateGoals.isEmpty ? AppData.sample : model.data
        data.studio.vibe = model.data.studio.vibe
        data.studio.vibe.festivals = false
        data.studio.vibe.theme = theme
        return WidgetCard(kind: .goal1, entry: GoalEntry(date: model.today.startOfDay(), data: data, photo: model.photo(data.studio.look(.goal1).photo)),
                          family: .systemSmall, preview: true)
            .modifier(DesktopColours(model: model))
            .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
    }
}

/// All themes side by side. One stop for the Tab key; the arrows choose what the big picture shows.
private struct ThemeStrip: View {
    let shown: VibeTheme
    let used: VibeTheme
    let vibe: VibeSettings
    let today: Day
    let pick: (VibeTheme) -> Void
    /// Where the strip goes on.
    @State private var more = Edges(before: false, after: true)
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Edges: Equatable { let before: Bool, after: Bool }
    private static let size = CGSize(width: 112, height: 70)

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 22) {
                    ForEach(ThemeShelf.groups) { group in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(group.title).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance))
                            HStack(spacing: 10) { ForEach(group.themes) { tile($0).id($0) } }
                        }
                    }
                }
                .padding(6)
            }
            .onScrollGeometryChange(for: Edges.self) { place in
                Edges(before: place.contentOffset.x > 2, after: place.contentOffset.x + place.containerSize.width < place.contentSize.width - 2)
            } action: { more = $1 }
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(more.before ? 0 : 1), .black], startPoint: .leading, endPoint: .trailing).frame(width: 32)
                    Color.black
                    LinearGradient(colors: [.black, .black.opacity(more.after ? 0 : 1)], startPoint: .leading, endPoint: .trailing).frame(width: 32)
                }
            }
            .onChange(of: shown, initial: true) { old, new in
                withAnimation(reduceMotion || old == new ? nil : .token(.arrive)) { scroll.scrollTo(new, anchor: .center) }
            }
        }
        .padding(-6)
        .focusRing(RoundedRectangle(cornerRadius: RadiusToken.tile.rawValue), isShown: focused, dark: appearance.dark)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { move(-1) }
        .onKeyPress(.rightArrow) { move(1) }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)   // macOS gives the value of an element without a role to nobody.
        .accessibilityLabel("Themes")
        .accessibilityValue(name(shown) + (shown == used ? ", in use" : ""))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: _ = move(1)
            case .decrement: _ = move(-1)
            @unknown default: break
            }
        }
        .accessibilityActions { ForEach(ThemeShelf.themes) { theme in Button(name(theme)) { pick(theme) } } }
    }

    private func name(_ theme: VibeTheme) -> String { theme == .none ? "No theme" : theme.name }

    private func move(_ step: Int) -> KeyPress.Result {
        pick(ThemeShelf.step(from: shown, by: step))
        return .handled
    }

    private func tile(_ theme: VibeTheme) -> some View {
        let isShown = theme == shown, shape = RoundedRectangle(cornerRadius: RadiusToken.control.rawValue, style: .continuous)
        return Button { pick(theme) } label: {
            Group {
                if theme == .none {
                    Image(systemName: "circle.slash").font(.system(size: IconSize.tile.rawValue)).foregroundStyle(Color.token(.textSecondary, in: appearance)).padding(.bottom, 14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.token(.brandBlue, in: appearance).opacity(0.10))
                } else {
                    // Drawn as for a whole screen and made small, so that the hills in the distance are in it.
                    ThemeArt(theme, scene: vibe.scene, day: today, inDaylight: !appearance.dark).frame(width: 960, height: 600).scaleEffect(Self.size.width / 960, anchor: .topLeading)
                        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
                }
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .overlay(alignment: .bottomLeading) {
                // Always dark on white, because the pictures have every colour.
                HStack(spacing: 3) {
                    if theme == used { Image(systemName: "checkmark").fontWeight(.bold) }
                    Text(name(theme)).lineLimit(1).minimumScaleFactor(0.8)
                }
                .designType(.caption).foregroundStyle(Color.token(.textPrimary, dark: false))
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(.white.opacity(0.9), in: Capsule())
                .padding(5)
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(Color.token(.textPrimary, in: appearance).opacity(0.14)) }
            .overlay { if isShown { shape.inset(by: -3).stroke(Color.token(.brandBlue, in: appearance), lineWidth: 2.5) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(name(theme))
    }
}

extension VibeTheme {
    var symbol: String {
        switch self {
        case .none: "circle.slash"
        case .blossoms: "camera.macro"
        case .rain: "cloud.rain"
        case .leaves: "leaf"
        case .snow: "snowflake"
        case .automatic: "calendar"
        case .stars: "sparkles"
        case .aurora: "waveform.path"
        case .sunset: "sunset"
        case .vinyl: "opticaldisc"
        case .cassette: "recordingtape"
        case .pixel: "square.grid.3x3.fill"
        case .christmas: "tree"
        case .newYear: "party.popper"
        case .diwali: "flame"
        case .holi: "paintpalette"
        case .ganeshChaturthi: "sparkle"
        case .navratri: "circle.hexagongrid"
        case .rakshaBandhan: "heart.circle"
        }
    }
}
