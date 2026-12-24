import AppKit
import IOKit.ps
import MACWidgetsCore

/// What Nimbus can notice about the Mac without any permission: no titles, no keys, only positions and times.
struct PetSenses {
    var awaySeconds: () -> Double
    var battery: () -> (level: Double?, charging: Bool)
    var pointer: () -> CGPoint
    /// The desktop: Displays, Windows and Widgets, front first. Positions only.
    var scan: () -> DesktopScan
    /// Check the Dock and display bounds without asking WindowServer for every window.
    var displays: (() -> [DesktopScan.Display])?
    /// One Window's frame, while it is on screen; nil when it is gone or hidden.
    var window: (Int) -> CGRect?
    /// Without a drag signal the support needs a position check every tick.
    var dragging: (() -> Bool)?
    /// Whether a Window still exists (shown, or minimized): tells a minimized Window from a closed one.
    var exists: (Int) -> Bool
    var reduceMotion: () -> Bool
    /// Where the Dock's icons are; empty unless the Accessibility switch is on and allowed.
    var dockIcons: () -> [CGRect]
    var secondsSinceKey: () -> Double
    var keyCount: () -> UInt32?
    var requestCaret: @MainActor (@escaping @MainActor (CGRect?) -> Void) -> Void
    var uptime: (() -> Double)?
    /// Low Power Mode is on, or the Mac is hot; the Mac shows dark mode.
    var lowPower: () -> Bool
    var thermal: () -> Int
    var dark: () -> Bool

    init(awaySeconds: @escaping () -> Double = { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: UInt32.max)!) },
         battery: @escaping () -> (level: Double?, charging: Bool) = PetSenses.readBattery,
         pointer: @escaping () -> CGPoint = { NSEvent.mouseLocation },
         scan: (() -> DesktopScan)? = nil,
         window: @escaping (Int) -> CGRect? = PetSenses.readWindow,
         exists: @escaping (Int) -> Bool = PetSenses.readExists,
         reduceMotion: @escaping () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
         dockIcons: @escaping () -> [CGRect] = { [] },
         secondsSinceKey: @escaping () -> Double = { .infinity },
         keyCount: @escaping () -> UInt32? = { nil },
         requestCaret: @escaping @MainActor (@escaping @MainActor (CGRect?) -> Void) -> Void = { $0(nil) },
         uptime: (() -> Double)? = nil,
         lowPower: @escaping () -> Bool = { ProcessInfo.processInfo.isLowPowerModeEnabled },
         thermal: @escaping () -> Int = { ProcessInfo.processInfo.thermalState.rawValue },
         dark: @escaping () -> Bool = { UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" }) {   // The Mac's, not the app's own choice.
        self.awaySeconds = awaySeconds; self.battery = battery; self.pointer = pointer; self.scan = scan ?? PetSenses.readScan
        if scan == nil {
            displays = PetSenses.readDisplays
            dragging = { NSEvent.pressedMouseButtons & 1 != 0 }
        }
        self.window = window; self.exists = exists
        self.reduceMotion = reduceMotion; self.dockIcons = dockIcons; self.lowPower = lowPower; self.thermal = thermal; self.dark = dark
        self.secondsSinceKey = secondsSinceKey
        self.keyCount = keyCount
        self.requestCaret = requestCaret; self.uptime = uptime
    }

    /// For checks: a plain list of window frames (front first) on one screen; a Window's id is its place in the list.
    init(awaySeconds: @escaping () -> Double, battery: @escaping () -> (level: Double?, charging: Bool), pointer: @escaping () -> CGPoint,
         windows: @escaping () -> [CGRect], screen: @escaping () -> CGRect?, reduceMotion: @escaping () -> Bool) {
        self.init(awaySeconds: awaySeconds, battery: battery, pointer: pointer, scan: {
            let room = screen() ?? .zero
            let list = windows().enumerated().map { DesktopScan.Window(id: $0.offset, frame: $0.element, kind: .app, order: $0.offset, onScreen: true) }
            return DesktopScan(displays: [DesktopScan.Display(id: 0, frame: room, visible: room, notch: nil)], windows: list)
        }, window: { id in
            let list = windows()
            return list.indices.contains(id) ? list[id] : nil
        }, exists: { id in windows().indices.contains(id) }, reduceMotion: reduceMotion)
        displays = {
            let room = screen() ?? .zero
            return [DesktopScan.Display(id: 0, frame: room, visible: room, notch: nil)]
        }
    }

    static func readDisplays() -> [DesktopScan.Display] {
        NSScreen.screens.map { screen -> DesktopScan.Display in
            let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
            var notch: CGRect?
            if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea, right.minX > left.maxX {
                notch = CGRect(x: left.maxX, y: left.minY, width: right.minX - left.maxX, height: left.height)
            }
            return DesktopScan.Display(id: id, frame: screen.frame, visible: screen.visibleFrame, notch: notch)
        }
    }

    /// The desktop as macOS shows it now: on-screen windows only, so the list stays short.
    static func readScan() -> DesktopScan {
        let displays = readDisplays()
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        func pid(_ bundle: String) -> pid_t? { NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first?.processIdentifier }
        return DesktopScan.read(info, displays: displays, own: ProcessInfo.processInfo.processIdentifier,
                                widgetHost: pid("com.apple.notificationcenterui"), ignored: Set([pid("com.apple.WindowManager")].compactMap { $0 }),
                                running: [])
    }

    /// Whether a Window still exists, shown or not.
    static func readExists(_ id: Int) -> Bool {
        var value = UnsafeRawPointer(bitPattern: UInt(id))
        guard let array = CFArrayCreate(nil, &value, 1, nil) else { return false }
        return !((CGWindowListCreateDescriptionFromArray(array) as? [[String: Any]]) ?? []).isEmpty
    }

    /// One Window's frame in AppKit coordinates, read on its own: cheap enough for every frame.
    static func readWindow(_ id: Int) -> CGRect? {
        var value = UnsafeRawPointer(bitPattern: UInt(id))
        guard let array = CFArrayCreate(nil, &value, 1, nil),
              let info = (CGWindowListCreateDescriptionFromArray(array) as? [[String: Any]])?.first,
              info[kCGWindowIsOnscreen as String] as? Bool == true,
              let bounds = info[kCGWindowBounds as String] as? NSDictionary, let rect = CGRect(dictionaryRepresentation: bounds) else { return nil }
        let height = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }

    static func readBattery() -> (level: Double?, charging: Bool) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return (nil, false) }
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  let now = d[kIOPSCurrentCapacityKey] as? Double, let max = d[kIOPSMaxCapacityKey] as? Double, max > 0 else { continue }
            return (now / max, (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue)
        }
        return (nil, false)
    }
}

/// Nimbus on the screen: reads the situation once a second, keeps the world of windows up to date, and moves body and rig.
/// The drawing happens elsewhere (`onFrame`); everything here can run without a window.
@MainActor final class PetController {
    private let model: AppModel
    private let senses: PetSenses
    private let clock: () -> Date
    private let read: (Date, Double, Double?, Bool) -> PetSignals
    /// Tests move their clock with this.
    var advanceClock: ((Double) -> Void)?
    /// Draws a frame: rig, blink, look, shape, the seconds since the last frame.
    var onFrame: ((PetRig, Double, PetLook, PetShape, Double) -> Void)?

    var body: PetBody
    private(set) var plan = PetPlan(activity: .sit, seconds: 2, direction: 1, speed: 1)
    private(set) var recent: [PetActivity] = []
    private(set) var frameRate = 12.0
    private(set) var quality = PetQuality.Level.full
    private(set) var look = PetLook.pearl, shape = PetShape.cloud
    private(set) var held = false
    private(set) var locked = false
    private(set) var visible = true
    /// The Display Nimbus is on.
    var display: UInt32 { world.display }
    /// The Room as Nimbus sees it, and the Route it is on: for "Show what Nimbus sees".
    var room: PetWorld { world }
    var route: [CGPoint] { trip?.points(from: body.position) ?? [] }

    /// The desktop as far as the owner lets Nimbus use it: without Windows or Widgets when those are switched off.
    static func used(_ scan: DesktopScan, by settings: PetSettings) -> DesktopScan {
        var used = scan
        used.windows = scan.windows.filter { ($0.kind == .app && settings.usesWindows) || ($0.kind == .widget && settings.usesWidgets) }
        return used
    }

    /// A Route Nimbus may take: no climbing when climbing is switched off.
    private func allowed(_ moves: [PetMove]) -> Bool {
        model.data.pet.climbs || !moves.contains { if case .climb = $0 { true } else { false } }
    }

