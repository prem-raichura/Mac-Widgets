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

/// Something on the lock screen and in its preview that tells the time of day or how many days are left, so it is made again
/// every minute.
private struct EveryMinute<Content: View>: View {
    let kinds: [StudioKind]
    let model: AppModel
    @ViewBuilder let content: (Date, Weather?) -> Content
    @State private var kept: Weather?
    @Environment(WeatherService.self) private var service: WeatherService?

    var body: some View {
        TimelineView(.everyMinute) { content($0.date, service?.weather ?? kept) }
            // Until the weather service has something, or without one.
            .task(id: kinds) { if kinds.contains(where: \.usesWeather) { kept = Store().loadWeather() } }
            .environment(\.designBackdrop, model.data.lockScreen.backdrop(model.data.studio.vibe, on: model.today, inSaver: false))
            .environment(\.highContrastGlass, model.data.appearance.highContrastGlass)
            .environment(\.colorScheme, .dark)
    }
}

struct LiveSentence: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let scale: Double

    var body: some View {
        let kinds = model.data.lockScreen.said
        EveryMinute(kinds: kinds, model: model) { date, weather in
            LockSentenceView(LockSentence.make(kinds, name: model.data.lockScreen.saysName ? model.data.studio.greetingName : nil, data: model.data, at: date, today: Day(date), github: gitHub.activity, weather: weather),
                             scale: scale, textSize: model.data.appearance.textSize)
        }
    }
}

struct LiveTiles<Tile: View>: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let scale: Double
    @ViewBuilder let tile: (LockTile, Double, Double?) -> Tile

    var body: some View {
        let settings = model.data.lockScreen
        EveryMinute(kinds: settings.tiles, model: model) { date, weather in
            LockTiles(LockTile.all(settings.tiles, data: model.data, at: date, today: Day(date), github: gitHub.activity, weather: weather),
                      isColumn: settings.layout == .corner, scale: scale, tile: tile)
        }
    }
}

/// The music pill. Without music there is nothing, except in the preview.
struct LivePill: View {
    let model: AppModel
    let songs: SongWatcher
    let scale: Double
    /// Puts something around the pill in the preview, where its buttons are only a picture.
    var wrap: ((LockPill, Double) -> AnyView)?
    @State private var cover: CGImage?

    /// Says in the preview where the music will be.
    private static let example = Song(title: "Music shows here while it plays", artist: nil, album: nil, player: nil, isPlaying: true, duration: nil, position: 0, measured: .distantPast, tint: nil)

    var body: some View {
        let settings = model.data.lockScreen, isInCorner = settings.layout == .corner
        EveryMinute(kinds: [], model: model) { date, _ in
            if let song = songs.song ?? (wrap == nil ? nil : Self.example) {
                let pill = LockPill(song, cover: cover, isRecord: SongCover.Style(model.data.studio.vibe, in: .widgets, on: Day(date)) == .vinyl, isPlaying: song.isPlaying(at: date),
                         isShort: isInCorner, buttons: settings.musicButtons.actions, scale: scale, textSize: model.data.appearance.textSize, perform: wrap == nil ? { songs.perform($0) } : nil)
                if let wrap { wrap(pill, scale) } else { pill }
            }
        }
        .padding(isInCorner ? .leading : .horizontal, 20 * scale).padding(.bottom, 12 * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isInCorner ? .bottomLeading : .bottom)
        .task(id: songs.song?.cover) { cover = model.cover(songs.song) }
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
        /// Where the tiles, the sentence and the music pill are, or nil without them.
        var tiles: LockScreenSettings.Area?
        var sentence: LockScreenSettings.Area?
        var pill: LockScreenSettings.Area?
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
                    tiles: settings.isOn && !settings.tiles.isEmpty ? settings.tilesArea : nil,
                    // The greeting alone is already a sentence.
                    sentence: settings.isOn && settings.layout == .sentence && !settings.items.isEmpty ? LockScreenSettings.sentenceArea : nil,
                    pill: settings.isOn && settings.hasPill ? settings.pillArea : nil,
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
    private let weather: WeatherService?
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

    init(model: AppModel, gitHub: GitHubAccount, songs: SongWatcher, weather: WeatherService? = nil, center: NotificationCenter = DistributedNotificationCenter.default(),
         patience: Duration = .milliseconds(500),
         saverIsRunning: @escaping @MainActor () -> Bool = LockScreen.saverIsRunning) {
        self.model = model
        self.gitHub = gitHub
        self.songs = songs
        self.weather = weather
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
            let scale = LockScreenGrid(size: screen.frame.size).scale
            if let area = plan.tiles { windows.append(makePart(area, on: screen.frame) { LiveTiles(model: model, gitHub: gitHub, scale: scale) { [model] in LockTileView($0, scale: $1, width: $2, textSize: model.data.appearance.textSize) } }) }
            if let area = plan.sentence { windows.append(makePart(area, on: screen.frame) { LiveSentence(model: model, gitHub: gitHub, scale: scale) }) }
            if let area = plan.pill { windows.append(makePart(area, on: screen.frame, takesClicks: plan.takesClicks(.song)) { LivePill(model: model, songs: songs, scale: scale) }) }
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
            let by = LockScreenGrid.wander(minute: minute)
            for card in cards { card.window.setFrameOrigin(NSPoint(x: card.home.x + by.width, y: card.home.y + by.height)) }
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
        }.environment(weather)))
        return panel
    }

    /// The tiles, the sentence or the music pill, in a window of its own.
    private func makePart(_ area: LockScreenSettings.Area, on screen: CGRect, takesClicks: Bool = false, @ViewBuilder _ content: () -> some View) -> NSWindow {
        let panel = prepare(Panel(contentRect: Self.flip(LockScreenGrid(size: screen.size).frame(of: area), on: screen), styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false))
        panel.ignoresMouseEvents = !takesClicks
        let view = CardView(rootView: AnyView(content().environment(weather)))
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
