import AppKit
import MACWidgetsCore
import MACWidgetsScenes
import QuartzCore
import SceneKit

/// A short sine tone with a raised-cosine envelope. Created only after the owner opts in.
@MainActor enum PetChime {
    static let samples: [Double] = (0...3528).map { i in
        let phase = Double(i) / 3528
        let envelope = 0.5 - 0.5 * cos(2 * .pi * phase)
        return 0.10 * envelope * sin(2 * .pi * 660 * Double(i) / 44100)
    }
    private static let sound: NSSound? = {
        var data = Data()
        func write<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        let bytes = UInt32(samples.count * 2)
        data.append(contentsOf: "RIFF".utf8); write(bytes + 36)
        data.append(contentsOf: "WAVEfmt ".utf8); write(UInt32(16))
        write(UInt16(1)); write(UInt16(1)); write(UInt32(44100)); write(UInt32(88200))
        write(UInt16(2)); write(UInt16(16))
        data.append(contentsOf: "data".utf8); write(bytes)
        for sample in samples { write(Int16(sample * 32767)) }
        return NSSound(data: data)
    }()

    static func play() { sound?.play() }
}

/// Nimbus above all windows: a see-through panel over the screen with a small 3D view that moves.
/// Clicks pass through everywhere except Nimbus itself, and the panel never takes focus from the app in front.
@MainActor final class PetScreen: NSObject {
    let controller: PetController
    private let model: AppModel
    private let openPetPage: () -> Void
    /// One see-through panel per Display; Nimbus's view sits in the one of its Display.
    private var panels: [UInt32: NSPanel] = [:], view: PetSceneView?, stage: NimbusStage?, link: CADisplayLink?
    private var clockPanel: NSPanel?, shownOn: UInt32?
    /// "Show what Nimbus sees", and the processor use it shows.
    private var debug: PetDebugLayer?, debugAge = 0.0, cpuMark: (wall: Double, used: Double)?, cpu = 0.0
    private var last: CFTimeInterval = 0, time = 0.0
    /// Decides when a new picture is needed; and when the pose was last applied.
    private var gate = PetDrawGate(), appliedAt = 0.0
    /// The Windows Nimbus is masked by now.
    private var shownCover: [CGRect] = []
    /// An Entrance was drawn last time: one more picture ends it cleanly.
    private var wasEntering = false
    private var sleepGate = PetSleepGate()
    private let bubble: NimbusBubble

