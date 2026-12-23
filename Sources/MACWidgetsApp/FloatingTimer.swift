import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The small glass timer in a corner of the screen while Focus runs (D-022a). Off until somebody switches it on.
@MainActor
final class FloatingTimer {
    private let model: AppModel
    private let focus: FocusController
    private let defaults: UserDefaults
    private let open: () -> Void
    private(set) var panel: TimerPanel?
    private var moves: NSObjectProtocol?
    private let arrival = Arrival()
    private static let spotKey = "FloatingTimerSpot"

    init(model: AppModel, focus: FocusController, defaults: UserDefaults = .standard, open: @escaping () -> Void) {
        self.model = model
        self.focus = focus
        self.defaults = defaults
        self.open = open
    }

    /// While a session or break runs or waits. It hides with the switch that hides Nimbus for a shared screen.
    static func isShown(_ data: AppData) -> Bool {
        data.focusSettings.showsFloatingTimer && data.focusTimer.phase != .idle && !data.pet.hidesWhileSharing
    }

    /// Where the panel goes: where it was left, or the top right corner when that place is not on a screen any more.
    static func spot(for size: NSSize, saved: NSPoint?, screens: [NSRect]) -> NSPoint {
        guard let first = screens.first else { return .zero }
        if let saved {
            let frame = NSRect(origin: saved, size: size)
            if screens.contains(where: { $0.intersection(frame).width >= size.width * 0.6 && $0.intersection(frame).height >= size.height * 0.6 }) {
                let screen = screens.max { $0.intersection(frame).width * $0.intersection(frame).height < $1.intersection(frame).width * $1.intersection(frame).height }
                return clamped(frame, to: screen ?? first).origin
            }
        }
        // 16 pt from the side and 12 pt from the top, measured from the glass and not from its shadow.
        return NSPoint(x: first.maxX - size.width - 16 + TimerPanel.shadow.trailing, y: first.maxY - size.height - 12 + TimerPanel.shadow.top)
    }

    /// All of the glass on the screen. Its shadow may stick out.
    static func clamped(_ frame: NSRect, to screen: NSRect) -> NSRect {
        let edges = TimerPanel.shadow
        let x = max(min(frame.minX, screen.maxX - frame.width + edges.trailing), screen.minX - edges.leading)
        let y = max(min(frame.minY, screen.maxY - frame.height + edges.top), screen.minY - edges.bottom)
        return NSRect(origin: NSPoint(x: x, y: y), size: frame.size)
    }

    /// Another text size makes another pill. The top stays, and the side that is nearer to the edge of the screen.
    static func resized(_ frame: NSRect, to size: NSSize, on screen: NSRect) -> NSRect {
        let x = frame.midX > screen.midX ? frame.maxX - size.width : frame.minX
        return clamped(NSRect(x: x, y: frame.maxY - size.height, width: size.width, height: size.height), to: screen)
    }

    static func savedSpot(in defaults: UserDefaults) -> NSPoint? { defaults.string(forKey: spotKey).map(NSPointFromString) }

    var isVisible: Bool { panel?.isVisible ?? false }

    /// Follows the settings and the timer from now on.
    func start() {
        withObservationTracking {
            resize(for: model.data.appearance.textSize)
            show(Self.isShown(model.data))
        } onChange: { [weak self] in
            Task { @MainActor in self?.start() }
        }
    }

    private func resize(for textSize: TextSize) {
        guard let panel, let view = panel.contentView else { return }
        view.layoutSubtreeIfNeeded()
        let size = view.fittingSize
        guard size != panel.frame.size, let screen = panel.screen ?? NSScreen.main else { return }
        panel.setFrame(Self.resized(panel.frame, to: size, on: screen.visibleFrame), display: true)
    }

    private func show(_ isShown: Bool) {
        guard isShown != isVisible else { return }
        if isShown {
            let panel = panel ?? makePanel()
            self.panel = panel
            panel.setFrameOrigin(Self.spot(for: panel.frame.size, saved: Self.savedSpot(in: defaults), screens: NSScreen.screens.map(\.visibleFrame)))
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            arrival.isHere = true
            fade(panel, to: 1) {}
        } else if let panel {
            fade(panel, to: 0) { [weak self] in
                // Wanted again while it was fading.
                guard let self, !Self.isShown(self.model.data) else { return panel.alphaValue = 1 }
                panel.orderOut(nil)
                self.arrival.isHere = false
            }
        }
    }

    private func fade(_ panel: NSPanel, to alpha: Double, then done: @escaping @MainActor () -> Void) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = MotionTiming.reducedFade
            panel.animator().alphaValue = alpha
        } completionHandler: {
            MainActor.assumeIsolated(done)
        }
    }

    private func makePanel() -> TimerPanel {
        let panel = TimerPanel(content: TimerPill(model: model, focus: focus, arrival: arrival, open: open) { [weak self] in self?.panel }.modifier(AppLook(model: model)))
        moves = NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let panel = self.panel, panel.isVisible else { return }
                self.defaults.set(NSStringFromPoint(panel.frame.origin), forKey: Self.spotKey)
            }
        }
        return panel
    }
}

