import AppKit
import MACWidgetsCards
import MACWidgetsCore
import Observation
import SwiftUI

/// Whether the window's content is under fog. The views follow it.
@MainActor @Observable
final class WindowFog {
    var phase = FogPhase.veiled
    /// False while the window is closed, in the Dock or covered. macOS lets its pages tick on then, so they ask.
    var isSeen = true
}

/// The glass window. It opens as fog clears and frosts over before it closes (D-039).
final class EditorWindow: NSWindow, NSWindowDelegate {
    private(set) var fog = WindowFog()
    /// Reduce Motion or Reduce Transparency: only a fade.
    var isReduced: () -> Bool = {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }
    /// Counts openings and closings, so that a window opened again while it closes stays open.
    private var turn = 0

    convenience init(content: NSViewController, fog: WindowFog, frameName: String?) {
        self.init(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                  backing: .buffered, defer: false)
        self.fog = fog
        contentViewController = content
        delegate = self
        title = "MAC Widgets"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        titlebarSeparatorStyle = .none
        isOpaque = false
        backgroundColor = .clear
        isReleasedWhenClosed = false
        // Opens on the desktop in use, instead of the one where it was left.
        collectionBehavior = [.managed, .moveToActiveSpace, .fullScreenPrimary]
        contentMinSize = NSSize(width: WindowSize.smallest.width, height: WindowSize.smallest.height)
        let room = NSScreen.main?.visibleFrame.size ?? NSSize(width: WindowSize.standard.width, height: WindowSize.standard.height)
        let size = WindowSize.standard.fitting(WindowSize(width: room.width, height: room.height))
        setContentSize(NSSize(width: size.width, height: size.height))
        center()
        if let frameName {
            let kept = Self.keptFrame(frameName)
            setFrameAutosaveName(frameName)   // Also restores the frame kept under this name.
            // macOS puts a frame from a second screen on the main one, also while the second is there (seen on 27.3).
            if let kept, kept != frame, kept.isReachable(on: NSScreen.screens.map(\.visibleFrame)) { setFrame(kept, display: false) }
        }
    }

    /// macOS keeps the frame of the window first, then the one of its screen.
    private static func keptFrame(_ name: String) -> NSRect? {
        let parts = UserDefaults.standard.string(forKey: "NSWindow Frame \(name)")?.split(separator: " ").compactMap { Double($0) } ?? []
        return parts.count >= 4 ? NSRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3]) : nil
    }

    /// What gets the keyboard has to be in sight (13). Not after a click: the control would move away under the pointer.
    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        guard super.makeFirstResponder(responder) else { return false }
        let isClick = switch NSApp.currentEvent?.type { case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp: true; default: false }
        if !isClick, let view = firstResponder as? NSView, view.enclosingScrollView != nil { view.scrollToVisible(view.bounds.insetBy(dx: -8, dy: -8)) }
        return true
    }

    func open() {
        turn += 1
        let wasOpen = isVisible, thisTurn = turn
        if !wasOpen {
            fog.phase = .veiled
            alphaValue = 0
        }
        makeKeyAndOrderFront(nil)
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = MotionTiming.reducedFade
            animator().alphaValue = 1
        }
        guard !wasOpen else {
            fog.phase = .clear
            return
        }
        // The veil has to be on screen once before it can clear.
        Task { [weak self] in
            guard let self, turn == thisTurn else { return }
            fog.phase = .clear
        }
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        let isSeen = occlusionState.contains(.visible)
        if fog.isSeen != isSeen { fog.isSeen = isSeen }
    }

    /// The close button and Command-W. The window frosts over first and closes right after.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard fog.phase != .leaving else { return false }
        turn += 1
        let thisTurn = turn, time = FogLook.closingTime(reduced: isReduced())
        fog.phase = .leaving
        NSAnimationContext.runAnimationGroup { context in
            context.duration = time
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(time))
            guard let self, turn == thisTurn else { return }
            close()
            alphaValue = 1
        }
        return false
    }
}

/// The blur of what lies behind the window, always as strong as when it was measured for `RGBA.windowBackdrop`.
struct BehindWindowBlur: NSViewRepresentable {
    /// Round ends. The blur behind a window is cut by a picture, not by the views around it.
    var isPill = false

    private static let pill: NSImage = {
        let radius = 24.0, image = NSImage(size: NSSize(width: radius * 2 + 1, height: radius * 2), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius - 1, left: radius, bottom: radius - 1, right: radius)
        image.resizingMode = .stretch
        return image
    }()

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        if isPill { view.maskImage = Self.pill }
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// The main pane's glass (D-008). Thickened just enough to read over any wallpaper or window behind it.
struct WindowGlass: View {
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let glass = GlassMaterial.resolve(.window, in: appearance, over: .windowBackdrop(dark: appearance.dark))
        ZStack {
            if !glass.isSolid { BehindWindowBlur() }
            Color(glass.floor)
            LinearGradient(colors: [Color(glass.top), Color(glass.bottom)], startPoint: .top, endPoint: .bottom)
            if !glass.isSolid && !appearance.highContrastGlass {
                GeometryReader { space in
                    let reach = max(space.size.width, space.size.height), peach = Color(WindowLight.peach(dark: appearance.dark)), blue = Color(WindowLight.blue(dark: appearance.dark))
                    RadialGradient(colors: [peach, peach.opacity(0)], center: UnitPoint(x: 0.16, y: 0.12), startRadius: 0, endRadius: reach * 0.62)
                    RadialGradient(colors: [blue, blue.opacity(0)], center: UnitPoint(x: 0.92, y: 0.72), startRadius: 0, endRadius: reach * 0.66)
                }
            }
            // The light on the upper edge (D-007). macOS draws the rest of the rim, whose corners are its own.
            LinearGradient(colors: [.clear, Color(glass.rim), Color(glass.rim), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(height: glass.rimWidth).padding(.horizontal, 12).frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityHidden(true)
    }
}

/// The frosted veil over the content while the window opens and closes.
struct FogModifier: ViewModifier {
    let fog: WindowFog
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.designAppearance) private var appearance

    func body(content: Content) -> some View {
        let reduced = reduceMotion || reduceTransparency
        let look = FogLook.look(fog.phase, reduced: reduced)
        let leaving = fog.phase == .leaving
        content
            .scaleEffect(look.scale)
            .animation(reduced ? nil : leaving ? .designExit : .token(.pop, lowPower: appearance.lowPower), value: fog.phase)
            .overlay {
                ZStack {
                    // Taken away when clear, so that no blur is left to draw while the window is in use.
                    if look.veil > 0 {
                        ZStack {
                            Rectangle().fill(.ultraThinMaterial)
                            appearance.dark ? Color(red: 30/255, green: 38/255, blue: 54/255).opacity(0.5) : Color.white.opacity(0.4)
                        }
                        .transition(.opacity)
                    }
                }
                .animation(reduced ? nil : leaving ? .easeIn(duration: FogLook.frosting) : .easeOut(duration: MotionTiming.fogClear), value: fog.phase)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}
