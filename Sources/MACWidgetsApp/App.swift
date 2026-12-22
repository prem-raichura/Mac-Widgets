import AppKit
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI
import UserNotifications
import WidgetKit

@main
struct MACWidgetsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: delegate.model, updates: delegate.updates, songs: delegate.songs, openEditor: delegate.openEditor)
                .environment(delegate.focus)
        } label: {
            Image(nsImage: Self.menuBarIcon)
                .accessibilityLabel("MAC Widgets")
        }
        .menuBarExtraStyle(.window)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") { Task { await delegate.checkForUpdates() } }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    delegate.model.show(.settings)
                    delegate.openEditor()
                }
                .keyboardShortcut(",")
            }
            CommandGroup(before: .windowSize) {
                Button("Close") { NSApp.keyWindow?.performClose(nil) }.keyboardShortcut("w")
            }
            CommandGroup(before: .windowList) {
                Button("Open MAC Widgets") { delegate.openEditor() }.keyboardShortcut("0")
            }
            CommandGroup(replacing: .help) {
                Link("MAC Widgets on GitHub", destination: URL(string: "https://github.com/prem-raichura/Mac-Widgets#readme")!)
            }
        }
    }

    private static let menuBarIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            // The logo in one colour: a tile with a tick in front of a second tile.
            let front = NSRect(x: 1.5, y: 1.5, width: 11, height: 11)
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 7.5, y: 7.5, width: 9, height: 9), xRadius: 2.6, yRadius: 2.6).fill()
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            NSBezierPath(roundedRect: front.insetBy(dx: -1.2, dy: -1.2), xRadius: 4, yRadius: 4).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            NSBezierPath(roundedRect: front, xRadius: 3, yRadius: 3).fill()
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            let tick = NSBezierPath()
            tick.move(to: NSPoint(x: 4.4, y: 7))
            tick.line(to: NSPoint(x: 6.2, y: 5.1))
            tick.line(to: NSPoint(x: 9.8, y: 9.2))
            tick.lineWidth = 1.6
            tick.lineCapStyle = .round
            tick.lineJoinStyle = .round
            tick.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }()
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    let model = AppModel()
    private(set) lazy var updates = Updates(model: model)
    private(set) lazy var songs = SongWatcher(model: model)
    let gitHub = GitHubAccount()
    private let motion = MotionWatcher()
    private let desktop = DesktopScene()
    private lazy var lockScreen = LockScreen(model: model, gitHub: gitHub, songs: songs)
    private lazy var wallpaper = WallpaperKeeper(model: model)
    private(set) lazy var weather = WeatherService(model: model)
    private(set) lazy var focus = FocusController(model: model)
    private lazy var reminders = MoodReminders(model: model)
    /// The one permission Nimbus may ask for, only once the owner switches it on.
    private(set) lazy var accessibility = AccessibilitySwitch(reader: SystemAXReader(), isOn: model.data.pet.seesSystem)
    private(set) lazy var pet = PetController(model: model, senses: PetSenses(dockIcons: { [unowned self] in accessibility.dockIcons() },
        secondsSinceKey: { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) },
        keyCount: { CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown) },
        requestCaret: { [accessibility] receive in
            Task { receive(await accessibility.caret()) }
        }, uptime: { ProcessInfo.processInfo.systemUptime }),
                                              read: { [unowned self] date, away, level, charging in
        model.data.petSignals(at: date, github: gitHub.activity, songPlaying: songs.song?.isPlaying ?? false, weather: weather.weather,
                              awaySeconds: away, battery: level, charging: charging)
    })
    private lazy var petScreen = PetScreen(model: model, controller: pet) { [unowned self] in
        model.show(.nimbus)
        openEditor()
    }
    private lazy var floatingTimer = FloatingTimer(model: model, focus: focus) { [unowned self] in
        model.show(.focus)
        openEditor()
    }
    private var editor: EditorWindow?

    private var receivedLink = false

    /// Before any link arrives: widget buttons that change something carry this Mac's key. Made once, after which
    /// the widgets draw again to get it.
    func applicationWillFinishLaunching(_ notification: Notification) {
        if LinkKey.current() == nil, (try? LinkKey.prepare()) ?? nil != nil { WidgetCenter.shared.reloadAllTimelines() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.showStartupProblem()
        gitHub.start()
        motion.start()
        followDesktop()
        followLock()
        followAccessibility()
        wallpaper.start()
        weather.start()
        focus.start()
        floatingTimer.start()
        petScreen.start()
        followDock()
        UNUserNotificationCenter.current().delegate = self
        updates.start()
        reminders.start()
        songs.start()
        model.fillGreetingName(from: NSFullUserName())
        // After an update of the app, the saver in the person's folder is the old one.
        try? SaverInstaller().update()
        // Started by the Mac at login, the app stays quietly in the menu bar.
        let atLogin = NSAppleEventManager.shared().currentAppleEvent?.isLoginLaunch ?? false
        if !receivedLink && !atLogin { openEditor() }
        // Only when started with `--args -designGallery YES`, for checking the redesign's tokens.
        if DesignGallery.isRequested() { DesignGallery.openWindow() }
    }

    /// Runs again after each change of the theme, the power source or the lock.
    private func followDesktop() {
        withObservationTracking {
            let vibe = model.data.studio.vibe
            desktop.update(vibe, rules: motion.rules.allowing(battery: vibe.movesOnBattery), today: model.today)
        } onChange: { [weak self] in
            Task { @MainActor in self?.followDesktop() }
        }
    }

    private func followAccessibility() {
        withObservationTracking {
            accessibility.isOn = model.data.pet.seesSystem
        } onChange: { [weak self] in
            Task { @MainActor in self?.followAccessibility() }
        }
    }

    private func followLock() {
        withObservationTracking {
            lockScreen.update(LockScreen.plan(model.data.lockScreen, model.data.studio.vibe, motion.rules, sleepingPet: model.data.pet.sleepsOnSaver))
        } onChange: { [weak self] in
            Task { @MainActor in self?.followLock() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) { songs.quit() }

    // MARK: Updates

    /// Asked for in the menu, so there is an answer in every case.
    func checkForUpdates() async {
        let alert = NSAlert()
        switch await updates.check() {
        case .available:
            updates.showBanner()
            return openEditor()
        case .current:
            alert.messageText = "You have the newest version"
            alert.informativeText = "MAC Widgets \(updates.current) is up to date."
        case .failed:
            alert.messageText = "The check did not work"
            alert.informativeText = "GitHub could not be reached. Try again later."
        }
        NSApp.activate()
        alert.runModal()
    }

    /// A click opens what the notification is about: a page, or the line with the update command. The button of an
    /// update only ends these notifications.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let turnsOff = response.actionIdentifier == UpdateNotice.turnOff, target = NoticeTarget(response.notification.request.identifier)
        await MainActor.run {
            if turnsOff { return updates.turnOffNotifications() }
            switch target {
            case .page(.moods): model.askAboutToday()
            case .page(let page): model.show(page)
            case .update: updates.showBanner()
            }
            openEditor()
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    // MARK: The Dock

    static func dockPolicy(runsInBackground: Bool, windowIsOpen: Bool) -> NSApplication.ActivationPolicy {
        runsInBackground && !windowIsOpen ? .accessory : .regular
    }

    private func followDock() {
        withObservationTracking {
            let open = editor.map { $0.isVisible || $0.isMiniaturized } ?? false
            updateDock(windowIsOpen: open, runsInBackground: model.data.runsInBackground)
        } onChange: { [weak self] in
            Task { @MainActor in self?.followDock() }
        }
    }

    private func updateDock(windowIsOpen: Bool, runsInBackground: Bool) {
        let policy = Self.dockPolicy(runsInBackground: runsInBackground, windowIsOpen: windowIsOpen)
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
    }

    /// Shown with a right-click on the Dock icon.
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        menu.addItem(withTitle: "Run in Background", action: #selector(runInBackground), keyEquivalent: "").target = self
        return menu
    }

    @objc func runInBackground() {
        guard model.update({ $0.runsInBackground = true }) else { return }
        // Closing the window would throw away what was typed into an open form.
        if model.isEditing { openEditor() } else { editor?.close() }
    }

    @objc private func editorWillClose() {
        updateDock(windowIsOpen: false, runsInBackground: model.data.runsInBackground)
        if model.data.runsInBackground { NSApp.hide(nil) }   // The next app gets the focus.
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        receivedLink = true
        for url in urls {
            // Any app or web page can open these links. Without this Mac's key, a link can only open a page.
            guard let link = DeepLink(url: url, trusting: LinkKey.current()) else { continue }
            if model.follow(link) {
                openEditor()
                continue
            }
            switch link {
            case .focus(let action):
                focus.perform(action)
                giveFocusBack()
            case .song(let action):
                songs.perform(action)
                giveFocusBack()
            case .mood(let level):
                model.setMood(level)
                giveFocusBack()
            case .markHabitDone(let id):
                model.markHabitDone(id)
                giveFocusBack()
            case .petFocus(let on):
                pet.setMacFocus(on)
                giveFocusBack()
            case .open, .show, .vibe, .studio: break   // Followed above.
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openEditor()
        return false
    }

    /// A click on a widget brings the app to the front. Without an open window there is nothing to show, so
    /// the person goes on in the app they were using.
    private func giveFocusBack() {
        if editor?.isVisible != true { NSApp.hide(nil) }
    }

    // An AppKit window rather than a SwiftUI scene: SwiftUI would also open the scene
    // for habit links, which must work without showing a window.
    func openEditor() {
        model.refreshToday()
        if editor == nil {
            editor = EditorView.makeWindow(for: model, gitHub: gitHub, motion: motion, updates: updates, songs: songs, wallpaper: wallpaper,
                                           weather: weather, focus: focus, reminders: reminders, frameName: "MainWindow")
            NotificationCenter.default.addObserver(self, selector: #selector(editorWillClose),
                                                   name: NSWindow.willCloseNotification, object: editor)
        }
        guard let editor else { return }
        if editor.isMiniaturized { editor.deminiaturize(nil) }
        if !editor.frame.isReachable(on: NSScreen.screens.map(\.visibleFrame)) { editor.center() }
        updateDock(windowIsOpen: true, runsInBackground: model.data.runsInBackground)
        NSApp.unhide(nil)
        NSApp.activate()
        editor.open()
    }
}

extension NSRect {
    /// True while enough of a window's title bar is on a screen to move it.
    func isReachable(on screens: [NSRect]) -> Bool {
        let bar = NSRect(x: minX, y: maxY - 40, width: width, height: 40)
        return screens.contains { screen in
            let part = screen.intersection(bar)
            return part.width >= 120 && part.height >= 20
        }
    }
}

extension NSAppleEventDescriptor {
    /// True for the event with which macOS opens a login item.
    var isLoginLaunch: Bool {
        eventID == AEEventID(kAEOpenApplication)
            && paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }
}
