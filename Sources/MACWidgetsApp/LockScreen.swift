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

/// The layer in which macOS shows its own notifications while the Mac is locked. Apple has no documented way for
/// other apps, so the functions are looked up, and without them there is simply nothing on the lock screen.
@MainActor
struct LockScreenLayer {
    private typealias Connection = @convention(c) () -> Int32
    private typealias Create = @convention(c) (Int32, Int32, Int32) -> Int32
    private typealias SetLevel = @convention(c) (Int32, Int32, Int32) -> Int32
    private typealias Show = @convention(c) (Int32, CFArray) -> Void
    private typealias Add = @convention(c) (Int32, Int32, CFArray, Int32) -> Void

    private static let aboveTheLockScreen: Int32 = 400
    private let connection: Int32
    private let space: Int32
    private let add: Add

    init?() {
        let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
        func find<Function>(_ name: String, _: Function.Type) -> Function? {
            dlsym(library, name).map { unsafeBitCast($0, to: Function.self) }
        }
        guard library != nil, let connect = find("SLSMainConnectionID", Connection.self), let create = find("SLSSpaceCreate", Create.self),
              let setLevel = find("SLSSpaceSetAbsoluteLevel", SetLevel.self), let show = find("SLSShowSpaces", Show.self),
              let add = find("SLSSpaceAddWindowsAndRemoveFromSpaces", Add.self) else { return nil }
        connection = connect()
        space = create(connection, 1, 0)
        guard space != 0, setLevel(connection, space, Self.aboveTheLockScreen) == 0 else { return nil }
        show(connection, [space] as CFArray)
        self.add = add
    }

    func take(_ window: NSWindow) { add(connection, space, [window.windowNumber] as CFArray, 7) }

}

/// Shows the chosen widgets while the Mac is locked. Each has a window of its own, so that nothing else is covered.
@MainActor
final class LockScreen {
    struct Plan: Equatable {
        var items: [LockScreenSettings.Item]
        var hasMusicButtons: Bool
        /// How much falls, or nil.
        var snow: Double?
        /// Part of the plan, so that everything is built again when the display wakes up.
        var isAsleep = false

        /// Anybody can stand in front of a locked Mac, so nothing else reacts.
        func takesClicks(_ kind: StudioKind) -> Bool { kind == .song && hasMusicButtons }
    }

    /// Nil when there is nothing to show.
    static func plan(_ settings: LockScreenSettings, _ vibe: VibeSettings, _ rules: MotionRules) -> Plan? {
        guard rules.isLocked, settings.isOn,
              !settings.items.isEmpty || settings.hasSnow else { return nil }
        let rests = rules.forLockScreen.allowing(battery: vibe.movesOnBattery).isPaused
        return Plan(items: settings.items, hasMusicButtons: settings.hasMusicButtons,
                    snow: settings.hasSnow && !rests ? vibe.intensity : nil, isAsleep: rules.isAsleep)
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
    private lazy var layer = LockScreenLayer()
    private var plan: Plan?
    private var windows: [NSWindow] = []
    private var wandering: Task<Void, Never>?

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
        windows.forEach { $0.close() }
        windows = []
        guard let plan, let layer else { return }
        for screen in NSScreen.screens {
            // In front of the clock. macOS draws the wallpaper and the clock in one window, so there is no place between them.
            if let snow = plan.snow { windows.append(makeSnow(snow, on: screen.frame)) }
            windows += plan.items.map { makeCard($0, plan, on: screen.frame) }
        }
        for window in windows {
            window.orderFrontRegardless()
            layer.take(window)
        }
        wandering = Task { await wander() }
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

    private func makeSnow(_ intensity: Double, on screen: CGRect) -> NSWindow {
        let window = prepare(NSWindow(contentRect: screen, styleMask: .borderless, backing: .buffered, defer: false))
        window.ignoresMouseEvents = true
        let snow = SceneLayerView(frame: CGRect(origin: .zero, size: screen.size))
        snow.show(.snow, intensity: intensity, isPaused: false)
        window.contentView = snow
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
