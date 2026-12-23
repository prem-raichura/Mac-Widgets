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

    /// What the section's list holds, in the words of the app.
    var itemName: String {
        switch self {
        case .today: "item"
        case .dates: "date"
        case .numbers: "number"
        case .habits: "habit"
        case .milestones: "milestone"
        }
    }
}

/// The window's content: the sidebar and a page, on glass.
struct EditorView: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let motion: MotionWatcher
    let updates: Updates
    let songs: SongWatcher
    let fog: WindowFog
    @State private var width = WindowSize.standard.width

    /// `frameName` is where macOS keeps the size and position; nil keeps none.
    static func makeWindow(for model: AppModel, gitHub: GitHubAccount, motion: MotionWatcher, updates: Updates,
                           songs: SongWatcher, wallpaper: WallpaperKeeper? = nil,
                           weather: WeatherService? = nil, focus: FocusController? = nil, reminders: MoodReminders? = nil, frameName: String? = nil) -> EditorWindow {
        let fog = WindowFog()
        let content = NSHostingController(rootView: EditorView(model: model, gitHub: gitHub, motion: motion, updates: updates, songs: songs, fog: fog)
            .environment(wallpaper).environment(weather).environment(focus).environment(reminders))
        content.sizingOptions = []   // The window has its own limits.
        return EditorWindow(content: content, fog: fog, frameName: frameName)
    }

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let vibe = model.data.studio.vibe
        let rules = motion.rules.allowing(battery: vibe.movesOnBattery)
        let isThemed = model.page.showsTheme && vibe.shows(.app, on: model.today), hasDay = vibe.theme(on: model.today).daylight != nil
        HStack(spacing: 0) {
            Sidebar(page: model.page, folded: SidebarLayout.isFolded(windowWidth: width, textSize: model.data.appearance.textSize),
                    isSettled: fog.phase == .clear) { model.show($0) }
                .zIndex(1)   // The names next to the folded sidebar float over the page.
            PageHost(model: model, gitHub: gitHub, songs: songs, updates: updates, rules: rules)
        }
        .modifier(ItemSheetHost(model: model, gitHub: gitHub))
        .modifier(NoticeHost(model: model))
        // The theme's picture is behind the page: glass gets just thick enough there to stay readable.
        .environment(\.designBackdrop, isThemed ? vibe.backdrop(on: model.today, dark: scheme == .dark) : nil)
        .modifier(FogModifier(fog: fog))
        .background { WindowGlass() }
        .background { WindowLook(isDark: isThemed && !hasDay) }
        .ignoresSafeArea()
        .environment(\.designLowPower, motion.rules.lowPower)
        .modifier(AppLook(model: model))
        .environment(\.designIsSeen, fog.isSeen)
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
        .onAppear { model.refreshToday() }
        .onChange(of: fog.isSeen, initial: true) { model.windowIsSeen = fog.isSeen }
    }
}
