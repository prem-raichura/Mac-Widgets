import AppKit
import MACWidgetsCore
import MACWidgetsScenes
import QuartzCore
import SceneKit

/// Nimbus above all windows: a see-through panel over the screen with a small 3D view that moves.
/// Clicks pass through everywhere except Nimbus itself, and the panel never takes focus from the app in front.
@MainActor final class PetScreen: NSObject {
    let controller: PetController
    private let model: AppModel
    private let openPetPage: () -> Void
    private var panel: NSPanel?, view: PetSceneView?, stage: NimbusStage?, link: CADisplayLink?
    private var last: CFTimeInterval = 0, time = 0.0
    /// Decides when a new picture is needed; and when the pose was last applied.
    private var gate = PetDrawGate(), appliedAt = 0.0
    /// The Windows Nimbus is masked by now.
    private var shownCover: [CGRect] = []

    init(model: AppModel, controller: PetController, openPetPage: @escaping () -> Void) {
        self.model = model; self.controller = controller; self.openPetPage = openPetPage
    }

    func start() {
        Task {
            // The smooth bodies are built off the main thread, so the app does not stall.
            await NimbusNode.prepare(PetShape.allCases)
            makePanel()
            listen()
        }
    }

    private func makePanel() {
        let screen = NSScreen.screens.first?.frame ?? .zero
        let panel = Self.makeWindow(frame: screen)
        let content = NSView(frame: CGRect(origin: .zero, size: screen.size)); content.wantsLayer = true
        panel.contentView = content
        let stage = NimbusStage(shape: controller.shape, look: controller.look)
        let view = PetSceneView(stage: stage)
        view.screen = self
        content.addSubview(view)
        self.panel = panel; self.view = view; self.stage = stage
        controller.onFrame = { [weak self] rig, blink, look, shape, dt in self?.draw(rig, blink: blink, look: look, shape: shape, dt: dt) }
        panel.orderFrontRegardless()
        let link = Self.makeClock(on: panel, target: self, selector: #selector(frame(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func frame(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt = last == 0 ? 1.0 / 60 : min(0.1, now - last)
        last = now
        controller.tick(dt: dt)
        let rate = Float(max(controller.frameRate, 2))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: rate / 2, maximum: rate, preferred: rate)
    }

    private func draw(_ rig: PetRig, blink: Double, look: PetLook, shape: PetShape, dt: Double) {
        guard let panel, let view, let stage else { return }
        time += dt
        Self.show(controller.visible, panel: panel, view: view)
        guard controller.visible else { return }
        // The view shows about 1.75 times Nimbus's height; its feet sit a fifth of the way up.
        let side = controller.size * 1.75, feet = controller.body.position
        Self.place(view, at: CGRect(x: feet.x - side / 2 - panel.frame.minX, y: feet.y - side * NimbusStage.feetLine(for: shape, upsideDown: controller.body.hold == .upsideDown) - panel.frame.minY, width: side, height: side))
        // Clicks reach Nimbus only where Nimbus is.
        let pointer = NSEvent.mouseLocation
        let body = Self.bodyRect(feet: feet, size: controller.size, hold: controller.held ? .held : controller.body.hold)
        let cover = controller.held ? [] : controller.cover
        panel.ignoresMouseEvents = !Self.takesClick(at: pointer, body: body, cover: cover) && !controller.held
        // Behind a Window in front of its Support, Nimbus is hidden.
        if cover != shownCover, let content = panel.contentView {
            shownCover = cover
            if cover.isEmpty { content.layer?.mask = nil } else {
                let mask = (content.layer?.mask as? CAShapeLayer) ?? CAShapeLayer()
                mask.path = Self.maskPath(bounds: content.bounds, cover: cover, panelOrigin: panel.frame.origin)
                content.layer?.mask = mask
            }
        }
        // A new picture only when something visible changed, after the move so a new size is in place.
        // Breathing while still is the layer's job.
        let frame = PetFrame(rig: rig, blink: blink, look: look, shape: shape, size: controller.size, still: controller.frameRate < 60)
        view.breathe(frame.breathing)
        guard gate.shouldDraw(frame, dt: dt, visible: true, surfaceChanged: view.wantsPicture) else { return }
        stage.reshape(shape, look: look)
        stage.nimbus.apply(frame.rig, blink: blink, look: look, dt: time - appliedAt, time: time)
        appliedAt = time
        view.draw(time: time)
    }

    /// Nimbus's clock. It belongs to the window's content, which is never hidden: a hidden view's clock stops,
    /// and then nothing could bring Nimbus back.
    static func makeClock(on panel: NSPanel, target: Any, selector: Selector) -> CADisplayLink {
        (panel.contentView ?? NSView()).displayLink(target: target, selector: selector)
    }

    /// The see-through window over the screen. It stays when the app is hidden: closing the app's window hides the app
    /// so the next app gets the focus, and ⌘H or "Hide Others" in another app hide it too.
    static func makeWindow(frame: CGRect) -> NSPanel {
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        panel.ignoresMouseEvents = true; panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false
        panel.canHide = false
        return panel
    }

