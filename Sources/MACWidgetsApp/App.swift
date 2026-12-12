import AppKit
import MACWidgetsCore
import SwiftUI

@main
struct MACWidgetsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: delegate.model, openEditor: delegate.openEditor)
        } label: {
            Image(nsImage: Self.menuBarIcon)
                .accessibilityLabel("MAC Widgets")
        }
        .menuBarExtraStyle(.window)
        .commands {
            CommandGroup(before: .windowSize) {
                Button("Close") { NSApp.keyWindow?.performClose(nil) }.keyboardShortcut("w")
            }
            CommandGroup(before: .windowList) {
                Button("Open MAC Widgets") { delegate.openEditor() }.keyboardShortcut("0")
            }
            CommandGroup(replacing: .help) {
                Link("MAC Widgets on GitHub", destination: URL(string: "https://github.com/prem-raichura/Mac-Widgets#use")!)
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
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    let gitHub = GitHubAccount()
    private let motion = MotionWatcher()
    private let desktop = DesktopScene()
    private var editor: NSWindow?

    private var receivedLink = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.showStartupProblem()
        gitHub.start()
        motion.start()
        followDesktop()
        // Started by the Mac at login, the app stays quietly in the menu bar.
        let atLogin = NSAppleEventManager.shared().currentAppleEvent?.isLoginLaunch ?? false
        if !receivedLink && !atLogin { openEditor() }
    }

    /// Runs again after each change of the theme, the power source or the lock.
    private func followDesktop() {
        withObservationTracking {
            let vibe = model.data.studio.vibe
            desktop.update(vibe, rules: motion.rules.allowing(battery: vibe.movesOnBattery))
        } onChange: { [weak self] in
            Task { @MainActor in self?.followDesktop() }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        receivedLink = true
        for url in urls {
            switch DeepLink(url: url) {
            case .open: openEditor()
            case .show(let section):
                model.show(section)
                openEditor()
            case .vibe(let page):
                model.show(.vibe(page))
                openEditor()
            case .studio(let kind):
                model.openStudio(kind)
                openEditor()
            case .markHabitDone(let id):
                model.markHabitDone(id)
                giveFocusBack()
            case nil: break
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
            editor = EditorView.makeWindow(for: model, gitHub: gitHub, motion: motion)
        }
        guard let editor else { return }
        if editor.isMiniaturized { editor.deminiaturize(nil) }
        if !editor.frame.isReachable(on: NSScreen.screens.map(\.visibleFrame)) { editor.center() }
        NSApp.unhide(nil)
        NSApp.activate()
        editor.makeKeyAndOrderFront(nil)
        editor.orderFrontRegardless()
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
