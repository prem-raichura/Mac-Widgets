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
    @State private var studio: StudioKind?
    @State private var width = WindowSize.standard.width
    @Environment(\.designTextSize) private var textSize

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

    var body: some View {
        let vibe = model.data.studio.vibe
        let rules = motion.rules.allowing(battery: vibe.movesOnBattery)
        let isThemed = model.page.showsTheme && vibe.shows(.app, on: model.today)
        HStack(spacing: 0) {
            Sidebar(page: model.page, folded: SidebarLayout.isFolded(windowWidth: width, textSize: textSize),
                    isSettled: fog.phase == .clear) { model.show($0) }
                .zIndex(1)   // The names next to the folded sidebar float over the page.
            VStack(spacing: 0) {
                PageHost(model: model, gitHub: gitHub, songs: songs, updates: updates, rules: rules)
                if updates.isBannerShown {
                    Divider()
                    UpdateBanner(updates: updates)
                }
            }
        }
        .modifier(ItemSheetHost(model: model, gitHub: gitHub))
        .modifier(NoticeHost(model: model))
        // The theme's picture is behind the page: glass gets just thick enough there to stay readable.
        .environment(\.designBackdrop, isThemed ? vibe.brightestBackdrop(on: model.today) : nil)
        .modifier(FogModifier(fog: fog))
        .background { WindowGlass() }
        .background { WindowLook(isDark: isThemed) }
        .ignoresSafeArea()
        .environment(\.designLowPower, motion.rules.lowPower)
        .environment(\.designIsSeen, fog.isSeen)
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
        .onChange(of: model.pendingStudio, initial: true) {
            guard let kind = model.pendingStudio else { return }
            model.pendingStudio = nil
            model.isStyling = true
            studio = kind
        }
        .sheet(item: $studio, onDismiss: { model.isStyling = false }) { kind in
            WidgetStudio(model: model, gitHub: gitHub, songs: songs, kind: kind)
        }
        .onAppear { model.refreshToday() }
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
