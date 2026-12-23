import AppKit
import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI

/// Shows the theme over the wallpaper, behind the icons, the widgets and all windows: its picture, its
/// movement, or both. The wallpaper of the Mac itself is never changed, because macOS cannot put back every
/// kind of it.
@MainActor
final class DesktopScene {
    struct Plan: Equatable {
        var picture: Bool
        var moves: Bool
        var isNeeded: Bool { picture || moves }
    }

    /// Nothing moves while the scene has to rest, but the picture stays.
    static func plan(_ vibe: VibeSettings, _ rules: MotionRules, on day: Day) -> Plan {
        Plan(picture: vibe.shows(.wallpaper, on: day), moves: vibe.shows(.desktop, on: day) && !rules.isPaused)
    }

    private struct Layer {
        let window: NSWindow
        let picture: NSHostingView<AnyView>
        let movement: SceneLayerView
    }

    private var layers: [Layer] = []
    private var vibe = VibeSettings()
    private var rules = MotionRules()
    private var today = Day(.now)
    private var isLight = false

    init() {
        Task { [weak self] in
            let changes = NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification)
            for await _ in changes.map({ _ in }) { self?.rebuild() }
        }
    }

    func update(_ vibe: VibeSettings, rules: MotionRules, today: Day, isLight: Bool) {
        self.isLight = isLight
        self.vibe = vibe
        self.rules = rules
        self.today = today
        let plan = Self.plan(vibe, rules, on: today)
        if plan.isNeeded != !layers.isEmpty { rebuild() } else { layers.forEach { show(plan, in: $0) } }
    }

    private func rebuild() {
        layers.forEach { $0.window.close() }
        let plan = Self.plan(vibe, rules, on: today)
        layers = plan.isNeeded ? NSScreen.screens.map(makeLayer) : []
        for layer in layers {
            show(plan, in: layer)
            layer.window.orderFrontRegardless()
        }
    }

    private func show(_ plan: Plan, in layer: Layer) {
        layer.picture.isHidden = !plan.picture
        let theme = vibe.theme(on: today)
        layer.picture.rootView = plan.picture
            ? AnyView(ThemeArt(theme, scene: vibe.scene, day: today, showsFlakes: !plan.moves, inDaylight: isLight)) : AnyView(EmptyView())
        layer.movement.show(theme, intensity: vibe.intensity, isPaused: !plan.moves, hasPicture: plan.picture, inDaylight: isLight && plan.picture)
    }

    private func makeLayer(on screen: NSScreen) -> Layer {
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

        let frame = NSRect(origin: .zero, size: screen.frame.size)
        let content = NSView(frame: frame)
        let picture = NSHostingView(rootView: AnyView(EmptyView()))
        picture.safeAreaRegions = []   // The picture goes on behind the menu bar and the notch.
        let movement = SceneLayerView(frame: frame)
        for view in [picture, movement] {
            view.frame = frame
            view.autoresizingMask = [.width, .height]
            content.addSubview(view)
        }
        window.contentView = content
        window.setFrame(screen.frame, display: true)
        return Layer(window: window, picture: picture, movement: movement)
    }
}
