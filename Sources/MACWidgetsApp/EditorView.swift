import AppKit
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI

extension PlannerSection {
    var label: String {
        switch self {
        case .today: "Today"
        case .dates: "Dates"
        case .numbers: "Numbers"
        case .habits: "Habits"
        case .milestones: "Milestones"
        }
    }

    /// What the section's list holds. Today has no list of its own.
    var itemName: String {
        switch self {
        case .today: "item"
        case .dates: "date goal"
        case .numbers: "number goal"
        case .habits: "habit"
        case .milestones: "milestone"
        }
    }
}

struct EditorView: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let motion: MotionWatcher
    let updates: Updates
    let songs: SongWatcher
    @State private var studio: StudioKind?
    @Environment(\.colorScheme) private var scheme

    /// A native window with a standard toolbar, so that the close button, the tabs and Add share one bar.
    static func makeWindow(for model: AppModel, gitHub: GitHubAccount, motion: MotionWatcher, updates: Updates,
                           songs: SongWatcher, wallpaper: WallpaperKeeper? = nil,
                           weather: WeatherService? = nil, focus: FocusController? = nil) -> NSWindow {
        let content = NSHostingController(rootView: EditorView(model: model, gitHub: gitHub, motion: motion, updates: updates, songs: songs)
            .environment(wallpaper).environment(weather).environment(focus))
        content.sceneBridgingOptions = [.toolbars]
        let window = NSWindow(contentViewController: content)
        window.title = "MAC Widgets"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.titleVisibility = .hidden
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .line
        window.setContentSize(NSSize(width: 940, height: 560))
        window.isReleasedWhenClosed = false
        // Opens on the desktop in use, instead of the one where it was left.
        window.collectionBehavior = [.managed, .moveToActiveSpace, .fullScreenPrimary]
        window.center()
        return window
    }

    var body: some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if updates.isBannerShown {
                    VStack(spacing: 0) {
                        Divider()
                        UpdateBanner(updates: updates)
                    }
                    .background {
                        let vibe = model.data.studio.vibe
                        if model.page.area == .vibe, vibe.shows(.app, on: model.today) { vibe.colors(on: model.today)[0] } else { Rectangle().fill(.bar) }
                    }
                }
            }
            .frame(minWidth: 760, maxWidth: .infinity, minHeight: 460, maxHeight: .infinity)
            .background { areaShortcuts }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Area", selection: Binding(get: { model.page.area }, set: { model.show(area: $0) })) {
                        ForEach(AppArea.allCases, id: \.self) { Text($0.label).frame(minWidth: 72).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .help("Command-1 and Command-2")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Widget Studio", systemImage: "slider.horizontal.3") {
                        model.openStudio(model.page.area == .work ? .heatmap : .commits)
                    }
                    .help("Widget Studio · Customize your widgets")
                    .keyboardShortcut(",", modifiers: .command)
                }
                if model.page.area == .work { ToolbarItem(placement: .primaryAction) { addControl } }
            }
            .onChange(of: model.pendingStudio, initial: true) {
                guard let kind = model.pendingStudio else { return }
                model.pendingStudio = nil
                model.isEditing = true
                studio = kind
            }
            .sheet(item: $studio, onDismiss: { model.isEditing = false }) { kind in
                WidgetStudio(model: model, gitHub: gitHub, songs: songs, kind: kind)
            }
            .onAppear { model.refreshToday() }
    }

    @ViewBuilder private var content: some View {
        switch model.page {
        case .work:
            VStack(spacing: 0) {
                PageTabs(model: model)
                TrackerList(model: model)
            }
            .background { PlannerBackdrop() }
            .background { WindowLook(color: nil) }
        case .vibe(let page):
            let vibe = model.data.studio.vibe
            let rules = motion.rules.allowing(battery: vibe.movesOnBattery)
            VStack(spacing: 0) {
                PageTabs(model: model)
                    .background { if vibe.shows(.app, on: model.today) { vibe.colors(on: model.today)[0].ignoresSafeArea(edges: .top) } }
                VibeView(model: model, gitHub: gitHub, songs: songs, page: page, rest: rules.reason)
            }
            .background { VibeBackdrop(vibe: vibe, today: model.today, rules: rules) }
            .background { WindowLook(color: vibe.shows(.app, on: model.today) ? vibe.colors(on: model.today)[0] : nil) }
            // The pictures of the themes are dark in light mode too.
            .environment(\.colorScheme, vibe.shows(.app, on: model.today) ? .dark : scheme)
        }
    }

    /// A picker has no shortcuts of its own.
    private var areaShortcuts: some View {
        Group {
            Button("Work") { model.show(area: .work) }.keyboardShortcut("1", modifiers: .command)
            Button("Vibe") { model.show(area: .vibe) }.keyboardShortcut("2", modifiers: .command)
        }
        .opacity(0)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var addControl: some View {
        if model.section == .today {
            Menu("Add", systemImage: "plus") {
                ForEach(PlannerSection.allCases.filter { $0 != .today }, id: \.self) { section in
                    Button(section.itemName.capitalizedFirst) { model.beginAdding(section) }
                }
            }
            .menuIndicator(.hidden)
            .help("Add a goal, habit or milestone")
        } else {
            Button("Add \(model.section.itemName)", systemImage: "plus") { model.beginAdding(model.section) }
                .keyboardShortcut("n", modifiers: .command)
                .help("Add a \(model.section.itemName)")
        }
    }
}

extension String {
    fileprivate var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// The window colour with a trace of blue and green, or the plain colour when transparency is reduced.
struct PlannerBackdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            if !reduceTransparency {
                let strength = scheme == .dark ? 0.10 : 0.09
                RadialGradient(colors: [.blue.opacity(strength), .clear], center: .topTrailing,
                               startRadius: 0, endRadius: 520)
                RadialGradient(colors: [.mint.opacity(strength), .clear], center: .bottomLeading,
                               startRadius: 0, endRadius: 460)
            }
        }
        .ignoresSafeArea()
    }
}

struct SectionHeading: View {
    let title: String

    var body: some View {
        Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.quiet)
    }
}

extension Int {
    /// Such as "3 days".
    var days: String { self == 1 ? "1 day" : "\(self) days" }
}
