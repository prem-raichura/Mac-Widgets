import AppKit
import MACWidgetsCore
import MACWidgetsScenes

/// Lets the theme move over the wallpaper, behind the icons, the widgets and all windows.
@MainActor
final class DesktopScene {
    private var windows: [NSWindow] = []
    private var settings = VibeSettings()
    private var rules = MotionRules()

    init() {
        Task { [weak self] in
            let changes = NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification)
            for await _ in changes.map({ _ in }) { self?.rebuild() }
        }
    }

    func update(_ settings: VibeSettings, rules: MotionRules) {
        let wasShown = isShown
        let changed = settings != self.settings
        self.settings = settings
        self.rules = rules
        if isShown != wasShown || (isShown && changed) { rebuild() }
    }

    private var isShown: Bool { settings.shows(.desktop) && !rules.isPaused }

    private func rebuild() {
        windows.forEach { $0.close() }
        windows = isShown ? NSScreen.screens.map(makeWindow) : []
    }

    private func makeWindow(on screen: NSScreen) -> NSWindow {
        let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        window.ignoresMouseEvents = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.canHide = false
        window.isExcludedFromWindowsMenu = true
        window.animationBehavior = .none
        window.setAccessibilityElement(false)
        let view = SceneLayerView(frame: NSRect(origin: .zero, size: screen.frame.size))
        window.contentView = view
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
        view.show(settings.theme, intensity: settings.intensity, isPaused: false)
        return window
    }
}