    private var brain: PetBrain
    /// Nimbus's Moods and Personality.
    private(set) var mind = PetMind(personality: .curious)
    private var random: SeededRandom
    private var motion = PetMotion(rig: PetRig())
    private var blinker = Blinker()
    private var world: PetWorld
    private var signals: PetSignals?
    private var sinceDisplayCheck = 0.0
    private var time = 0.0, planAge = 0.0, sinceRead = 0.0, sinceWorld = 0.0, hover = 0.0, busyFor = 0.0
    private var waiting: [PetEvent] = []
    private var rhythm = TypingRhythm()
    private var contextTime = 0.0, pollAt = 0.1, stretchAt = 2400.0
    private enum ReactionSource { case app, typing, pointer }
    private var reaction: ReactionSource?
    private var contextPlan: Bool { reaction != nil }
    private var freeChoice = true
    private var activeApp = AppKind.other
    private var front: AppKind { model.data.pet.followsApps ? activeApp : .other }
    private var wasFollowingTyping = false
    private var wasQuiet = false
    private var appReactionUntil = 0.0
    private var reactingToApp: Bool { reaction == .app }
    private var approachAfter = 0.0, playAfter = 0.0, playUntil = 0.0
    private var closePasses: [Double] = []
    private var insidePass = false
    private var caretPoint: CGPoint?, readCaretAt = 0.0
    private var readingCaret = false, caretGeneration = 0
    private var trail: [(point: CGPoint, time: Double)] = [], dragTrail: [(point: CGPoint, time: Double)] = []
    /// Where the owner last put Nimbus down; forgotten once it walks away on its own.
    private(set) var putDownAt: CGPoint?
    /// Arrived in the air on its own (its Window is not on this desktop): it lets go once the Entrance ends.
    private var comeDownAfterArrival = false
    private var followUps: [PetPlan] = []
    private var grab = CGPoint.zero

    var size: CGFloat { model.data.pet.size.points }

    init(model: AppModel, senses: PetSenses = PetSenses(), read: @escaping (Date, Double, Double?, Bool) -> PetSignals,
         clock: @escaping () -> Date = { .now }, seed: UInt64 = UInt64.random(in: 1...UInt64.max)) {
        self.model = model; self.senses = senses; self.read = read; self.clock = clock
        contextTime = senses.uptime?() ?? 0
        pollAt = contextTime + 0.1
        brain = PetBrain(seed: seed); random = SeededRandom(seed: seed &+ 1)
        let scan = senses.scan()
        icons = model.data.pet.privacyMode ? [] : senses.dockIcons(); iconsFloor = scan.displays.first?.visible.minY ?? .nan; iconsReadAt = 0
        world = scan.displays.isEmpty ? PetWorld(screen: CGRect(x: 0, y: 0, width: 1440, height: 900), windows: [])
                                      : PetWorld(scan: Self.used(scan, by: model.data.pet), display: scan.displays[0].id, dockIcons: icons)
        lastScan = scan
        let screen = world.screen
        body = PetBody(position: CGPoint(x: screen.midX + Double.random(in: -200...200, using: &random), y: screen.minY + screen.height * 0.3))
    }

    // MARK: The loop

    func tick(dt: Double) {
        time += dt; planAge += dt; advanceClock?(dt)
        // Animation steps are capped. Input timing and cooldowns use real elapsed seconds.
        contextTime = senses.uptime?() ?? time
        updateVisibility()
        if model.cheers != cheers {
            cheers = model.cheers
            celebrate()
        }
        let preferences = model.data.pet
        mind.personality = preferences.personality
        applyPreferences(preferences)
        mind.drift(dt: dt, hour: signals?.hour ?? 12)
        guard visible else {
            // Keep the break reminder clock running, without scanning the desktop or animating.
            sinceRead += dt
            if sinceRead >= 1 { sinceRead = 0; readSignals() }
            sinceWorld = 2
            frameRate = 0
            isLively = false
            onFrame?(motion.rig, 1, look, shape, dt)
            return
        }
        // News that came while falling is told once Nimbus stands again.
        if !waiting.isEmpty && body.support != nil && !held {
            let news = waiting; waiting = []
            tell(news)
        }
        // Follow dragged and moving windows every frame.
        rideSupportWindow(dt)
        loseSupport(dt)
        // Walked away from where the owner put it: no longer "put there".
        if let spot = putDownAt, !held, abs(body.position.x - spot.x) > size * 0.5 || body.position.y < spot.y - size * 0.5 { putDownAt = nil }
        if var a = arriving { a.age += dt; arriving = a.age >= a.duration ? nil : a }
        if arriving == nil && comeDownAfterArrival { comeDownAfterArrival = false; body.letGo() }
        sinceWorld += dt
        // Off the Display it was on (carried, flung, placed): the new Display's Room at once, not at the next look.
        let room = lastScan.displays.first { $0.id == world.display }?.frame
        sinceDisplayCheck += dt
        if sinceWorld >= 2 || (room.map { !belongs(body.position, to: $0) } ?? false) {
            refreshWorld()
        } else if sinceDisplayCheck >= 0.5 {
            sinceDisplayCheck = 0
            let resting = !held && trip == nil && body.velocity == .zero &&
                (body.pinned != nil || body.support?.kind == .floor || body.support?.kind == .dock)
            if !resting || senses.displays?() != lastScan.displays { refreshWorld() }
        }
        sinceRead += dt
        if sinceRead >= 1 { sinceRead = 0; readSignals() }
        if freeChoice, canReact, appReactionUntil > contextTime { respondToApp() }
        senseTyping()
        sensePointer(dt)
        waitForAnswer()
        if !held, var current = trip {
            // Reduce Motion, saving energy and the Minimal character: the plain climb.
            let isPlain = senses.reduceMotion() || quality == .saving || preferences.personality == .minimal
            body.climbFeeling = isPlain ? nil : mind.feeling
            showing = current.step(&body, world: world, size: size, dt: dt, random: &random, gravity: preferences.fallAcceleration)
            if plan.activity == .slideRoundEdge { showing = .slideRoundEdge }
            trip = current
            if current.finished || current.failed {
                trip = nil
                // Going somewhere ends at the arrival; resting, hopping or hiding starts there.
                if current.failed || [.explore, .run, .slideRoundEdge, .dockSkate].contains(plan.activity) { nextPlan() } else { planAge = 0; arrived() }
            }
        } else if !held {
            let wasFlying = body.support == nil && !body.floating
            drive()
            crossDisplays()
            // Swinging under the Ceiling: a little to and fro by the hands.
            if plan.activity == .swing, body.hold == .upsideDown { body.traverse(sin(planAge * 2.2) >= 0 ? 1 : -1) }
            body.step(dt, world: world, gravity: preferences.fallAcceleration, size: size)
            if Self.ceilingPlay.contains(plan.activity), body.hold == .falling {
                plan = PetPlan(activity: .dropFromCeiling, seconds: 8, direction: plan.direction, speed: 1); planAge = 0
                body.fallCap = size * 6
            }
            if wasFlying && body.support != nil {
                if plan.activity == .thrown { nextPlan() }
                else if [.dropFromCeiling, .slideDown].contains(plan.activity) { start(PetPlan(activity: .landPuff, seconds: 0.8, direction: plan.direction, speed: 1)) }
            }
        }
        // Keeping still, for the long stretch after ten minutes.
        stillFor = body.velocity == .zero && trip == nil && body.support != nil && !held ? stillFor + dt : 0
        // A trip runs to its end; a plan otherwise ends on time.
        if planAge >= plan.seconds && !held && trip == nil { nextPlan() }
        if trip == nil { showing = plan.activity }
        let s = signals ?? quiet
        look = model.data.pet.look ?? PetLook.automatic(s, action: showing)
        shape = model.data.pet.shape ?? PetShape.automatic(s)
        var target = wallPose ?? PetRig.target(for: showing, phase: planAge, signals: s)
        target.upsideDown = body.hold == .upsideDown ? 1 : 0
        if var shake = wobble {
            shake.age += dt
            let fade = exp(-shake.age * 4)
            target.tilt += shake.amount * 0.3 * sin(shake.age * 22) * fade
            target.squash += shake.amount * 0.08 * sin(shake.age * 22 + 1) * fade
            wobble = shake.age < 1.5 ? shake : nil
        }
        lookAtPointer(&target)
        target.express(mind.feeling)
        target.scaleExpression(preferences.intensity)
        motion.reduceMotion = senses.reduceMotion()
        motion.step(toward: target, spring: [.hop, .party, .cheer, .surprised].contains(showing) ? .snappy : .gentle, dt: dt)
        blinker.pace = mind.feeling.blinkPace
        let blink = blinker.step(dt: dt, random: &random)
        let moving = (body.support == nil && body.pinned == nil) || body.velocity != .zero || held
        isLively = moving || trip != nil || arriving != nil || !showing.isStill
        // Travel and entrances use the display clock. In-place gestures only need the picture rate.
        let travel = moving || trip != nil || arriving != nil || showing.moves || wobble != nil
        frameRate = !visible ? 0 : !isLively ? 12 : travel ? 60 : PetDrawGate.mostPerSecond
        // Saving energy (Low Power Mode, heat, a low battery): at most 30 frames a second.
        quality = preferences.batterySaving ? .saving : (signals?.quality ?? .full)
        frameRate = min(frameRate, quality.frameLimit)
        // How lively the last ten minutes were (on Nimbus's own clock).
        if isLively && visible { lively.spend(dt, at: Date(timeIntervalSince1970: time)) }
        onFrame?(motion.rig, blink, look, shape, dt)
    }

    /// `free`: as if Nimbus chose it itself (not a reaction).
    func force(_ action: PetActivity, seconds: Double, free: Bool = false) { start(PetPlan(activity: action, seconds: seconds, direction: 1, speed: 1), free: free) }

    /// A display came or went, or changed size.
    func screensChanged() {
        updateVisibility()
        guard visible else { return }
        let before = Set(lastScan.displays.map(\.id)), wasOn = world.display
        refreshWorld()
        let after = Set(lastScan.displays.map(\.id))
        if !after.isSubset(of: before) { tell([.displayAdded]) }
        if !before.isSubset(of: after) {
            tell([.displayRemoved])
            // Its own Display went: it rolls in on the one it is on now.
            if !after.contains(wasOn) && !held && !senses.reduceMotion() && !model.data.pet.quietMode {
                arriving = (.entrance(.rollingBall), 0, PetEntrance.rollingBall.duration); lastEntrance = .rollingBall
            }
        }
        let screen = world.screen
        if !screen.insetBy(dx: -1, dy: -1).contains(body.position) {
            body.position.y = min(max(body.position.y, screen.minY), screen.maxY - size)
            body.support = nil
        }
    }

