import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI

extension AppPage {
    /// The pages with the theme's moving picture behind them. Lists, Focus, settings and the names of the widgets need
    /// calm glass.
    /// Themes, Widgets and Lock screen have a big picture of their own.
    var showsTheme: Bool { section == nil && ![.focus, .themes, .widgets, .lockScreen, .settings].contains(self) }

    /// What the big picture shows is the title: a theme or a widget.
    var bringsItsTitle: Bool { [.themes, .widgets].contains(self) }

    /// Text keeps a comfortable width; pages with previews may grow wider (D-042).
    var contentWidth: Double { [.themes, .widgets, .lockScreen, .nimbus].contains(self) ? 960 : 720 }
}

/// The width inside a page's scroll view.
struct ContentRoom: PreferenceKey {
    static let defaultValue = Double.infinity
    static func reduce(value: inout Double, nextValue: () -> Double) { value = min(value, nextValue()) }
}

extension View {
    /// Tells the page's title how wide the scrolling content under it is.
    func reportsRoom() -> some View {
        background { GeometryReader { Color.clear.preference(key: ContentRoom.self, value: $0.size.width) } }
    }
}

/// The room left and right of a page's content. Narrow windows give it to the content.
enum PageMargin {
    static let wide = 52.0
    static func width(for pageWidth: Double) -> Double { pageWidth < 800 ? 24 : wide }
}

private struct PageMarginKey: EnvironmentKey { static let defaultValue = PageMargin.wide }

/// Scrolls the page. Nil outside of one.
private struct PageScrollKey: EnvironmentKey { static var defaultValue: ScrollViewProxy? { nil } }

extension EnvironmentValues {
    var pageScroll: ScrollViewProxy? {
        get { self[PageScrollKey.self] }
        set { self[PageScrollKey.self] = newValue }
    }

    var pageMargin: Double {
        get { self[PageMarginKey.self] }
        set { self[PageMarginKey.self] = newValue }
    }
}

/// The page next to the sidebar. A new one slides in from its place in the sidebar and settles (D-037).
struct PageHost: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    let updates: Updates
    let rules: MotionRules
    /// Read by a page as it leaves, when its own view is no longer updated.
    @State private var travel = Travel()
    @State private var width = 800.0
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let page = model.page
        let _ = travel.go(to: page)
        ZStack {
            PageFrame(page: page, model: model, gitHub: gitHub, songs: songs, updates: updates, rules: rules)
                .id(page)
                .transition(transition)
        }
        // One for all pages, so that the snow falls on while the pages change.
        .background {
            ZStack {
                let vibe = model.data.studio.vibe
                if page.showsTheme, vibe.shows(.app, on: model.today) {
                    VibeBackdrop(vibe: vibe, today: model.today, rules: rules).transition(.opacity)
                }
            }
        }
        .animation(.token(.arrive, lowPower: appearance.lowPower, reduceMotion: reduceMotion), value: page)
        // A page that needs more room is cut off at its end and never pushes the sidebar away.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
        .environment(\.pageMargin, PageMargin.width(for: width))
    }

    private var transition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .modifier(active: SlideModifier(travel: travel, arriving: true, amount: 1), identity: SlideModifier(travel: travel, arriving: true, amount: 0)),
            removal: .modifier(active: SlideModifier(travel: travel, arriving: false, amount: 1), identity: SlideModifier(travel: travel, arriving: false, amount: 0))
                .animation(.designExit))
    }
}

/// The direction of the newest page change.
@MainActor final class Travel {
    private var page: AppPage?
    private(set) var slide = PageSlide.fromBelow

    func go(to next: AppPage) {
        if let slide = page?.slide(to: next) { self.slide = slide }
        page = next
    }
}

private struct SlideModifier: ViewModifier {
    let travel: Travel
    let arriving: Bool
    let amount: Double

    func body(content: Content) -> some View {
        let down = travel.slide == .fromBelow ? 1.0 : -1
        content
            .offset(y: amount * down * (arriving ? PageSlide.arriving : -PageSlide.leaving))
            .opacity(1 - amount)
            .allowsHitTesting(amount == 0)
    }
}

/// A page with its title and the one action that adds something.
private struct PageFrame: View {
    let page: AppPage
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    let updates: Updates
    let rules: MotionRules
    @Environment(\.colorScheme) private var scheme
    @Environment(\.pageMargin) private var margin
    /// The width of the scrolling content. A scroll bar that is always visible takes some, and the title keeps in line.
    @State private var room = Double.infinity

    var body: some View {
        let vibe = model.data.studio.vibe
        let themed = page.showsTheme && vibe.shows(.app, on: model.today)
        VStack(spacing: 0) {
            if page.bringsItsTitle {
                Color.clear.frame(height: 32)   // Clear of the title bar, which moves the window.
            } else { HStack {
                if page == .today {
                    // The sentence below is the title; the sidebar already says Today.
                    TodayDate(model: model)
                } else {
                    Text(page.label).designType(.title).accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 12)
                addControl
            }
            .frame(maxWidth: page.contentWidth, minHeight: 32)
            .padding(.horizontal, margin)
            .frame(maxWidth: room)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 40)   // Clear of the title bar, which moves the window.
            }
            content.onPreferenceChange(ContentRoom.self) { room = $0 }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The pictures of the themes are dark in light mode too.
        .environment(\.colorScheme, themed ? .dark : scheme)
    }

    private var content: some View {
        PageContent(page: page, model: model, gitHub: gitHub, songs: songs, updates: updates, rest: rules.reason)
    }

    @ViewBuilder private var addControl: some View {
        if page == .today {
            Menu("Add", systemImage: "plus") {
                ForEach(PlannerSection.allCases.filter { $0 != .today }, id: \.self) { section in
                    Button("Add \(section.itemName)") { model.beginAdding(section) }
                }
            }
            .menuIndicator(.hidden)
            .menuStyle(.button)
            .crystalButton(.primary)
            .fixedSize()
            .help("Add a date, number, habit or milestone")
            .takesFocusBack(model, as: .add)
        } else if let section = page.section {
            Button("Add", systemImage: "plus") { model.beginAdding(section) }
                .crystalButton(.primary)
                .keyboardShortcut("n", modifiers: .command)
                .help("Add a \(section.itemName)")
                .accessibilityLabel("Add a \(section.itemName)")
                .takesFocusBack(model, as: .add)
        }
    }
}

/// The date above the sentence. It changes with the clock like the sentence, and at once when the window opens again.
private struct TodayDate: View {
    let model: AppModel
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let _ = model.today
        TimelineView(.everyMinute) { _ in
            Text(TodayView.page(model).date).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
        }
    }
}