    init(model: AppModel, controller: PetController, openPetPage: @escaping () -> Void) {
        self.model = model; self.controller = controller; self.openPetPage = openPetPage
        bubble = NimbusBubble(model: model)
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
        let stage = NimbusStage(shape: controller.shape, look: controller.look)
        let view = PetSceneView(stage: stage)
        view.screen = self
        self.view = view; self.stage = stage
        arrangePanels()
        controller.onFrame = { [weak self] rig, blink, look, shape, dt in self?.draw(rig, blink: blink, look: look, shape: shape, dt: dt) }
        controller.startUp(version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
    }

    /// Makes, moves and closes panels to match the Displays now. The clock lives on the main Display's panel.
    private func arrangePanels() {
        var screens: [UInt32: CGRect] = [:]
        for screen in NSScreen.screens {
            let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
            screens[id] = screen.frame
        }
        let change = Self.panelChanges(screens: screens, panels: panels.mapValues(\.frame))
        for id in change.remove { panels[id]?.orderOut(nil); panels[id] = nil }
        for id in change.add {
            let frame = screens[id] ?? .zero
            let panel = Self.makeWindow(frame: frame)
            let content = NSView(frame: CGRect(origin: .zero, size: frame.size)); content.wantsLayer = true
            panel.contentView = content
            panel.orderFrontRegardless()
            panels[id] = panel
        }
        for id in change.resize {
            let frame = screens[id] ?? .zero
            panels[id]?.setFrame(frame, display: false); panels[id]?.contentView?.frame = CGRect(origin: .zero, size: frame.size)
        }
        if clockPanel == nil || !panels.values.contains(where: { $0 === clockPanel }) {
            link?.invalidate()
            let main = NSScreen.screens.first.flatMap { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value }
            if let home = main.flatMap({ panels[$0] }) ?? panels.values.first {
                clockPanel = home
                let link = Self.makeClock(on: home, target: self, selector: #selector(frame(_:)))
                link.add(to: .main, forMode: .common)
                self.link = link
            }
        }
        // Release the old panel before forgetting it, even if that display stays connected.
        if let old = shownOn.flatMap({ panels[$0] }) { Self.releasePanel(old) }
        shownOn = nil
    }

    static func releasePanel(_ panel: NSPanel) {
        panel.ignoresMouseEvents = true
        panel.contentView?.layer?.mask = nil
    }

    /// The panel Nimbus's view belongs in. While it is being dragged it stays where the drag began: moving the view
    /// to another window then would lose the rest of the drag, and the release with it.
    static func viewHome(display: UInt32, shownOn: UInt32?, held: Bool) -> UInt32 {
        held ? (shownOn ?? display) : display
    }

    /// Which panels to make, close, or move to a changed Display frame.
    static func panelChanges(screens: [UInt32: CGRect], panels: [UInt32: CGRect]) -> (add: [UInt32], remove: [UInt32], resize: [UInt32]) {
        (add: screens.keys.filter { panels[$0] == nil }.sorted(),
         remove: panels.keys.filter { screens[$0] == nil }.sorted(),
         resize: screens.keys.filter { id in panels[id].map { $0 != screens[id] } ?? false }.sorted())
    }

    @objc private func frame(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt = last == 0 ? 1.0 / 60 : min(0.1, now - last)
        last = now
        controller.tick(dt: dt)
        let rate = Float(max(controller.frameRate, 2))
        if link.preferredFrameRateRange.preferred != rate {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: rate / 2, maximum: rate, preferred: rate)
        }
    }

    private func draw(_ rig: PetRig, blink: Double, look: PetLook, shape: PetShape, dt: Double) {
        let home = Self.viewHome(display: controller.display, shownOn: shownOn, held: controller.held)
        guard let view, let stage, let panel = panels[home] ?? panels.values.first else { return }
        time += dt
        // Nimbus moved to another Display: its view moves to that Display's panel (after a drag, once let go).
        if shownOn != home {
            if let old = shownOn.flatMap({ panels[$0] }) { Self.releasePanel(old) }
            view.removeFromSuperview()
            panel.contentView?.addSubview(view)
            panel.contentView?.layer?.mask = nil
            shownOn = home; shownCover = []
        }
        Self.show(controller.visible, panel: panel, view: view, outline: debug?.layer)
        model.nimbusIs(controller.presence)
        guard controller.visible else { hideOverlay(); return }
        // The view shows about 1.75 times Nimbus's height; its feet sit a fifth of the way up.
        let side = controller.size * 1.75, feet = controller.body.position
        Self.place(view, at: CGRect(x: feet.x - side / 2 - panel.frame.minX, y: feet.y - side * NimbusStage.feetLine(for: shape, upsideDown: controller.body.hold == .upsideDown) - panel.frame.minY, width: side, height: side))
        outline(on: panel, dt: dt)
        // Clicks reach Nimbus only where Nimbus is.
        let pointer = controller.pointerPosition ?? NSEvent.mouseLocation
        let body = Self.bodyRect(feet: feet, size: controller.size, hold: controller.held ? .held : controller.body.hold)
        bubble.follow(body, on: panel.frame)
        controller.bubbleIsHovered = bubble.isHovered
        let cover = controller.held ? [] : controller.cover
        let passThrough = !controller.held && !Self.takesClick(at: pointer, body: body, cover: cover)
        if panel.ignoresMouseEvents != passThrough { panel.ignoresMouseEvents = passThrough }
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
        view.quality = controller.quality
        let frame = PetFrame(rig: controller.quality.pose(rig), blink: blink, look: look, shape: shape, size: controller.size, still: !controller.isLively,
                             feeling: controller.mind.feeling)
        view.breathe(frame.breathing)
        let entering = controller.entranceFrame
        guard gate.shouldDraw(frame, dt: dt, visible: true, surfaceChanged: view.wantsPicture || entering != nil || wasEntering) else { return }
        view.draw(time: time, reusing: gate.canReusePicture ? frame : nil) {
            stage.reshape(shape, look: look)
            stage.nimbus.apply(frame.rig, blink: blink, look: look, dt: time - appliedAt, time: time)
            if entering != nil || wasEntering { stage.entrance(entering) }
        }
        wasEntering = entering != nil
        appliedAt = time
    }

    /// The outline of what Nimbus sees, four times a second while switched on.
    private func outline(on panel: NSPanel, dt: Double) {
        guard model.data.pet.showsWhatItSees, let content = panel.contentView?.layer else {
            debug?.layer.removeFromSuperlayer(); debug = nil; cpuMark = nil
            return
        }
        let outline = debug ?? PetDebugLayer()
        debug = outline
        if outline.layer.superlayer !== content { content.addSublayer(outline.layer); outline.layer.frame = content.bounds; debugAge = 1 }
        debugAge += dt
        guard debugAge >= 0.25 else { return }
        debugAge = 0
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        let used = Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1_000_000
        let wall = CACurrentMediaTime()
        if let mark = cpuMark, wall > mark.wall { cpu = (used - mark.used) / (wall - mark.wall) * 100 }
        cpuMark = (wall, used)
        outline.show(world: controller.room, route: controller.route, hold: controller.body.hold, activity: controller.showing,
                     fps: Double(controller.frameRate), cpu: cpu, origin: panel.frame.origin)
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
        // The panel must also join full-screen Spaces so its display link can play the entrance there.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = true; panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false
        panel.canHide = false
        return panel
    }

    /// Nimbus's clock belongs to its window: taking the window off the screen would stop the clock, and then nothing
    /// could bring Nimbus back. So hiding hides only the view; the see-through window stays and lets every click through.
    static func show(_ visible: Bool, panel: NSPanel, view: NSView, outline: CALayer? = nil) {
        if view.isHidden == visible { view.isHidden = !visible }
        if !visible { outline?.removeFromSuperlayer(); panel.ignoresMouseEvents = true }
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
        workspace.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(appLaunched(_:)), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(appQuit(_:)), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(petPageOpened(_:)), name: PetScreen.petPageOpened, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(called(_:)), name: PetScreen.called, object: nil)
        workspace.addObserver(self, selector: #selector(spaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(frontChanged(_:)), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        frontChanged(nil)
    }

    @objc private func frontChanged(_ note: Notification?) {
        let app = note?.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication ?? NSWorkspace.shared.frontmostApplication
        let category = app?.bundleURL.flatMap { Bundle(url: $0) }?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String
        controller.activate(.classify(bundleID: app?.bundleIdentifier ?? "", category: category))
        if !controller.visible { hideOverlay() }
    }

    private func hideOverlay() {
        view?.isHidden = true
        bubble.hide()
        debug?.layer.removeFromSuperlayer()
        debug = nil; cpuMark = nil; debugAge = 0
        for panel in panels.values { panel.ignoresMouseEvents = true }
    }

    @objc private func locked() {
        controller.setLocked(true)
        model.nimbusIs(NimbusPresence())
        hideOverlay()
    }
    /// An app (one with a window and a Dock icon, not this one) opened or quit.
    @objc private func appLaunched(_ note: Notification) { if Self.isOtherApp(note) { controller.notice(.appLaunched) } }
    @objc private func appQuit(_ note: Notification) { if Self.isOtherApp(note) { controller.notice(.appQuit) } }
    private static func isOtherApp(_ note: Notification) -> Bool {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return false }
        return app.activationPolicy == .regular && app.processIdentifier != ProcessInfo.processInfo.processIdentifier
    }
    /// Vibe › Pet opened: Nimbus goes to have a look.
    static let petPageOpened = Notification.Name("MACWidgets.petPageOpened")
    @objc private func petPageOpened(_ note: Notification) { if let frame = (note.object as? NSValue)?.rectValue { controller.settingsOpened(at: frame) } }
    static let called = Notification.Name("MACWidgets.nimbusCalled")
    @objc private func called(_ note: Notification) { if let frame = (note.object as? NSValue)?.rectValue { controller.call(to: frame) } }
    /// Another desktop: Nimbus disappears at once (no old picture on the new desktop) and comes back with its Entrance.
    @objc private func spaceChanged() { controller.spaceChanged(); if controller.entranceFrame != nil { view?.isHidden = true } }
    @objc private func unlocked() { controller.setLocked(false) }
    @objc private func sleep() { link?.isPaused = true }
    @objc private func wake() { sleepGate.woke(); last = 0; link?.isPaused = false; controller.screensChanged(); controller.screensWoke() }
    /// The Mac is going to sleep: Nimbus curls up for a second, then drawing stops.
    @objc private func willSleep() {
        controller.curlUp(within: 1.0)
        // Stop drawing a second later, unless the Mac woke meanwhile (that clock stops during sleep).
        let token = sleepGate.willSleep()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self, self.sleepGate.shouldPause(token) else { return }
            self.link?.isPaused = true
        }
    }
    @objc private func screensChanged() {
        arrangePanels()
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
    fileprivate func released(dragged: Bool) {
        if dragged { controller.drop(); return }
        controller.poke()
        if model.data.pet.sounds && !model.data.pet.quietMode && controller.visible { PetChime.play() }
    }

    func menu() -> NSMenu {
        let menu = NSMenu()
        let hide = NSMenuItem(title: "Hide \(model.data.pet.name) for 1 hour", action: #selector(hideForAnHour), keyEquivalent: ""); hide.target = self
        let settings = NSMenuItem(title: "\(model.data.pet.name)’s settings…", action: #selector(showSettings), keyEquivalent: ""); settings.target = self
        // A checking tool, not a setting: it shows in place of "Nimbus’s settings…" while Option is held.
        let outline = NSMenuItem(title: "Show what \(model.data.pet.name) sees", action: #selector(toggleOutline), keyEquivalent: "")
        outline.target = self; outline.isAlternate = true; outline.keyEquivalentModifierMask = .option
        outline.state = model.data.pet.showsWhatItSees ? .on : .off
        menu.items = [hide, settings, outline]
        return menu
    }
    @objc private func toggleOutline() { model.update { $0.pet.showsWhatItSees.toggle() } }
    @objc private func hideForAnHour() { model.hidePet(for: 3600) }
    @objc private func showSettings() { openPetPage() }
}

/// A pause planned for when the Mac sleeps holds only if no wake came in between.
struct PetSleepGate {
    private var current = 0, awake = true
    mutating func willSleep() -> Int { current += 1; awake = false; return current }
    mutating func woke() { current += 1; awake = true }
    func shouldPause(_ token: Int) -> Bool { token == current && !awake }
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