    /// The screen locked or unlocked.
    func setLocked(_ value: Bool) {
        let was = locked
        if value && !was {
            remember()                     // At once: the session may become unreachable any moment.
            lockedAt = clock()
            arriving = nil                 // An Entrance cut short: it wakes in its own body.
        }
        locked = value
        updateVisibility()
        if !value && was { wakeUp() }
    }

    // MARK: Picking Nimbus up

    func pickUp(at point: CGPoint) {
        held = true; trip = nil; body.letGo(); body.floating = false; body.velocity = .zero
        comeDownAfterArrival = false
        grab = CGPoint(x: point.x - body.position.x, y: point.y - body.position.y)
        dragTrail = [(point, time)]
        start(PetPlan(activity: .held, seconds: .infinity, direction: plan.direction, speed: 1))
    }

    func drag(to point: CGPoint) {
        body.position = CGPoint(x: point.x - grab.x, y: point.y - grab.y)
        dragTrail.append((point, time)); dragTrail = dragTrail.filter { time - $0.time <= 0.1 }
    }

    func drop() {
        held = false
        // Held still before letting go: no throw.
        dragTrail = dragTrail.filter { time - $0.time <= 0.1 }
        body.velocity = .zero
        if let first = dragTrail.first, let last = dragTrail.last, last.time > first.time {
            let t = last.time - first.time
            body.velocity = CGPoint(x: max(-3000, min(3000, (last.point.x - first.point.x) / t)), y: max(-3000, min(3000, (last.point.y - first.point.y) / t)))
        }
        // Put down gently (no throw): on the edge just below, or right here in the air.
        if hypot(body.velocity.x, body.velocity.y) < Self.gentle {
            body.velocity = .zero
            defer { putDownAt = body.position }
            if let edge = world.surfaces.first(where: { $0.holds(body.position.x) && body.position.y >= $0.y - 2 && body.position.y - $0.y <= size * 0.5 }) {
                body.position.y = edge.y
                body.support = edge
                start(PetPlan(activity: .landPuff, seconds: 0.6, direction: plan.direction, speed: 1))
            } else {
                body.hover(at: body.position)
                start(PetPlan(activity: .float, seconds: 4, direction: plan.direction, speed: 1))
            }
            return
        }
        start(PetPlan(activity: .thrown, seconds: 6, direction: body.velocity.x >= 0 ? 1 : -1, speed: 1))
    }
    /// Let go slower than this, Nimbus is put down, not thrown (points a second).
    static let gentle: CGFloat = 400

    /// A click makes Nimbus tumble in place, or smile quietly with Reduce Motion.
    func poke() {
        guard visible, !held else { return }
        start(PetPlan(activity: quietContext ? .petted : .fallBackPlayfully, seconds: 1.2, direction: plan.direction, speed: 1))
    }

    /// The celebrations of the model that Nimbus has seen.
    private var cheers = 0

    /// A little hop for something big (D-038). With Reduce Motion, or while somebody focuses, the words are enough.
    private func celebrate() {
        // The reading of the last second would still say so when a session has just ended.
        if signals?.isFocusing == true { sinceRead = 0; readSignals() }
        let focuses = model.data.pet.quietFocus && signals?.isFocusing == true
        guard visible, !held, !model.data.pet.quietMode, !focuses, !sleepsNow, !isAsleep, !senses.reduceMotion(), front != .presentation else { return }
        let isMinimal = model.data.pet.personality == .minimal
        start(PetPlan(activity: isMinimal ? .wave : .hop, seconds: isMinimal ? 1.5 : 1.2, direction: plan.direction, speed: 1))
    }

    var isAsleep: Bool { [.sleep, .nap, .dream].contains(showing) }
    /// Its hours of sleep, in which it only wakes for a moment. With somebody who focuses at night it reads instead.
    private var sleepsNow: Bool { signals?.sleepsNow == true && !(signals?.isFocusing == true && model.data.pet.quietFocus) }

    /// The pointer is on what Nimbus says.
    var bubbleIsHovered = false
    /// Somebody may be about to click in the bubble, which follows Nimbus.
    private var isAwaited: Bool { model.noticePlace == .nimbus && (bubbleIsHovered || model.notice?.canUndo == true) }

    /// Stands still where it is. In the air or on a wall it first comes to an end there.
    private func waitForAnswer() {
        guard isAwaited, !held, arriving == nil, body.support != nil, body.hold == .standing, trip != nil || !plan.activity.isStill else { return }
        followUps.removeAll()
        quietIdle()
    }

    /// Hidden, asleep, in Quiet mode or over a presentation, somebody else has to tell the news (D-035).
    var presence: NimbusPresence {
        NimbusPresence(speaks: visible && !isAsleep && !sleepsNow && !model.data.pet.quietMode && front != .presentation, isAsleep: isAsleep, feeling: mind.feeling)
    }

    /// "Call Nimbus" on its page: it wakes, comes to the window if it can, and waves.
    func call(to window: CGRect) {
        guard visible, !held else { return }
        let wave = PetPlan(activity: .wave, seconds: 1.5, direction: plan.direction, speed: 1)
        start(wave)
        settingsOpened(at: window)
        if trip != nil { followUps = [wave] }
    }

    // MARK: Inside

    private var quiet: PetSignals {
        PetSignals(habitsDone: 0, habitsTotal: 0, goalsReached: 0, commitsToday: 0, songPlaying: false, focus: .idle, paused: false, focusLeft: nil,
                   feeling: nil, weather: .clear, temperature: nil, hour: 12, snowTheme: false, awaySeconds: 0, battery: nil, charging: false)
    }

    private func readSignals() {
        let battery = senses.battery(), away = senses.awaySeconds()
        var new = read(clock(), away, battery.level, battery.charging)
        new.macFocus = macFocus
        new.nightSleep = model.data.pet.sleepsAtNight
        new.sleepSchedule = model.data.pet.sleepSchedule
        new.thermal = senses.thermal()
        new.lowPower = senses.lowPower(); new.dark = senses.dark()
        // Working without a five-minute break: with the switch on, a stretch every ninety minutes.
        let now = clock(), elapsed = lastRead.map { max(0, now.timeIntervalSince($0)) } ?? 0
        lastRead = now
        workFor = away < 300 ? workFor + elapsed : 0
        if workFor >= Self.longWork {
            workFor = 0
            if model.data.pet.breakReminder { pendingWork = true }
        }
        busyFor = away < 3 ? busyFor + 1 : 0
        if let old = signals {
            let events = PetSignals.events(from: old, to: new)
            if (body.support == nil && !body.floating) || held { waiting += events } else { tell(events) }
        }
        signals = new
        if pendingWork && visible { pendingWork = false; tell([.longWork]) }
        // Pausing the round puts the book away at once. (The night switch acts through the bedtime and morning news.)
        if [.read, .glance].contains(plan.activity) && !new.isFocusing { nextPlan() }
    }

    /// macOS reports a Space change after the switch. Nimbus enters at its current spot, including in full screen.
    /// Reduce Motion uses a fade. When carried, Nimbus simply comes along.
    func spaceChanged() {
        updateVisibility()
        guard visible, !held else { return }
        let spot = body.position, hovering = body.pinned != nil
        let put = putDownAt.map { abs($0.x - spot.x) <= 1 && abs($0.y - spot.y) <= 1 } ?? false
        refreshWorld()
        trip = nil; losing = nil; wobble = nil
        body.velocity = .zero
        if hovering || (body.support == nil && put) {
            // Put here by the owner (in the air, or on a Window not on this desktop): it stays, hovering.
            body.hover(at: spot)
        } else if body.support == nil {
            // What it stood on is not on this desktop: it holds still here through the Entrance, then comes down.
            body.hover(at: spot)
            comeDownAfterArrival = true
        }
        if senses.reduceMotion() || model.data.pet.quietMode {
            arriving = (.fade, 0, PetEntranceFrame.fadeDuration)
        } else {
            let kind = model.data.pet.entrance ?? PetEntrance.pick(previous: lastEntrance, random: &random)
            lastEntrance = kind
            arriving = (.entrance(kind), 0, kind.duration)
        }
        let still = body.pinned != nil ? PetActivity.float : .lookAround
        start(PetPlan(activity: still, seconds: (arriving?.duration ?? 1) + 0.6, direction: plan.direction, speed: 1))
    }
    private(set) var lastEntrance: PetEntrance?
    private enum Arrival { case entrance(PetEntrance), fade, wake }
    private var arriving: (kind: Arrival, age: Double, duration: Double)?
    /// The Entrance (or the waking dot) now playing, if any.
    var entranceFrame: PetEntranceFrame? {
        arriving.map { a in
            let t = a.age / a.duration
            switch a.kind {
            case .entrance(let kind): return kind.frame(at: t)
            case .fade: return .fade(at: t)
            case .wake: return .wake(at: t)
            }
        }
    }

    // MARK: Lock, sleep and wake

    /// When the Mac last locked.
    private var lockedAt: Date?
    /// When the Mac began to sleep (without a lock it is the only sign of time away).
    private var sleptAt: Date?

