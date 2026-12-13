import AppKit
import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI

extension MotionRules {
    /// What happens on the lock screen is there because the Mac is locked.
    var forLockScreen: MotionRules {
        var rules = self
        rules.isLocked = false
        return rules
    }
}

extension CardSize {
    var name: String {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        }
    }
}

/// The cells of the lock screen on one display. They fill it, whatever its shape, and the cards stay in proportion.
struct LockScreenGrid {
    let size: CGSize

    /// macOS shows the battery and Wi-Fi here.
    private var top: Double { size.height * 0.032 }

    var cell: CGSize {
        CGSize(width: size.width / Double(LockScreenSettings.columns), height: (size.height - top) / Double(LockScreenSettings.rows))
    }

    /// Two cells hold a small card of 164 points and the gap around it.
    var scale: Double { min(cell.width, cell.height) * 2 / 182 }

    /// How far the cards wander at most, so that nothing stays in one spot for hours.
    var drift: Double { min(size.width, size.height) / 956 * 4 }

    func frame(of item: LockScreenSettings.Item) -> CGRect { frame(item.size, column: item.column, row: item.row) }

    func frame(_ card: CardSize, column: Int, row: Int) -> CGRect {
        let area = frame(of: LockScreenSettings.Area(card, column: column, row: row)), own = card.points
        return CGRect(x: area.midX - own.width * scale / 2, y: area.midY - own.height * scale / 2,
                      width: own.width * scale, height: own.height * scale)
    }

    func frame(of area: LockScreenSettings.Area) -> CGRect {
        CGRect(x: Double(area.columns.lowerBound) * cell.width, y: top + Double(area.rows.lowerBound) * cell.height,
               width: Double(area.columns.count) * cell.width, height: Double(area.rows.count) * cell.height)
    }
}

/// A layer of the lock screen. Apple has no documented way for other apps, so the functions are looked up, and
/// without them there is simply nothing.
@MainActor
struct LockScreenLayer {
    enum Place: Int32 {
        /// The lock screen itself. The level of a window decides whether it is behind the clock.
        case behindTheClock = 300
        /// Where macOS shows its notifications while the Mac is locked.
        case aboveTheClock = 400
    }

    private typealias Connection = @convention(c) () -> Int32
    private typealias Create = @convention(c) (Int32, Int32, Int32) -> Int32
    private typealias SetLevel = @convention(c) (Int32, Int32, Int32) -> Int32
    private typealias Show = @convention(c) (Int32, CFArray) -> Void
    private typealias Add = @convention(c) (Int32, Int32, CFArray, Int32) -> Void

    private let connection: Int32
    private let space: Int32
    private let add: Add

    init?(_ place: Place) {
        let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
        func find<Function>(_ name: String, _: Function.Type) -> Function? {
            dlsym(library, name).map { unsafeBitCast($0, to: Function.self) }
        }
        guard library != nil, let connect = find("SLSMainConnectionID", Connection.self), let create = find("SLSSpaceCreate", Create.self),
              let setLevel = find("SLSSpaceSetAbsoluteLevel", SetLevel.self), let show = find("SLSShowSpaces", Show.self),
              let add = find("SLSSpaceAddWindowsAndRemoveFromSpaces", Add.self) else { return nil }
        connection = connect()
        space = create(connection, 1, 0)
        guard space != 0, setLevel(connection, space, place.rawValue) == 0 else { return nil }
        show(connection, [space] as CFArray)
        self.add = add
    }

    func take(_ window: NSWindow) { add(connection, space, [window.windowNumber] as CFArray, 7) }

    /// macOS draws the background in one window, and the clock and the password field in others above it. Nil without
    /// a gap between them, because nothing may ever cover the password field.
    nonisolated static func levelBehindTheClock(among levels: [Int]) -> Int? {
        let levels = Set(levels.filter { $0 > 1000 }).sorted()
        guard levels.count > 1, levels[1] > levels[0] + 1 else { return nil }
        return levels[0] + 1
    }

    static func levelBehindTheClock() -> Int? {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return levelBehindTheClock(among: windows.filter { $0[kCGWindowOwnerName as String] as? String == "loginwindow" }
            .compactMap { $0[kCGWindowLayer as String] as? Int })
    }
}

struct LockScreenPicture: View {
    private let picture: LockScreenSettings.Picture
    private let day: Day
    private let hasFlakes: Bool

    init(_ picture: LockScreenSettings.Picture, day: Day, hasFlakes: Bool) {
        self.picture = picture
        self.day = day
        self.hasFlakes = hasFlakes
    }

    var body: some View {
        if let scene = picture.scene {
            ThemeArt(.snow, scene: scene, day: day, showsFlakes: hasFlakes)
        } else if picture == .black {
            Color.black
        }
    }
}

extension LockScreenSettings.Picture {
    var name: String {
        switch self {
        case .own: "Your wallpaper"
        case .black: "Black"
        default: scene?.name ?? ""
        }
    }
}

/// Shows the chosen widgets while the Mac is locked. Each has a window of its own, so that nothing else is covered.
@MainActor
final class LockScreen {
    struct Plan: Equatable {
        var items: [LockScreenSettings.Item]
        var hasMusicButtons: Bool
        var picture = LockScreenSettings.Picture.own
        /// How much falls, or nil.
        var snow: Double?
        /// Instead of falling snow while that has to rest.
        var hasStillFlakes = false
        /// Part of the plan, so that everything is built again when the display wakes up.
        var isAsleep = false

        /// Anybody can stand in front of a locked Mac, so nothing else reacts.
        func takesClicks(_ kind: StudioKind) -> Bool { kind == .song && hasMusicButtons }
    }