    /// Nimbus's clock belongs to its window: taking the window off the screen would stop the clock, and then nothing
    /// could bring Nimbus back. So hiding hides only the view; the see-through window stays and lets every click through.
    static func show(_ visible: Bool, panel: NSPanel, view: NSView) {
        if view.isHidden == visible { view.isHidden = !visible }
        if !visible { panel.ignoresMouseEvents = true }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    /// What Nimbus's panel shows, in its own coordinates: everything except the Windows in front (screen coordinates).
    static func maskPath(bounds: CGRect, cover: [CGRect], panelOrigin: CGPoint) -> CGPath {
        let hidden = CGMutablePath()
        for rect in cover { hidden.addRect(rect.offsetBy(dx: -panelOrigin.x, dy: -panelOrigin.y)) }
        // Overlapping Windows stay hidden: subtracting fills by winding, so an overlap is not shown again.
        return CGPath(rect: bounds, transform: nil).subtracting(hidden)
    }

    /// A click belongs to Nimbus only on its body, and not where a Window in front hides it.
    static func takesClick(at point: CGPoint, body: CGRect, cover: [CGRect]) -> Bool {
        body.contains(point) && !cover.contains { $0.contains(point) }
    }

    /// Where Nimbus's body is on the screen, for clicks: above its feet, below them when upside down,
    /// and reaching down over the edge while its legs hang.
    static func bodyRect(feet: CGPoint, size: CGFloat, hold: PetHold) -> CGRect {
        switch hold {
        case .upsideDown: CGRect(x: feet.x - size * 0.65, y: feet.y - size * 1.15, width: size * 1.3, height: size * 1.15)
        case .edgeSitting: CGRect(x: feet.x - size * 0.65, y: feet.y - size * 0.35, width: size * 1.3, height: size * 1.5)
        default: CGRect(x: feet.x - size * 0.65, y: feet.y, width: size * 1.3, height: size * 1.15)
        }
    }

    /// Resizing the 3D view throws its drawing surfaces away: only a new size resizes it, a move only moves it.
    static func place(_ view: NSView, at frame: CGRect) {
        if view.frame.size != frame.size { view.frame = frame } else if view.frame.origin != frame.origin { view.setFrameOrigin(frame.origin) }
    }

    private func listen() {
        let distributed = DistributedNotificationCenter.default()
        distributed.addObserver(self, selector: #selector(locked), name: .init("com.apple.screenIsLocked"), object: nil)
        distributed.addObserver(self, selector: #selector(unlocked), name: .init("com.apple.screenIsUnlocked"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(sleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(wake), name: NSWorkspace.screensDidWakeNotification, object: nil)
    }

    @objc private func locked() { controller.setLocked(true) }
    @objc private func unlocked() { controller.setLocked(false); controller.force(.stretch, seconds: 2) }
    @objc private func sleep() { link?.isPaused = true }
    @objc private func wake() { last = 0; link?.isPaused = false; controller.screensChanged() }
    @objc private func screensChanged() {
        if let screen = NSScreen.screens.first?.frame { panel?.setFrame(screen, display: false); panel?.contentView?.frame = CGRect(origin: .zero, size: screen.size) }
        controller.screensChanged()
    }

    // MARK: The mouse on Nimbus

    fileprivate func pressed(_ event: NSEvent) {
        if event.clickCount == 2 { openPetPage() }
    }
    fileprivate func dragged(from start: CGPoint, to point: CGPoint) {
        if !controller.held { controller.pickUp(at: start) }
        controller.drag(to: point)
    }
    fileprivate func released(dragged: Bool) { if dragged { controller.drop() } else { controller.poke() } }

    fileprivate func menu() -> NSMenu {
        let menu = NSMenu()
        let hide = NSMenuItem(title: "Hide \(model.data.pet.name) for 1 hour", action: #selector(hideForAnHour), keyEquivalent: ""); hide.target = self
        let settings = NSMenuItem(title: "Pet settings…", action: #selector(showSettings), keyEquivalent: ""); settings.target = self
        menu.items = [hide, settings]
        return menu
    }
    @objc private func hideForAnHour() { model.hidePet(for: 3600) }
    @objc private func showSettings() { openPetPage() }
}

/// The 3D view: hands mouse presses, drags and right clicks to the screen.
final class PetSceneView: NimbusView {
    fileprivate weak var screen: PetScreen?
    private var start: CGPoint?, moved = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { start = NSEvent.mouseLocation; moved = false; screen?.pressed(event) }
    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let point = NSEvent.mouseLocation
        if !moved && hypot(point.x - start.x, point.y - start.y) < 4 { return }
        moved = true
        screen?.dragged(from: start, to: point)
    }
    override func mouseUp(with event: NSEvent) {
        if event.clickCount < 2 { screen?.released(dragged: moved) }
        start = nil; moved = false
    }
    override func rightMouseDown(with event: NSEvent) {
        guard let menu = screen?.menu() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}