    /// The screens woke. After a sleep it wakes where it curled up; after only the display slept, where it is.
    /// With the Mac locked, the unlock wakes it instead.
    func screensWoke() {
        guard !locked else { return }
        wakeUp(restoring: sleptAt != nil)
    }

    /// The Mac is about to sleep: curl up under the blanket, at most `within` seconds.
    func curlUp(within: Double) {
        sleptAt = sleptAt ?? clock()
        remember()
        guard visible, !held else { return }
        trip = nil; body.velocity.x = 0
        start(PetPlan(activity: .curlUp, seconds: within + 0.5, direction: plan.direction, speed: 1))
    }

    /// What to keep when the Mac locks: where Nimbus is and how.
    private func remember() {
        let hold: PetMemory.Hold = body.pinned != nil ? .hovering : body.hold == .upsideDown ? .upsideDown : .standing
        let memory = PetMemory(display: world.display, spot: body.position, hold: hold, mood: nil)
        model.keepPetMemory(memory)
    }

    /// Back after an unlock or a sleep: a dot where Nimbus was breathes and grows into it; it stretches, looks round,
    /// and waves, but only after half an hour or more away (otherwise a happy hop).
    func wakeUp(restoring: Bool = true) {
        guard !held else { return }
        // Away since the earlier of the lock and the sleep.
        let since = [lockedAt, sleptAt].compactMap { $0 }.min()
        let away = since.map { clock().timeIntervalSince($0) } ?? 0
        lockedAt = nil; sleptAt = nil
        updateVisibility()
        guard visible else { return }
        refreshWorld()
        trip = nil; losing = nil; wobble = nil
        if restoring || body.support == nil { body.letGo() }
        body.velocity = .zero
        let floor = world.surfaces[0]
        if restoring, let memory = model.petMemory, memory.display == world.display {
            if memory.hold == .hovering {
                body.hover(at: memory.spot)
            } else if memory.hold == .upsideDown, let ceiling = world.ceilings.first(where: { $0.holds(memory.spot.x) }) {
                body.position = memory.spot; body.hang(from: ceiling)
            } else if let ledge = world.surfaces.first(where: { abs($0.y - memory.spot.y) < 2 && $0.holds(memory.spot.x) }) {
                body.position = memory.spot; body.support = ledge
            } else {
                body.position = CGPoint(x: min(max(memory.spot.x, floor.minX + size / 2), floor.maxX - size / 2), y: floor.y); body.support = floor
            }
        } else if !restoring, body.support != nil || body.pinned != nil {
            // Only the screens slept: it wakes where it is.
        } else {
            body.position = CGPoint(x: min(max(body.position.x, floor.minX + size / 2), floor.maxX - size / 2), y: floor.y); body.support = floor
        }
        let reduce = senses.reduceMotion() || model.data.pet.quietMode
        arriving = reduce ? (.fade, 0, PetEntranceFrame.fadeDuration) : (.wake, 0, PetEntranceFrame.wakeDuration)
        start(PetPlan(activity: .sleep, seconds: arriving?.duration ?? 1, direction: plan.direction, speed: 1))
        followUps = [PetPlan(activity: .stretch, seconds: 2, direction: plan.direction, speed: 1),
                     PetPlan(activity: .lookAround, seconds: 2, direction: plan.direction, speed: 1),
                     away >= Self.longAway ? PetPlan(activity: .wave, seconds: 1.5, direction: plan.direction, speed: 1)
                                           : PetPlan(activity: .hop, seconds: 1, direction: plan.direction, speed: 1)]
    }
    /// Away this long or more, Nimbus waves when the owner is back.
    static let longAway: Double = 30 * 60

    /// The app has started: Nimbus wakes from the dot, and a new version gets a small celebration, once.
    func startUp(version: String) {
        wakeUp()
        if let seen = model.data.pet.seenVersion, seen != version {
            followUps.append(PetPlan(activity: .cheer, seconds: 2, direction: plan.direction, speed: 1))
        }
        model.update { $0.pet.seenVersion = version }
    }

    /// Something the Mac did (an app opened or quit, …): Nimbus reacts.
    func notice(_ event: PetEvent) {
        if !model.data.pet.followsApps && (event == .appLaunched || event == .appQuit) { return }
        tell([event])
    }

    /// Its settings window opened: Nimbus walks over below it and looks up at it.
    func settingsOpened(at window: CGRect) {
        guard model.data.pet.followsApps, model.data.pet.movement > 0 else { return }
        guard !held, let ledge = body.support, body.hold == .standing else { return }
        let sides = [window.minX - size * 0.6, window.maxX + size * 0.6].map { min(max($0, ledge.minX), ledge.maxX) }
        guard let x = sides.min(by: { abs($0 - body.position.x) < abs($1 - body.position.x) }) else { return }
        plan = PetPlan(activity: .explore, seconds: 30, direction: x > body.position.x ? 1 : -1, speed: 1); planAge = 0
        trip = PetTrip([.walk(toX: x)])
        followUps = [PetPlan(activity: .lookUp, seconds: 3, direction: plan.direction, speed: 1)]
    }

    /// macOS Focus turned on or off: the book comes out, or goes away, at once.
    private(set) var macFocus = false
    func setMacFocus(_ on: Bool) {
        guard on != macFocus else { return }
        macFocus = on
        signals?.macFocus = on
        let reading = [PetActivity.read, .glance].contains(plan.activity)
        if on && model.data.pet.quietFocus && !reading { nextPlan() }
        if !on && reading && !(signals?.isFocusing ?? false) { nextPlan() }
    }

    /// The most important news shows now; up to two more follow instead of wiping it out.
    private func tell(_ events: [PetEvent]) {
        let focusing = signals?.isFocusing ?? false
        for event in events { mind.nudge(event) }
        guard front != .presentation, !model.data.pet.quietMode else { return }
        let allowed = events.filter { !$0.isOnlyFelt }.filter { !front.quiet || PetPriority.of($0) >= .system || $0 == .focusStarted || $0 == .bedtime }
        let plans = allowed.compactMap { brain.react(to: $0, quietFocus: model.data.pet.quietFocus, focusing: focusing, personality: mind.personality) }
        guard let first = plans.first else { return }
        start(first)
        followUps = Array(plans.dropFirst().prefix(2))
    }

    /// Forget the previous app's props on every switch, including a switch to an unknown app.
    func activate(_ kind: AppKind) {
        activeApp = kind
        sinceWorld = 2
        invalidateCaret()
        updateVisibility()
        guard visible else { return }
        appReactionUntil = PetBrain.reaction(to: front) != nil ? contextTime + 8 : 0
        if !held && arriving == nil && (reactingToApp || (front.quiet && (freeChoice || contextPlan))) {
            quietIdle()
        }
    }

    private func quietIdle() {
        let action: PetActivity
        switch body.hold {
        case .upsideDown: action = .ceilingHang
        case .hanging: action = .hang
        case .clinging: body.climb(0); action = .wallCling
        default: action = .attentiveWatch
        }
        start(PetPlan(activity: action, seconds: 3, direction: plan.direction, speed: 1), free: true)
    }

    /// Drop stale input and props as soon as an owner turns off their source.
    private func applyPreferences(_ settings: PetSettings) {
        if !settings.followsTyping && wasFollowingTyping { resetTyping() }
        wasFollowingTyping = settings.followsTyping
        if !settings.followsApps { appReactionUntil = 0 }
        defer { wasQuiet = settings.quietMode }
        guard !held, visible, arriving == nil else { return }
        if settings.quietMode {
            if !wasQuiet || trip != nil || (!plan.activity.isStill && body.hold == .standing) {
                followUps.removeAll()
                quietIdle()
            }
            return
        }
        switch reaction {
        case .app where !settings.followsApps, .typing where !settings.followsTyping, .pointer where !settings.followsPointer:
            quietIdle()
        default: break
        }
    }

    private func resetTyping() {
        rhythm = TypingRhythm()
        stretchAt = 2400
        invalidateCaret()
    }

    private func updateVisibility() {
        let shown = (activeApp != .presentation || model.data.pet.visibility == .always) && model.data.pet.isShown(at: clock(), locked: locked)
        guard shown != visible else { return }
        visible = shown
        if !visible {
            sinceWorld = 2
            resetTyping()
            trail.removeAll(); closePasses.removeAll(); hover = 0; insidePass = false
            appReactionUntil = 0
            if contextPlan && !held { quietIdle() }
        } else {
            pollAt = contextTime + 0.1
        }
    }

    private func respondToApp() {
        appReactionUntil = 0
        guard let action = PetBrain.reaction(to: front) else { return }
        let pose = quietContext && !action.isStill ? PetActivity.attentiveWatch : action
        start(PetPlan(activity: pose, seconds: 7, direction: plan.direction, speed: 1), free: true, source: .app)
    }

    private var canReact: Bool {
        visible && !locked && !held && arriving == nil && trip == nil && followUps.isEmpty &&
        (body.pinned != nil || (body.support != nil && (body.hold == .standing || (rhythm.isTyping && canStandToType)))) &&
        signals?.sleepsNow != true && !(signals?.isFocusing == true && model.data.pet.quietFocus)
    }

    private var canStandToType: Bool {
        switch body.hold {
        case .edgeSitting, .lying: true
        default: false
        }
    }