    /// Nil when there is nothing to show.
    static func plan(_ settings: LockScreenSettings, _ vibe: VibeSettings, _ rules: MotionRules) -> Plan? {
        guard rules.isLocked, settings.isOn,
              !settings.items.isEmpty || settings.hasSnow || settings.picture != .own else { return nil }
        let rests = rules.forLockScreen.allowing(battery: vibe.movesOnBattery).isPaused
        return Plan(items: settings.items, hasMusicButtons: settings.hasMusicButtons, picture: settings.picture,
                    snow: settings.hasSnow && !rests ? vibe.intensity : nil, hasStillFlakes: settings.hasSnow && rests,
                    isAsleep: rules.isAsleep)
    }

    /// AppKit counts from the bottom of the main display.
    static func frame(of item: LockScreenSettings.Item, on screen: CGRect) -> CGRect {
        let frame = LockScreenGrid(size: screen.size).frame(of: item)
        return CGRect(x: screen.minX + frame.minX, y: screen.maxY - frame.maxY, width: frame.width, height: frame.height)
    }

    private final class Panel: NSPanel {
        // The password field keeps the keyboard.
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    private final class CardView: NSHostingView<AnyView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private let model: AppModel
    private let gitHub: GitHubAccount
    private let songs: SongWatcher
    private lazy var front = LockScreenLayer(.aboveTheClock)
    private lazy var back = LockScreenLayer(.behindTheClock)
    private var plan: Plan?
    private var windows: [NSWindow] = []
    private var wandering: Task<Void, Never>?
    private var waiting: Task<Void, Never>?

    init(model: AppModel, gitHub: GitHubAccount, songs: SongWatcher) {
        self.model = model
        self.gitHub = gitHub
        self.songs = songs
        Task { [weak self] in
            let changes = NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification)
            for await _ in changes.map({ _ in }) { self?.rebuild() }
        }
    }

    func update(_ plan: Plan?) {
        guard plan != self.plan else { return }
        self.plan = plan
        rebuild()
    }

    private func rebuild() {
        wandering?.cancel()
        waiting?.cancel()
        windows.forEach { $0.close() }
        windows = []
        guard let plan else { return }
        if let front {
            for screen in NSScreen.screens { for item in plan.items { show(makeCard(item, plan, on: screen.frame), in: front) } }
            wandering = Task { await wander() }
        }
        if plan.picture != .own || plan.snow != nil { waiting = Task { await showBackground(plan) } }
    }

    private func show(_ window: NSWindow, in layer: LockScreenLayer) {
        windows.append(window)
        window.orderFrontRegardless()
        layer.take(window)
    }

    /// macOS needs a moment to build its lock screen, and only then it is clear where the clock is.
    private func showBackground(_ plan: Plan) async {
        guard let back else { return }
        for _ in 0..<50 where !Task.isCancelled {
            if let level = LockScreenLayer.levelBehindTheClock() {
                for screen in NSScreen.screens {
                    let window = makeBackground(plan, on: screen.frame)
                    window.level = NSWindow.Level(level)
                    show(window, in: back)
                }
                return
            }
            try? await Task.sleep(for: .milliseconds(60))
        }
    }

    /// A few points every minute, for displays that remember a picture which never moves.
    private func wander() async {
        let cards = windows.filter { $0 is Panel }.map { (window: $0, home: $0.frame.origin) }
        var minute = 0.0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(60))
            guard !Task.isCancelled else { return }
            minute += 1
            let x = (sin(minute * 0.7) * 4).rounded(), y = (cos(minute * 0.9) * 4).rounded()
            for card in cards { card.window.setFrameOrigin(NSPoint(x: card.home.x + x, y: card.home.y + y)) }
        }
    }

    private func makeCard(_ item: LockScreenSettings.Item, _ plan: Plan, on screen: CGRect) -> NSWindow {
        let panel = prepare(Panel(contentRect: Self.frame(of: item, on: screen), styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false))
        panel.ignoresMouseEvents = !plan.takesClicks(item.kind)
        let card = LiveCard(kind: item.kind, family: item.size.family, model: model, gitHub: gitHub, songs: songs,
                            scale: LockScreenGrid(size: screen.size).scale, isOnPicture: true, hasMusicButtons: plan.hasMusicButtons)
        // A small card has no room for three buttons, so all of it is one.
        let isOneButton = item.size == .small && plan.takesClicks(item.kind)
        panel.contentView = CardView(rootView: AnyView(card.contentShape(Rectangle()).onTapGesture { [songs] in
            if isOneButton { songs.perform(.playPause) }
        }))
        return panel
    }

    private func makeBackground(_ plan: Plan, on screen: CGRect) -> NSWindow {
        let window = prepare(NSWindow(contentRect: screen, styleMask: .borderless, backing: .buffered, defer: false))
        window.ignoresMouseEvents = true
        let frame = CGRect(origin: .zero, size: screen.size), content = NSView(frame: frame)
        if plan.picture != .own {
            let picture = NSHostingView(rootView: LockScreenPicture(plan.picture, day: model.today, hasFlakes: plan.hasStillFlakes))
            picture.safeAreaRegions = []
            picture.frame = frame
            content.addSubview(picture)
        }
        if let intensity = plan.snow {
            let snow = SceneLayerView(frame: frame)
            snow.show(.snow, intensity: intensity, isPaused: false)
            content.addSubview(snow)
        }
        window.contentView = content
        return window
    }

    private func prepare(_ window: NSWindow) -> NSWindow {
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.canHide = false
        window.hidesOnDeactivate = false
        window.isExcludedFromWindowsMenu = true
        window.animationBehavior = .none
        window.appearance = NSAppearance(named: .darkAqua)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        return window
    }
}