/// Whether the pill is on the screen. It pops in each time it comes.
@MainActor @Observable
private final class Arrival {
    var isHere = false
}

/// Floats above other windows on every desktop and never takes the keyboard from the app in use.
final class TimerPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Room around the glass for its shadow.
    static let shadow = EdgeInsets(top: 16, leading: 26, bottom: 36, trailing: 26)
    /// Where the mouse is on the screen. Tests cannot move the real one.
    static var pointer: () -> NSPoint = { NSEvent.mouseLocation }
    private var grip: NSPoint?

    /// Follows the mouse by the point where it was grabbed. The panel moves under the pointer, so places inside the
    /// panel would not do.
    func drag() {
        let mouse = Self.pointer()
        let grip = grip ?? NSPoint(x: mouse.x - frame.minX, y: mouse.y - frame.minY)
        self.grip = grip
        setFrameOrigin(NSPoint(x: mouse.x - grip.x, y: mouse.y - grip.y))
    }

    func drop() { grip = nil }

    init(content: some View) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        title = "Focus timer"
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false   // The glass has its own.
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        hidesOnDeactivate = false
        canHide = false     // Closing the window hides the app, but not the timer.
        isReleasedWhenClosed = false
        let view = FirstClickView(rootView: AnyView(content))
        contentView = view
        setContentSize(view.fittingSize)
    }

    /// The panel is never the active window, so the first click has to count.
    private final class FirstClickView: NSHostingView<AnyView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }
}

/// A dot, the time, what it is for, and Pause. A click opens Focus, a drag moves it.
private struct TimerPill: View {
    let model: AppModel
    let focus: FocusController
    let arrival: Arrival
    let open: () -> Void
    let panel: () -> TimerPanel?
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let data = model.data, glass = GlassMaterial.resolve(.floating, in: appearance)
        TimelineView(CountdownSchedule(end: data.focusTimer.endsAt)) { _ in
            let timer = data.focusTimer.settled(at: model.date, settings: data.focusSettings)
            let time = FocusLines.clock(timer, data.focusSettings, at: model.date), what = timer.phase == .rest ? "Break" : data.focusGoalTitle ?? "Focus"
            HStack(spacing: 10) {
                Circle().fill(Color.token(.brandPeach, in: appearance)).frame(width: 9, height: 9)
                Text(FocusLines.widestClock(data, at: model.date)).hidden().overlay(alignment: .leading) { Text(time).foregroundStyle(Color.token(.textPrimary, in: appearance)) }
                    .designType(.headline).monospacedDigit().fixedSize()
                AtMost(width: 110 * data.appearance.textSize.rawValue) {
                    Text(what).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).lineLimit(1)
                }
                Button(timer.isPaused ? "Resume" : "Pause") { focus.perform(.toggle) }.crystalButton(.secondary, small: true).fixedSize()
                    .focusable(false)   // This panel never has the keyboard.
            }
            .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8)
            .contentShape(Capsule())
            .accessibilityElement(children: .contain)
            .accessibilityLabel("\(what), \(time) left\(timer.isPaused ? ", paused" : "")")
            .accessibilityAction(named: "Open Focus", open)
        }
        .background { PillGlass().clipShape(Capsule()) }
        .overlay { Capsule().strokeBorder(Color(glass.rim), lineWidth: glass.rimWidth) }
        .elevation(.e4)
        .fixedSize()
        .scaleEffect(arrival.isHere || reduceMotion ? 1 : 0.86)
        .animation(reduceMotion ? nil : .token(.pop, lowPower: appearance.lowPower), value: arrival.isHere)
        .padding(TimerPanel.shadow)
        .onTapGesture(perform: open)
        .gesture(moving)
    }

    private var moving: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .global).onChanged { _ in panel()?.drag() }.onEnded { _ in panel()?.drop() }
    }
}

/// As wide as its content, up to a limit. A frame would take the whole width it may have.
private struct AtMost: Layout {
    let width: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let own = view.sizeThatFits(.unspecified)
        return CGSize(width: min(own.width, width), height: own.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// The window's measured glass in the shape of the pill, so that the time reads over anything.
private struct PillGlass: View {
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let glass = GlassMaterial.resolve(.window, in: appearance, over: .windowBackdrop(dark: appearance.dark))
        ZStack {
            if !glass.isSolid { BehindWindowBlur(isPill: true) }
            Color(glass.floor)
            LinearGradient(colors: [Color(glass.top), Color(glass.bottom)], startPoint: .top, endPoint: .bottom)
        }
    }
}

/// Ticks when the countdown to `end` reaches a whole second, and stops with it. Without an end, or unseen, it never ticks.
struct CountdownSchedule: TimelineSchedule {
    let end: Date?
    var isSeen = true

    func entries(from start: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var next: Date? = start
        return AnyIterator {
            guard let current = next else { return nil }
            next = nil
            if isSeen, let end, current < end {
                let left = end.timeIntervalSince(current)
                // The next whole second below what is left now.
                next = end.addingTimeInterval(-max(0, (left - 0.001).rounded(.down)))
            } else if isSeen, end != nil, current != .distantFuture, current != start {
                next = .distantFuture   // macOS never draws the last date of a schedule.
            }
            return current
        }
    }
}