    private var quietContext: Bool {
        model.data.pet.quietMode || front.quiet || model.data.pet.personality == .minimal || senses.reduceMotion() ||
        (model.data.pet.calm && livelyShare >= PetBrain.livelyBudget)
    }

    private func senseTyping() {
        guard model.data.pet.followsTyping, visible, contextTime >= pollAt - 1e-8 else { return }
        pollAt = contextTime - pollAt >= 0.1 ? contextTime + 0.1 : pollAt + 0.1
        let wasTyping = rhythm.isTyping
        rhythm.observe(secondsSinceKey: senses.secondsSinceKey(), at: contextTime, keyCount: senses.keyCount())
        if !wasTyping && rhythm.isTyping { sinceWorld = max(sinceWorld, 1.5) }
        if !rhythm.isTyping { stretchAt = 2400 }
        guard freeChoice, canReact, !front.quiet else { return }
        if reactingToApp && rhythm.reactionBand != .fast && rhythm.reactionBand != .long { return }
        if rhythm.band == .stopped {
            start(PetPlan(activity: PetBrain.typing(.stopped, quiet: quietContext), seconds: 1.6, direction: plan.direction, speed: 1), free: true, source: .typing)
        } else if rhythm.isTyping { respondToTyping() }
    }

    private func invalidateCaret() {
        caretPoint = nil
        caretGeneration &+= 1
    }

    private func respondToTyping() {
        var action = PetBrain.typing(rhythm.reactionBand, quiet: quietContext)
        if action == .coffeeSip && rhythm.steadySeconds >= stretchAt {
            stretchAt += 900
            start(PetPlan(activity: .stretchLong, seconds: 3.5, direction: plan.direction, speed: 1), source: .typing)
            return
        }
        if action == .typeAlong && plan.activity != .typeAlong {
            if plan.activity == .glassesOn && planAge < plan.seconds { return }
            if plan.activity != .glassesOn { action = .glassesOn }
        }
        if plan.activity == action && planAge < plan.seconds { return }
        start(PetPlan(activity: action, seconds: action == .glassesOn ? 0.55 : 8, direction: plan.direction, speed: 1), free: true, source: .typing)
    }

    private func nextPlan() {
        let settings = model.data.pet
        if settings.quietMode {
            if signals?.sleepsNow == true {
                start(PetPlan(activity: .sleep, seconds: 10, direction: plan.direction, speed: 1))
            } else { quietIdle() }
            return
        }
        if isAwaited { quietIdle(); return }
        if !followUps.isEmpty { start(followUps.removeFirst()); return }
        if canReact && appReactionUntil > contextTime { respondToApp(); return }
        if front.quiet && signals?.sleepsNow != true && !(signals?.isFocusing == true && model.data.pet.quietFocus) {
            quietIdle()
            return
        }
        if rhythm.isTyping && canReact { respondToTyping(); return }
        if settings.movement < 1, canReact, Double.random(in: 0..<1, using: &random) >= settings.movement {
            quietIdle()
            return
        }
        start(brain.next(signals ?? quiet, quietFocus: model.data.pet.quietFocus, reduceMotion: senses.reduceMotion(), busy: busyFor >= 120,
                         place: currentPlace(), mind: mind), free: true)
    }

    /// `free`: Nimbus's own choice; a reaction or a reply to the owner is not.
    private func start(_ next: PetPlan, free: Bool = false, source: ReactionSource? = nil) {
        freeChoice = free
        reaction = source
        plan = next; planAge = 0
        recent = Array((recent + [next.activity]).suffix(20))
        // Floating ends with the plan, unless the owner put Nimbus there.
        if next.activity != .float && body.floating && body.pinned == nil { body.floating = false }
        if next.activity != .explore { trip = nil }
        if next.activity != .edgeSit && next.activity != .lieFlat { body.standUp() }
        if body.hold == .upsideDown { body.traverse(0) }
        // Off the Wall unless still clinging to it.
        if case .clinging = body.hold, next.activity != .wallCling { body.letGo() }
        switch next.activity {
        case let rest where Self.movableRests.contains(rest) && body.hold == .standing:
            if free, let moves = favouriteRoute() { trip = PetTrip(moves) } else { noteRest() }
        case .explore:
            if let moves = exploreRoute() { trip = PetTrip(moves) } else { plan.activity = .walk }
        case .widgetHop:
            let here = body.support?.owner
            let others = world.surfaces.filter { $0.kind == .widget && $0.owner != here }
            if let moves = route(toAny: others.map { PetSpot(point: CGPoint(x: ($0.minX + $0.maxX) / 2, y: $0.y), kind: .favourite, surface: $0) }) {
                trip = PetTrip(moves)
            } else { plan.activity = .hop }
        case .restBetweenWidgets:
            // In the gap Nimbus lies across both Widgets, its feet on the left one's end.
            let gaps = world.spots.filter { $0.kind == .gap }.map { PetSpot(point: CGPoint(x: $0.surface.maxX - 1, y: $0.surface.y), kind: .gap, surface: $0.surface) }
            if gaps.contains(where: { abs($0.point.x - body.position.x) < 1 && $0.surface == body.support }) { arrived() }
            else if let moves = route(toAny: gaps) { trip = PetTrip(moves) } else { plan.activity = .sit }
        case .hideBehind:
            let spots = PetOcclusion.hideSpots(in: world, scan: lastScan, size: size)
            if spots.contains(where: { abs($0.point.x - body.position.x) < size && $0.surface == body.support }) || !cover.isEmpty { arrived() }
            else if let moves = route(toAny: spots) { trip = PetTrip(moves) } else { plan.activity = .sit }
        case .wallLean, .cornerSit:
            let corners = cornerSpots
            if corners.contains(where: { abs($0.point.x - body.position.x) < 2 && $0.surface == body.support }) { break }
            if let moves = route(toAny: corners) { trip = PetTrip(moves) } else { plan.activity = .sit }
        case .wallCling:
            guard case .standing = body.hold, let ledge = body.support,
                  let wall = world.walls.filter({ $0.minY <= ledge.y + size * 0.5 && $0.maxY > ledge.y + size * 2 && ledge.holds($0.x + $0.outward * size * PetBody.wallGap) })
                      .min(by: { abs($0.x - body.position.x) < abs($1.x - body.position.x) }) else { break }
            trip = PetTrip([.walk(toX: wall.x + wall.outward * size * PetBody.wallGap), .climb(wall, toY: min(ledge.y + size * 1.2, wall.maxY - 2))])
        case .ceilingWalk:
            guard body.hold == .upsideDown, let ceiling = body.support, ceiling.width > size * 2 else { plan.activity = .ceilingHang; break }
            trip = PetTrip([.traverse(toX: CGFloat.random(in: (ceiling.minX + size)...(ceiling.maxX - size), using: &random))])
        case .dropFromCeiling:
            guard body.hold == .upsideDown else { plan.activity = .sit; break }
            body.letGo()
            body.fallCap = size * 6
        case .slideDown:
            if case .clinging = body.hold { body.letGo() }
        case .peekEdge:
            guard let ledge = body.support else { plan.activity = .sit; break }
            let screen = world.screen
            let ends = [ledge.minX, ledge.maxX].filter { abs($0 - screen.minX) < 1 || abs($0 - screen.maxX) < 1 }
            guard let x = ends.min(by: { abs($0 - body.position.x) < abs($1 - body.position.x) }) else { plan.activity = .sit; break }
            if abs(x - body.position.x) > 0.5 { trip = PetTrip([.walk(toX: x)]) }
        case .dockSkate:
            // With the icons known, hop along them; without, glide along the Dock.
            let hops = world.spots.filter { $0.kind == .dockIcon && $0.surface == body.support }.map(\.point).sorted { $0.x < $1.x }
            guard body.support?.kind == .dock, hops.count >= 2,
                  let first = hops.indices.min(by: { abs(hops[$0].x - body.position.x) < abs(hops[$1].x - body.position.x) }) else { break }
            let rightward = hops.count - 1 - first >= first
            let next = rightward ? Array(hops[(first + 1)...].prefix(3)) : Array(hops[..<first].reversed().prefix(3))
            trip = PetTrip([.walk(toX: hops[first].x)] + next.map { PetMove.jump(to: $0) })
        case .dockRest:
            let hops = world.spots.filter { $0.kind == .dockIcon && $0.surface == body.support }.map(\.point.x)
            if let last = hops.max(), let ledge = body.support, ledge.holds(last + size * 0.8) { trip = PetTrip([.walk(toX: last + size * 0.8)]) }
        case .sitUnderMenuBar:
            if body.hold != .upsideDown { plan.activity = .sit }
        case .notchPeek:
            guard body.hold == .upsideDown, let ceiling = body.support,
                  let notch = lastScan.displays.first(where: { $0.id == world.display })?.notch else { plan.activity = .ceilingHang; break }
            let x = ceiling.maxX <= notch.minX + 1 ? ceiling.maxX : ceiling.minX >= notch.maxX - 1 ? ceiling.minX : body.position.x
            if abs(x - body.position.x) > 0.5 { trip = PetTrip([.traverse(toX: x)]) }
        case .slideRoundEdge:
            guard let ledge = body.support else { plan.activity = .sit; break }
            let left = body.position.x - ledge.minX < ledge.maxX - body.position.x
            trip = PetTrip([.drop(atX: left ? ledge.minX - size * 0.3 : ledge.maxX + size * 0.3)])
        case .edgeSit:
            if !body.sitAtEdge(size: size) { plan.activity = .sit }
        case .float:
            if body.pinned == nil {
                body.floating = true; body.support = nil
                body.velocity = CGPoint(x: Double(next.direction) * 50 * next.speed, y: 40)
            }
        case .jump:
            jump()
        case .pullUp:
            if body.hold == .hanging { body.pullUp() } else { plan.activity = .sit }
        default:
            break
        }
        // Other rests start where Nimbus is (the gap rest counts on arrival).
        if trip == nil, Self.rests.contains(plan.activity), !Self.movableRests.contains(plan.activity), plan.activity != .restBetweenWidgets { noteRest() }
    }

