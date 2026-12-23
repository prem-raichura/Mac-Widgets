import AppKit
import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI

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

/// The sentence on the lock screen and in its preview. It says the time of day and how many days are left, so it is made
/// again every minute.
struct LiveSentence: View {
    let kinds: [StudioKind]
    let model: AppModel
    let gitHub: GitHubAccount
    let scale: Double
    @State private var kept: Weather?
    @Environment(WeatherService.self) private var service: WeatherService?

    var body: some View {
        TimelineView(.everyMinute) { time in
            LockSentenceView(LockSentence.make(kinds, data: model.data, at: time.date, today: Day(time.date), github: gitHub.activity, weather: service?.weather ?? kept).sentence,
                             scale: scale, textSize: model.data.appearance.textSize)
        }
        // The lock screen has no weather service. The kept weather is as new.
        .task(id: kinds) { if kinds.contains(where: \.usesWeather) { kept = Store().loadWeather() } }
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
final class LockScreen: NSObject {
    struct Plan: Equatable {
        var items: [LockScreenSettings.Item]
        var hasMusicButtons: Bool
        /// What the sentence speaks about, if the layout has one.
        var said: [StudioKind] = []
        /// How much falls, or nil.
        var snow: Double?
        /// Part of the plan, so that everything is built again when the display wakes up.
        var isAsleep = false
        /// Nimbus sleeps and drifts across the main display. It shows nothing about the person.
        var hasSleepingPet = false

        /// Anybody can stand in front of a locked Mac, so nothing else reacts.
        func takesClicks(_ kind: StudioKind) -> Bool { kind == .song && hasMusicButtons }
    }

    /// Nil when there is nothing to show.
    static func plan(_ settings: LockScreenSettings, _ vibe: VibeSettings, _ rules: MotionRules, sleepingPet: Bool = false) -> Plan? {
        guard rules.isLocked, settings.isOn || sleepingPet,
              !settings.items.isEmpty || settings.hasSnow || sleepingPet else { return nil }
        let rests = rules.forLockScreen.allowing(battery: vibe.movesOnBattery).isPaused
        // Widgets only with their own switch on: Nimbus alone shows nothing about the person.
        return Plan(items: settings.isOn ? settings.shown : [], hasMusicButtons: settings.isOn && settings.hasMusicButtons,
                    said: settings.isOn ? settings.said : [],
                    snow: settings.isOn && settings.hasSnow && !rests ? vibe.intensity : nil, isAsleep: rules.isAsleep, hasSleepingPet: sleepingPet)
    }

    /// AppKit counts from the bottom of the main display.
    static func frame(of item: LockScreenSettings.Item, on screen: CGRect) -> CGRect {
        flip(LockScreenGrid(size: screen.size).frame(of: item), on: screen)
    }

    private static func flip(_ frame: CGRect, on screen: CGRect) -> CGRect {
        CGRect(x: screen.minX + frame.minX, y: screen.maxY - frame.maxY, width: frame.width, height: frame.height)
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
    private(set) var windows: [NSWindow] = []
    /// The lock screen is disappearing, and the widgets with it.
    private(set) var isFadedOut = false
    private var hasLeft = false
    private var wandering: Task<Void, Never>?
    private var waiting: Task<Void, Never>?
    private let patience: Duration
    /// It brings its own snow.
    private(set) var saverRuns = false
    private var isLocked = false
    private let saverIsRunning: @MainActor () -> Bool

    init(model: AppModel, gitHub: GitHubAccount, songs: SongWatcher, center: NotificationCenter = DistributedNotificationCenter.default(),
         patience: Duration = .milliseconds(500),
         saverIsRunning: @escaping @MainActor () -> Bool = LockScreen.saverIsRunning) {
        self.model = model
        self.gitHub = gitHub
        self.songs = songs
        self.patience = patience
        self.saverIsRunning = saverIsRunning
        super.init()
        // Its message may have come before the app started.
        saverRuns = saverIsRunning()
        // In this order within 35 thousandths of a second.
        listen(to: "com.apple.screenLockUIIsHidden", in: center, #selector(fadeOut))
        listen(to: "com.apple.shieldWindowLowered", in: center, #selector(leave))
        listen(to: "com.apple.screenIsUnlocked", in: center, #selector(leave))
        listen(to: "com.apple.screenIsLocked", in: center, #selector(locked))
        listen(to: "com.apple.screensaver.didstart", in: center, #selector(saverStarted))
        listen(to: "com.apple.screensaver.didstop", in: center, #selector(saverStopped))
        Task { [weak self] in
            let changes = NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification)
            for await _ in changes.map({ _ in }) { self?.rebuild() }
        }
    }

    /// Called directly, because the desktop is drawn again after an unlock. Waiting for that would keep the widgets there.
    private func listen(to name: String, in center: NotificationCenter, _ action: Selector) {
        let name = Notification.Name(name)
        if let system = center as? DistributedNotificationCenter {
            system.addObserver(self, selector: action, name: name, object: nil, suspensionBehavior: .deliverImmediately)
        } else {
            center.addObserver(self, selector: action, name: name, object: nil)
        }
    }

    func update(_ plan: Plan?) {
        if plan == nil { hasLeft = false }
        guard plan != self.plan else { return }
        self.plan = plan
        rebuild()
    }

    // MARK: Unlock

    /// Together with the lock screen. It also hides when nobody types a password, and then the widgets come back.
    @objc private func fadeOut() {
        guard !windows.isEmpty else { return }
        isFadedOut = true
        fade(to: 0, in: 0.15)
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: patience)
            guard !Task.isCancelled else { return }
            isFadedOut = false
            fade(to: 1, in: 0.25)
        }
    }

    @objc private func leave() {
        hasLeft = true
        isLocked = false
        // It stops with every unlock.
        saverRuns = false
        closeAll()
        CATransaction.flush()
    }

    @objc private func locked() {
        isLocked = true
        // Locked again before anybody noticed the unlock.
        if hasLeft {
            hasLeft = false
            rebuild()
        }
    }

    /// It brings its own snow and its own sleeping Nimbus.
    @objc private func saverStarted() {
        saverRuns = true
        let snow = windows.filter { $0.contentView is SceneLayerView || $0.contentView is NSHostingView<SleepingNimbus> }
        snow.forEach { $0.close() }
        windows.removeAll { snow.contains($0) }
    }

    /// While the Mac stays locked, its snow comes back. During an unlock, nothing may appear.
    @objc private func saverStopped() {
        saverRuns = false
        if isLocked, !hasLeft, !isFadedOut, plan?.snow != nil || plan?.hasSleepingPet == true { rebuild() }
    }

    static func saverIsRunning() -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.ScreenSaver.Engine").isEmpty
    }

    private func fade(to opacity: Double, in seconds: Double) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = seconds
            windows.forEach { $0.contentView?.animator().alphaValue = opacity }
        }
        CATransaction.flush()
    }

    private func closeAll() {
        wandering?.cancel()
        waiting?.cancel()
        windows.forEach { $0.close() }
        windows = []
        isFadedOut = false
    }

    private func rebuild() {
        closeAll()
        guard let plan, !hasLeft, let layer else { return }
        for screen in NSScreen.screens {
            // In front of the clock. macOS draws the wallpaper and the clock in one window, so there is no place between them.
            if let snow = plan.snow, !saverRuns { windows.append(makeSnow(snow, on: screen.frame)) }
            windows += plan.items.map { makeCard($0, plan, on: screen.frame) }
            if !plan.said.isEmpty { windows.append(makeSentence(plan.said, on: screen.frame)) }
            if plan.hasSleepingPet && !saverRuns && screen == NSScreen.screens.first { windows.append(makeSleepingPet(on: screen.frame)) }
        }
        for window in windows {
            window.contentView?.wantsLayer = true
            window.contentView?.alphaValue = 0
            window.orderFrontRegardless()
            layer.take(window)
        }
        fade(to: 1, in: 0.25)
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

    private func makeSentence(_ kinds: [StudioKind], on screen: CGRect) -> NSWindow {
        let grid = LockScreenGrid(size: screen.size)
        let panel = prepare(Panel(contentRect: Self.flip(grid.frame(of: LockScreenSettings.sentenceArea), on: screen), styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false))
        panel.ignoresMouseEvents = true
        let view = NSHostingView(rootView: LiveSentence(kinds: kinds, model: model, gitHub: gitHub, scale: grid.scale))
        view.sizingOptions = []   // The area is fixed. Asked for its smallest size, a sentence would want one word a line.
        panel.contentView = view
        return panel
    }

    private func makeSleepingPet(on screen: CGRect) -> NSWindow {
        let window = prepare(NSWindow(contentRect: screen, styleMask: .borderless, backing: .buffered, defer: false))
        window.ignoresMouseEvents = true
        window.contentView = NSHostingView(rootView: SleepingNimbus())
        return window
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