    /// A point is on a Display inside its frame, or above it while Nimbus flies (thrown up, it comes back down).
    private func belongs(_ point: CGPoint, to frame: CGRect) -> Bool {
        if frame.insetBy(dx: -1, dy: -1).contains(point) { return true }
        return body.support == nil && !held && point.y > frame.maxY && point.x >= frame.minX - 1 && point.x <= frame.maxX + 1
    }

    /// Walking along the floor into the edge of the screen, with another Display next door: over onto that one's floor,
    /// stepping down or up to it.
    private var mayCrossDisplays: Bool { model.data.pet.range == .all && !senses.reduceMotion() }

    private func crossDisplays() {
        guard mayCrossDisplays else { return }
        guard body.hold == .standing, let ground = body.support, ground.kind == .floor || ground.kind == .dock, body.velocity.x != 0 else { return }
        let side: Side = body.velocity.x > 0 ? .right : .left
        let edge = side == .right ? world.screen.maxX : world.screen.minX
        guard abs(body.position.x - edge) < 1, let id = PetWorld.neighbour(of: world.display, side: side, in: lastScan),
              let next = lastScan.displays.first(where: { $0.id == id }), next.frame.minY <= body.position.y, body.position.y < next.frame.maxY else { return }
        world = PetWorld(scan: Self.used(lastScan, by: model.data.pet), display: id)
        body.position.x = side == .right ? next.visible.minX + 1 : next.visible.maxX - 1
        body.support = nil       // Falls onto a lower floor; a higher one lifts it.
    }

    /// Outside every Display (taken away, rearranged, resized): back on the floor of the Display it was on, or the main one.
    private func recover(on display: DesktopScan.Display) {
        trip = nil; losing = nil
        let floor = world.surfaces[0]
        body.letGo()
        body.velocity = .zero
        body.position = CGPoint(x: min(max(body.position.x, display.visible.minX + size), display.visible.maxX - size), y: floor.y)
        body.support = floor
    }

    /// At the place a plan went to: what happens there.
    private func arrived() {
        if Self.rests.contains(plan.activity) { noteRest() }
        if plan.activity == .hideBehind { followUps.insert(PetPlan(activity: .peekSide, seconds: 3, direction: plan.direction, speed: 1), at: 0) }
        if plan.activity == .wallCling { followUps.insert(PetPlan(activity: .slideDown, seconds: 2, direction: plan.direction, speed: 1), at: 0) }
    }

    /// A Route to the nearest of `spots` that can be reached.
    private func route(toAny spots: [PetSpot]) -> [PetMove]? {
        guard body.hold == .standing, body.support != nil else { return nil }
        let navigator = PetNavigator(world: world, size: size)
        let near = spots.sorted { hypot($0.point.x - body.position.x, $0.point.y - body.position.y) < hypot($1.point.x - body.position.x, $1.point.y - body.position.y) }
        for spot in near.prefix(6) {
            if let moves = navigator.route(from: body.position, hold: body.hold, to: spot), allowed(moves) { return moves.isEmpty ? [.walk(toX: spot.point.x)] : moves }
        }
        return nil
    }

    /// Where Nimbus is, for choosing what to do.
    private func currentPlace() -> PetPlace {
        let reach = PetBody.reach * size
        var edge: Side?
        if let ledge = body.support, ledge.kind != .ceiling {
            if body.position.x - ledge.minX <= reach { edge = .left } else if ledge.maxX - body.position.x <= reach { edge = .right }
        }
        let raised = body.support.map { $0.kind == .window || $0.kind == .widget } ?? false
        let widgets = world.surfaces.filter { $0.kind == .widget }
        let ledge = body.support, x = body.position.x
        let atCorner = world.spots.contains { $0.kind == .corner && $0.surface == ledge && abs($0.point.x - x) < size * 3 }
        let nearWall = ledge.map { ledge in
            world.walls.contains { abs($0.x - x) < size * 3 && $0.minY <= ledge.y + size * 0.5 && $0.maxY > ledge.y + size * 2 }
        } ?? false
        let canPeek = ledge.map { ($0.kind == .floor || $0.kind == .dock) && ($0.minX <= world.screen.minX + 1 || $0.maxX >= world.screen.maxX - 1) } ?? false
        var place = PetPlace(hold: body.hold, edge: edge, room: Double((body.support?.width ?? 0) / size), raised: raised, canExplore: world.spots.count > 1,
                        onWidget: body.support?.kind == .widget, widgets: Set(widgets.map(\.owner)).count,
                        nearGap: world.spots.contains { $0.kind == .gap }, hideSpot: !PetOcclusion.hideSpots(in: world, scan: lastScan, size: size).isEmpty,
                        atCorner: atCorner, nearWall: nearWall && body.hold == .standing, canPeek: canPeek, stillSeconds: stillFor,
                        onDock: ledge?.kind == .dock, notch: lastScan.displays.first { $0.id == world.display }?.notch != nil)
        place.climbs = model.data.pet.climbs
        place.hovering = body.pinned != nil
        place.movedShare = model.data.pet.calm ? livelyShare : 0
        return place
    }

    /// A Route to a Spot worth going to, at least twice its size away; nil when none can be reached.
    /// A rest counts for its spot.
    private func noteRest() {
        guard !model.data.pet.privacyMode else { return }
        guard body.support != nil, !held else { return }
        model.noteRest(at: CGRect(x: body.position.x - size / 2, y: body.position.y, width: size, height: size), display: world.display)
    }

    private var cornerSpots: [PetSpot] {
        world.spots.filter { $0.kind == .corner }.map { spot -> PetSpot in
            let inward: CGFloat = abs(spot.point.x - spot.surface.minX) < 1 ? 1 : -1
            return PetSpot(point: CGPoint(x: spot.point.x + inward * size * 0.45, y: spot.point.y), kind: .corner, surface: spot.surface)
        }
    }

    /// Rests that may first walk to a favourite place.
    /// (Lying flat stays put: a favourite may be on a ledge too short to lie on.)
    static let movableRests: Set<PetActivity> = [.sit, .nap, .bask, .meditate, .dream]

    /// Now and then (about one rest in three), a Route to a favourite place a little way off.
    private func favouriteRoute() -> [PetMove]? {
        // Not when Calm's budget is spent, and not for a Minimal Nimbus: both keep still.
        if model.data.pet.personality == .minimal || (model.data.pet.calm && livelyShare >= PetBrain.livelyBudget) { return nil }
        let settings = model.data.pet
        guard !settings.quietMode, settings.movement > 0 else { return nil }
        if settings.restingPlace == .corner {
            guard !cornerSpots.contains(where: { abs($0.point.x - body.position.x) < 2 && $0.surface == body.support }) else { return nil }
            return route(toAny: cornerSpots)
        }
        guard !settings.privacyMode else { return nil }
        let places = model.favourites.places(display: world.display).filter { hypot($0.rect.midX - body.position.x, $0.rect.minY - body.position.y) > size * 2 }
        guard !places.isEmpty, settings.restingPlace == .favourite || Double.random(in: 0..<1, using: &random) < 0.35 else { return nil }
        let spots = places.prefix(3).compactMap { place -> PetSpot? in
            guard let surface = world.surfaces.first(where: { $0.y >= place.rect.minY - 1 && $0.y < place.rect.minY + FavouriteSpots.grid && $0.holds(place.rect.midX) })
            else { return nil }
            return PetSpot(point: CGPoint(x: place.rect.midX, y: surface.y), kind: .favourite, surface: surface)
        }
        return route(toAny: spots)
    }

    /// Activities that count as a rest at a spot.
    static let rests: Set<PetActivity> = [.sit, .nap, .lieFlat, .edgeSit, .cornerSit, .dockRest, .restBetweenWidgets, .sleep, .dream, .meditate, .bask, .wallLean]

    private func exploreRoute() -> [PetMove]? {
        guard body.hold == .standing, body.support != nil else { return nil }
        let navigator = PetNavigator(world: world, size: size)
        let far = world.spots.filter { hypot($0.point.x - body.position.x, $0.point.y - body.position.y) > size * 2 }
        for spot in far.shuffled(using: &random).prefix(8) {
            if let route = navigator.route(from: body.position, hold: body.hold, to: spot), !route.isEmpty, allowed(route) { return route }
        }
        return nil
    }

    /// Off to another window top within reach, on an arc.
    private func jump() {
        guard let here = body.support else { return }
        let reach = world.surfaces.filter {
            $0 != here && abs($0.y - here.y) < 350 && abs(($0.minX + $0.maxX) / 2 - body.position.x) < 700 && $0.width > size
        }
        let x: CGFloat, target: PetSurface
        if let other = reach.randomElement(using: &random) {
            target = other
            x = Double.random(in: (other.minX + size / 2)...(other.maxX - size / 2), using: &random)
        } else {
            // Nothing in reach: a hop along its own Ledge, two to four sizes ahead (back if the edge is near).
            let ahead = CGFloat(plan.direction) * size * CGFloat.random(in: 2...4, using: &random)
            let forward = body.position.x + ahead, backward = body.position.x - ahead
            guard let land = [forward, backward].first(where: { $0 > here.minX + size / 2 && $0 < here.maxX - size / 2 }) else { plan.activity = .walk; return }
            target = here; x = land
        }
        body.velocity = PetBody.jumpVelocity(from: body.position, to: CGPoint(x: x, y: target.y), apex: size * 1.2, gravity: model.data.pet.fallAcceleration)
        body.support = nil
    }

    private func drive() {
        guard let ground = body.support else { return }
        let gait: CGFloat = switch plan.activity { case .run: 2.4; case .crawl: 0.5; case .tiptoe: 0.6; case .sneak: 0.45; case .rollFloor: 1.6; case .dockSkate: 2; default: 1.1 }
        func pace() -> CGFloat { size * gait * plan.speed * (senses.reduceMotion() ? 0.5 : 1) }
        switch plan.activity {
        case .walk, .run, .peek, .crawl, .tiptoe, .sneak, .rollFloor, .dockSkate:
            // Turn back at an edge instead of falling off.
            let ahead = body.position.x + Double(plan.direction) * size * 0.5
            let side: Side = plan.direction > 0 ? .right : .left
            let edge = side == .right ? world.screen.maxX : world.screen.minX
            let reachesEdge = (ground.kind == .floor || ground.kind == .dock) && abs((side == .right ? ground.maxX : ground.minX) - edge) < 1
            let nextDoor = reachesEdge && mayCrossDisplays && PetWorld.neighbour(of: world.display, side: side, in: lastScan) != nil
            if !nextDoor && (ahead < ground.minX || ahead > ground.maxX || ahead < world.screen.minX || ahead > world.screen.maxX) { plan.direction *= -1 }
            body.velocity.x = Double(plan.direction) * pace()
        case .followPointer, .pointerChase:
            guard let p = trail.last?.point else { body.velocity.x = 0; return }
            let dx = p.x - body.position.x, direction: CGFloat = dx > 0 ? 1 : -1
            let ahead = body.position.x + direction * size * 0.5
            body.velocity.x = abs(dx) > size && ground.holds(ahead) && ahead >= world.screen.minX && ahead <= world.screen.maxX ? direction * pace() : 0
        default:
            body.velocity.x = 0
        }
    }

    private func refreshWorld() {
        sinceWorld = 0
        sinceDisplayCheck = 0
        // One window list a refresh: it costs the Mac a little each time.
        var scan = senses.scan()
        if scan.displays.isEmpty { scan.displays = [DesktopScan.Display(id: world.display, frame: world.screen, visible: world.screen, notch: nil)] }
        // The Room of the Display Nimbus is on; outside every Display, the one it was on, else the main one.
        let mine = scan.displays.filter { $0.id == world.display } + scan.displays.filter { $0.id != world.display }
        let inside = mine.first { belongs(body.position, to: $0.frame) }
        let here = inside ?? scan.displays.first { $0.id == world.display } ?? scan.displays[0]
        // The Dock's icons change rarely: read again every 5 s, or when the Dock grew or shrank.
        if model.data.pet.privacyMode {
            icons = []
            iconsReadAt = -.infinity
        } else if time - iconsReadAt >= 5 || here.visible.minY != iconsFloor {
            icons = senses.dockIcons()
            iconsReadAt = time
            iconsFloor = here.visible.minY
        }
        let fresh = PetWorld(scan: Self.used(scan, by: model.data.pet), display: here.id, dockIcons: icons)
        let stood = body.support != nil
        let onFloor = body.support.map { $0.kind == .floor || $0.kind == .dock } ?? false, oldFloor = world.surfaces[0].y
        // While a lost Window is still being left (minimize ride, surprise), the old Support stays.
        if losing == nil {
            body.follow(fresh)
            // A full scan may have already moved the ledge between two single-window checks.
            if let last = ridden, body.support?.owner == .window(last.id),
               let current = scan.windows.first(where: { $0.id == last.id && $0.onScreen }), current.frame != last.frame {
                ridden = (last.id, current.frame)
                trackUntil = contextTime + 0.25
            }
        }
        // The Dock showed under Nimbus: the floor rises and lifts it.
        let rose = onFloor && !held && fresh.surfaces[0].y > oldFloor + 10
        if rose { body.position.y = fresh.surfaces[0].y; body.support = fresh.surfaces[0] }
        world = fresh
        lastScan = scan
        if inside == nil && !held { recover(on: here) }
        if rose, let dock = icons.first.map({ icons.reduce($0) { $0.union($1) } }),
           body.position.x > dock.minX - size * 0.5, body.position.x < dock.maxX + size * 0.5 {
            // And steps off the Dock's icons, to the nearer side.
            let left = dock.minX - size * 0.6, right = dock.maxX + size * 0.6
            let x = min(max(body.position.x - left < right - body.position.x ? left : right, world.screen.minX), world.screen.maxX)
            plan = PetPlan(activity: .run, seconds: 10, direction: x > body.position.x ? 1 : -1, speed: 1); planAge = 0
            trip = PetTrip([.walk(toX: x)], pace: 2.4, walkAs: .run)
        }
        updateVisibility()
        if stood && body.support == nil && !held && !body.floating {
            start(PetPlan(activity: .surprised, seconds: 1.0, direction: plan.direction, speed: 1))
        }
        comeOutOfHiding()
    }

    /// Windows in front of what Nimbus stands on hide it there.
    var cover: [CGRect] { PetOcclusion.cover(for: body.support, scan: lastScan) }
    private var lastScan = DesktopScan(displays: [], windows: [])

    /// Hidden by a Window in front without meaning to be: run to the nearest part of the Ledge where it can be seen.
    private func comeOutOfHiding() {
        let sitting: Bool = if case .edgeSitting = body.hold { true } else { false }
        guard trip == nil, !held, visible, let ledge = body.support, [.standing, .lying].contains(body.hold) || sitting,
              ![.hideBehind, .peekSide].contains(plan.activity) else { return }
        let cover = self.cover
        func hidden(at x: CGFloat) -> Double {
            PetOcclusion.hidden(PetScreen.bodyRect(feet: CGPoint(x: x, y: ledge.y), size: size, hold: .standing), by: cover)
        }
        guard hidden(at: body.position.x) > 0.5 else { return }
        let step = size / 4
        let open = stride(from: ledge.minX, through: ledge.maxX, by: step).filter { hidden(at: $0) <= 0.25 }
        guard let x = open.min(by: { abs($0 - body.position.x) < abs($1 - body.position.x) }) else { start(PetPlan(activity: .explore, seconds: 30, direction: 1, speed: 1)); return }
        body.standUp()
        plan = PetPlan(activity: .run, seconds: 10, direction: x > body.position.x ? 1 : -1, speed: 1); planAge = 0
        trip = PetTrip([.walk(toX: x)], pace: 2.4, walkAs: .run)
    }

    /// The Window Nimbus clings to the side of, as it was last seen.
    private var clung: (id: Int, frame: CGRect)?
    /// The Window Nimbus stands on, as it was last seen.
    private var ridden: (id: Int, frame: CGRect)?

    /// A Support that went away: a minimized Window carries Nimbus down for a moment, a closed one leaves it surprised first.
    private enum Loss { case minimized, closed }
    private var losing: (kind: Loss, age: Double)?
    /// A jerk of the Support: tilt and squash swing and settle.
    private var wobble: (amount: Double, age: Double)?
    /// The pose Nimbus has now.
    var rig: PetRig { motion.rig }
    /// A Route being carried out, while exploring.
    var trip: PetTrip?
    private var stillFor = 0.0
    /// Working without a break, in seconds; and when the signals were last read.
    private var workFor = 0.0, lastRead: Date?, pendingWork = false
    static let longWork: Double = 90 * 60
    private var lively = AttentionBudget()
    /// Moving or gesturing now (drawn many times a second), whatever the frame-rate cap.
    private(set) var isLively = false
    /// The share of the last ten minutes (at least one) Nimbus was lively.
    var livelyShare: Double { lively.share(at: Date(timeIntervalSince1970: time)) * AttentionBudget.window / min(600, max(60, time)) }
    private static let ceilingPlay: Set<PetActivity> = [.ceilingHang, .ceilingWalk, .swing, .sitUnderMenuBar, .notchPeek]
    /// The Dock's icons, as last read.
    private var icons: [CGRect] = [], iconsReadAt = -100.0, iconsFloor = CGFloat.nan
    /// What Nimbus shows now: the plan, or what the trip is doing.
    private(set) var showing = PetActivity.sit
    var traveling: Bool { trip != nil }
    var isWobbling: Bool { wobble != nil }

    private var supportReadAt = 0.0, trackUntil = 0.0

    /// Follow each frame during a drag or recent movement. Check a stationary ledge at 12 Hz.
    private func rideSupportWindow(_ dt: Double) {
        // Clinging to a Window's side: along with the Window every frame; gone, nothing to hold.
        if !held, case .clinging(let wall) = body.hold, case .window(let id) = wall.owner {
            if let frame = senses.window(id) {
                if let last = clung, last.id == id, last.frame.origin != frame.origin {
                    body.wallMoved(by: CGVector(dx: frame.minX - last.frame.minX, dy: frame.minY - last.frame.minY))
                }
                clung = (id, frame)
            } else {
                body.letGo(); clung = nil
            }
            return
        }
        clung = nil
        guard !held, losing == nil, case .window(let id)? = body.support?.owner else { ridden = nil; return }
        let dragging = model.data.pet.privacyMode || (senses.dragging?() ?? true)
        let elapsed = contextTime - supportReadAt
        if ridden?.id == id, !dragging, contextTime >= trackUntil, elapsed + 1e-8 < 1.0 / 12 { return }
        supportReadAt = contextTime
        if dragging { trackUntil = contextTime + 0.25 }
        guard let frame = senses.window(id) else {
            losing = (senses.exists(id) ? .minimized : .closed, 0)
            trip = nil
            ridden = nil
            start(PetPlan(activity: .surprised, seconds: 1.0, direction: plan.direction, speed: 1))
            return
        }
        if let last = ridden, last.id == id, last.frame != frame, var support = body.support {
            trackUntil = contextTime + 0.25
            if last.frame.size != frame.size {
                // Resized: the parts of the top that reach the Window's ends grow and shrink with it.
                let dx = frame.minX - last.frame.minX, dy = frame.maxY - last.frame.maxY
                let reachesLeft = abs(support.minX - last.frame.minX) < 1, reachesRight = abs(support.maxX - last.frame.maxX) < 1
                support.y += dy
                support.minX = reachesLeft ? frame.minX : support.minX + dx
                support.maxX = reachesRight ? frame.maxX : support.maxX + dx
                body.supportResized(to: support)
            } else {
                let interval = dragging ? dt : max(dt, elapsed)
                switch body.ride(by: CGVector(dx: frame.minX - last.frame.minX, dy: frame.maxY - last.frame.maxY), dt: interval, size: size) {
                case .steady: break
                case .wobble(let amount): wobble = (max(amount, wobble?.amount ?? 0), 0)
                case .lost: start(PetPlan(activity: .surprised, seconds: 1.0, direction: plan.direction, speed: 1))
                }
            }
        }
        ridden = (id, frame)
    }

    private func loseSupport(_ dt: Double) {
        guard var lose = losing else { return }
        lose.age += dt
        switch lose.kind {
        case .minimized where lose.age < 0.3:
            // Down with the Window as it shrinks away.
            if var support = body.support { support.y -= 700 * dt; body.support = support; body.position.y = support.y - body.depth }
        case .closed where lose.age < 0.25:
            break
        default:
            body.support = nil
            losing = nil
            // The Window is gone now: read the desktop again, or Nimbus would land on its old top.
            refreshWorld()
            return
        }
        losing = lose
    }

    private var bodyRect: CGRect { PetScreen.bodyRect(feet: body.position, size: size, hold: body.hold) }
    private var centre: CGPoint { CGPoint(x: bodyRect.midX, y: bodyRect.midY) }

    var pointerPosition: CGPoint? { trail.last?.point }

    private func sensePointer(_ dt: Double) {
        guard model.data.pet.followsPointer, visible, !held else {
            trail.removeAll()
            closePasses.removeAll()
            hover = 0; insidePass = false
            return
        }
        let p = senses.pointer()
        let moved = trail.last.map { $0.point != p } ?? false
        trail.removeAll { contextTime - $0.time > 0.5 }
        trail.append((p, contextTime))
        let dx = p.x - centre.x, dy = p.y - centre.y, distance = hypot(dx, dy) / size
        if moved && distance * size < 150 && plan.activity != .dizzy && !quietContext && arriving == nil {
            // Count the shake beside Nimbus, excluding the trip across the screen to get here.
            let nearby = trail.reversed().prefix { hypot($0.point.x - centre.x, $0.point.y - centre.y) < 300 }
            let path = zip(nearby, nearby.dropFirst()).reduce(0.0) { $0 + hypot($1.1.point.x - $1.0.point.x, $1.1.point.y - $1.0.point.y) }
            if path > 1500 {
                start(PetPlan(activity: .dizzy, seconds: 2, direction: plan.direction, speed: 1))
                trail.removeAll()
                return
            }
        }
        let over = bodyRect.contains(p)
        hover = over ? hover + dt : 0
        if hover >= 1 && plan.activity != .petted && arriving == nil {
            start(PetPlan(activity: .petted, seconds: 2.5, direction: plan.direction, speed: 1))
            return
        }

        let playing = plan.activity == .pointerChase || plan.activity == .pointerCatch
        let playful = mind.personality == .playful || mind.personality == .explorer
        let available = canReact && body.support != nil && !rhythm.isTyping && !reactingToApp && !quietContext
        if (playing || plan.activity == .followPointer) && (!available || (playing && (!playful || contextTime >= playUntil))) {
            start(PetPlan(activity: .attentiveWatch, seconds: 1, direction: plan.direction, speed: 1), free: true)
            return
        }
        guard available, freeChoice || playing || plan.activity == .followPointer else { return }
        if distance > 1.4 { insidePass = false }
        if moved && distance <= 1 && !insidePass {
            insidePass = true
            closePasses.removeAll { contextTime - $0 > 10 }
            closePasses.append(contextTime)
            if closePasses.count == 3, let ground = body.support {
                closePasses.removeAll()
                let direction = dx > 0 ? -1 : 1
                let room = direction < 0 ? body.position.x - ground.minX : ground.maxX - body.position.x
                if room > size * 0.75 {
                    let seconds = min(1.2, (room / size - 0.6) / 1.1)
                    start(PetPlan(activity: .walk, seconds: seconds, direction: direction, speed: 1), source: .pointer)
                }
                return
            }
        }
        if plan.activity == .pointerChase && distance <= 1.15 {
            start(PetPlan(activity: .pointerCatch, seconds: 1.2, direction: dx < 0 ? -1 : 1, speed: 1), source: .pointer)
            return
        }
        guard !playing, distance <= 4, abs(dy) <= size * 1.5 else { return }
        let idle = signals?.awaySeconds ?? 0
        if idle >= 10 && idle < PetSignals.awayAfter && distance <= 1.8 && !over {
            if plan.activity != .sitBesidePointer {
                start(PetPlan(activity: .sitBesidePointer, seconds: 8, direction: plan.direction, speed: 1), source: .pointer)
            }
        } else if moved && distance >= 2 && idle < 10 && contextTime >= approachAfter {
            if playful && contextTime >= playAfter {
                playAfter = contextTime + 300
                playUntil = contextTime + 20
                approachAfter = contextTime + 180
                start(PetPlan(activity: .pointerChase, seconds: 18, direction: dx < 0 ? -1 : 1, speed: 1.8), source: .pointer)
            } else if mind.personality == .curious {
                approachAfter = contextTime + 180
                start(PetPlan(activity: .followPointer, seconds: 3, direction: dx < 0 ? -1 : 1, speed: 1), source: .pointer)
            }
        }
    }

    /// On a Wall and in a pull-up the pose follows the climb itself, so that its hands stay on their holds.
    private var wallPose: PetRig? {
        if body.hold == .hanging, let ledge = body.support {
            let top = Double(ledge.y - body.position.y) / (Double(size) * PetClimb.unit)
            return body.pull.map { PetClimb.pullUp($0, top: top) } ?? PetClimb.hang(planAge, top: top)
        }
        guard case .clinging(let wall) = body.hold else { return nil }
        let place = PetClimb.Place(wall, from: body.position, size: size)
        if let over = body.mantle { return PetClimb.mantle(over, body.climber.finish, at: place) }
        return body.isClimbing ? PetClimb.pose(body.climber, at: place) : PetClimb.rest(planAge, at: place)
    }

    private func lookAtPointer(_ rig: inout PetRig) {
        guard rig.eyeOpen > 0.3, visible, !held else { return }
        let offset = trail.last.map { CGPoint(x: $0.point.x - centre.x, y: $0.point.y - centre.y) } ?? .zero
        let dx = offset.x, dy = offset.y, d = hypot(dx, dy)
        if (showing == .pointerCatch && plan.direction < 0) || (showing == .pointerChase && dx < 0) {
            rig.armLeft = rig.armRight; rig.armRight = 0; rig.armAngleLeft = rig.armAngleRight
        }
        let local: CGFloat = body.hold == .upsideDown ? -1 : 1
        if d <= size * 4 && d > 1 {
            rig.lookX = local * dx / max(size, d); rig.lookY = local * dy / max(size, d)
            if d <= size * 2 && !senses.reduceMotion() { rig.turn += rig.lookX * 0.28 }
            return
        }
        guard rhythm.isTyping, showing == .attentiveWatch || showing == .typeAlong, !front.quiet else {
            caretPoint = nil
            return
        }
        if !model.data.pet.seesSystem {
            caretPoint = nil
        } else if !readingCaret && contextTime >= readCaretAt {
            readCaretAt = contextTime + 0.25
            let generation = caretGeneration
            readingCaret = true
            senses.requestCaret { [weak self] rect in
                guard let self else { return }
                readingCaret = false
                guard generation == caretGeneration, visible, model.data.pet.seesSystem, rhythm.isTyping else { return }
                caretPoint = rect.map { CGPoint(x: $0.midX, y: $0.midY) }
            }
        }
        let window = lastScan.windows.first { $0.kind == .app && $0.onScreen }?.frame
        guard let target = caretPoint ?? window.map({ CGPoint(x: $0.midX, y: $0.midY) }) else { return }
        let x = target.x - centre.x, y = target.y - centre.y, length = max(size, hypot(x, y))
        rig.lookX = local * x / length; rig.lookY = local * y / length
    }
}
