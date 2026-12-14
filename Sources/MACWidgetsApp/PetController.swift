import AppKit
import IOKit.ps
import MACWidgetsCore

/// What Nimbus can notice about the Mac without any permission: no titles, no keys, only positions and times.
struct PetSenses {
    var awaySeconds: () -> Double = { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: UInt32.max)!) }
    var battery: () -> (level: Double?, charging: Bool) = PetSenses.readBattery
    var pointer: () -> CGPoint = { NSEvent.mouseLocation }
    var windows: () -> [CGRect] = PetSenses.screenWindows
    var screen: () -> CGRect? = { NSScreen.screens.first?.visibleFrame }
    var reduceMotion: () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// Whether the front window of the given list (front first) is a full-screen app.
    var fullScreen: ([CGRect]) -> Bool = { PetSenses.fillsAScreen($0, screens: NSScreen.screens.map(\.frame)) }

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

    /// Other apps' visible windows, front to back, in AppKit coordinates. Positions only.
    static func screenWindows() -> [CGRect] {
        let own = ProcessInfo.processInfo.processIdentifier
        let height = NSScreen.screens.first?.frame.height ?? 0
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0, (info[kCGWindowOwnerPID as String] as? Int32) != own,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0.1,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary, let rect = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
        }
    }

    /// The window in front fills a whole screen: a full-screen app or a video.
    static func fillsAScreen(_ windows: [CGRect], screens: [CGRect]) -> Bool {
        guard let front = windows.first else { return false }
        return screens.contains { abs($0.width - front.width) < 2 && abs($0.height - front.height) < 2 }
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
    private(set) var look = PetLook.pearl, shape = PetShape.cloud
    private(set) var held = false
    private(set) var locked = false
    private(set) var visible = true

    private var brain: PetBrain
    private var random: SeededRandom
    private var motion = PetMotion(rig: PetRig())
    private var blinker = Blinker()
    private var world: PetWorld
    private var signals: PetSignals?
    private var time = 0.0, planAge = 0.0, sinceRead = 0.0, sinceWorld = 0.0, hover = 0.0, busyFor = 0.0
    private var waiting: [PetEvent] = []
    private var trail: [(point: CGPoint, time: Double)] = [], dragTrail: [(point: CGPoint, time: Double)] = []
    private var followUps: [PetPlan] = []
    private var grab = CGPoint.zero, fullScreen = false

    var size: CGFloat { model.data.pet.size.points }

    init(model: AppModel, senses: PetSenses = PetSenses(), read: @escaping (Date, Double, Double?, Bool) -> PetSignals,
         clock: @escaping () -> Date = { .now }, seed: UInt64 = UInt64.random(in: 1...UInt64.max)) {
        self.model = model; self.senses = senses; self.read = read; self.clock = clock
        brain = PetBrain(seed: seed); random = SeededRandom(seed: seed &+ 1)
        let screen = senses.screen() ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        world = PetWorld(screen: screen, windows: senses.windows())
        body = PetBody(position: CGPoint(x: screen.midX + Double.random(in: -200...200, using: &random), y: screen.minY + screen.height * 0.3))
    }

    // MARK: The loop

    func tick(dt: Double) {
        time += dt; planAge += dt; advanceClock?(dt)
        // News that came while falling is told once Nimbus stands again.
        if !waiting.isEmpty && body.support != nil && !held {
            let news = waiting; waiting = []
            tell(news)
        }
        sinceWorld += dt
        if sinceWorld >= 0.5 { refreshWorld() }
        sinceRead += dt
        if sinceRead >= 1 { sinceRead = 0; readSignals() }
        sensePointer(dt)
        if !held {
            let wasFlying = body.support == nil && !body.floating
            drive()
            body.step(dt, world: world)
            if wasFlying && body.support != nil && plan.activity == .thrown { nextPlan() }
        }
        if planAge >= plan.seconds && !held { nextPlan() }
        let s = signals ?? quiet
        look = model.data.pet.look ?? PetLook.automatic(s, action: plan.activity)
        shape = model.data.pet.shape ?? PetShape.automatic(s)
        var target = PetRig.target(for: plan.activity, phase: planAge, signals: s)
        lookAtPointer(&target)
        motion.step(toward: target, spring: [.hop, .party, .cheer, .surprised].contains(plan.activity) ? .snappy : .gentle, dt: dt)
        let blink = blinker.step(dt: dt, random: &random)
        let still: Set<PetActivity> = [.sit, .sleep, .nap, .read, .glance, .bask, .comfort]
        let moving = body.support == nil || body.velocity != .zero || held
        frameRate = visible ? (moving || !still.contains(plan.activity) ? 60 : 12) : 0
        onFrame?(motion.rig, blink, look, shape, dt)
    }

    func force(_ action: PetActivity, seconds: Double) { start(PetPlan(activity: action, seconds: seconds, direction: 1, speed: 1)) }

    /// A display came or went, or changed size.
    func screensChanged() {
        refreshWorld()
        let screen = world.screen
        if !screen.insetBy(dx: -1, dy: -1).contains(body.position) {
            body.position.y = min(max(body.position.y, screen.minY), screen.maxY - size)
            body.support = nil
        }
    }

    /// The screen locked or unlocked.
    func setLocked(_ value: Bool) { locked = value; refreshWorld() }

    // MARK: Picking Nimbus up

    func pickUp(at point: CGPoint) {
        held = true; body.support = nil; body.floating = false; body.velocity = .zero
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
        start(PetPlan(activity: .thrown, seconds: 6, direction: body.velocity.x >= 0 ? 1 : -1, speed: 1))
    }

    /// A click on Nimbus: a giggle and a hop.
    func poke() { start(PetPlan(activity: .hop, seconds: 1.2, direction: plan.direction, speed: 1)) }

    // MARK: Inside

    private var quiet: PetSignals {
        PetSignals(habitsDone: 0, habitsTotal: 0, goalsReached: 0, commitsToday: 0, songPlaying: false, focus: .idle, paused: false, focusLeft: nil,
                   feeling: nil, weather: .clear, temperature: nil, hour: 12, snowTheme: false, awaySeconds: 0, battery: nil, charging: false)
    }

    private func readSignals() {
        let battery = senses.battery(), away = senses.awaySeconds()
        let new = read(clock(), away, battery.level, battery.charging)
        busyFor = away < 3 ? busyFor + 1 : 0
        if let old = signals {
            let events = PetSignals.events(from: old, to: new)
            if (body.support == nil && !body.floating) || held { waiting += events } else { tell(events) }
        }
        signals = new
        // Pausing the round puts the book away at once.
        if [.read, .glance].contains(plan.activity) && !new.isFocusing { nextPlan() }
    }

    /// The most important news shows now; up to two more follow instead of wiping it out.
    private func tell(_ events: [PetEvent]) {
        let focusing = signals?.isFocusing ?? false
        let plans = events.compactMap { brain.react(to: $0, quietFocus: model.data.pet.quietFocus, focusing: focusing) }
        guard let first = plans.first else { return }
        start(first)
        followUps = Array(plans.dropFirst().prefix(2))
    }

    private func nextPlan() {
        if !followUps.isEmpty { start(followUps.removeFirst()); return }
        start(brain.next(signals ?? quiet, quietFocus: model.data.pet.quietFocus, reduceMotion: senses.reduceMotion(), busy: busyFor >= 120))
    }

    private func start(_ next: PetPlan) {
        plan = next; planAge = 0
        recent = Array((recent + [next.activity]).suffix(20))
        if next.activity != .float && body.floating { body.floating = false }
        switch next.activity {
        case .float:
            body.floating = true; body.support = nil
            body.velocity = CGPoint(x: Double(next.direction) * 50 * next.speed, y: 40)
        case .jump:
            jump()
        default:
            if body.support != nil && !next.activity.moves { body.velocity.x = 0 }
        }
    }

    /// Off to another window top within reach, on an arc.
    private func jump() {
        guard let here = body.support else { return }
        let reach = world.surfaces.filter {
            $0 != here && abs($0.y - here.y) < 350 && abs(($0.minX + $0.maxX) / 2 - body.position.x) < 700 && $0.width > size
        }
        guard let target = reach.randomElement(using: &random) else { plan.activity = .walk; return }
        let x = Double.random(in: (target.minX + size / 2)...(target.maxX - size / 2), using: &random)
        body.velocity = PetBody.jumpVelocity(from: body.position, to: CGPoint(x: x, y: target.y), apex: size * 1.2, gravity: 2400)
        body.support = nil
    }

    private func drive() {
        guard let ground = body.support else { return }
        let pace = size * (plan.activity == .run ? 2.4 : 1.1) * plan.speed * (senses.reduceMotion() ? 0.5 : 1)
        switch plan.activity {
        case .walk, .run, .peek:
            // Turn back at an edge instead of falling off.
            let ahead = body.position.x + Double(plan.direction) * size * 0.5
            if ahead < ground.minX || ahead > ground.maxX || ahead < world.screen.minX || ahead > world.screen.maxX { plan.direction *= -1 }
            body.velocity.x = Double(plan.direction) * pace
        case .followPointer:
            let dx = senses.pointer().x - body.position.x
            body.velocity.x = abs(dx) > size ? (dx > 0 ? pace : -pace) : 0
        default:
            body.velocity.x = 0
        }
    }

    private func refreshWorld() {
        sinceWorld = 0
        // One window list a refresh: it costs the Mac a little each time.
        let windows = senses.windows()
        let fresh = PetWorld(screen: senses.screen() ?? world.screen, windows: windows)
        let stood = body.support != nil
        body.follow(fresh)
        world = fresh
        fullScreen = senses.fullScreen(windows)
        visible = model.data.pet.isShown(at: clock(), locked: locked, fullScreen: fullScreen)
        if stood && body.support == nil && !held && !body.floating {
            start(PetPlan(activity: .surprised, seconds: 1.0, direction: plan.direction, speed: 1))
        }
    }

    private var centre: CGPoint { CGPoint(x: body.position.x, y: body.position.y + size * 0.55) }

    private func sensePointer(_ dt: Double) {
        let p = senses.pointer()
        trail.append((p, time)); trail = trail.filter { time - $0.time <= 0.5 }
        let near = hypot(p.x - centre.x, p.y - centre.y) < 150
        let path = zip(trail, trail.dropFirst()).reduce(0.0) { $0 + hypot($1.1.point.x - $1.0.point.x, $1.1.point.y - $1.0.point.y) }
        if near && path > 1500 && plan.activity != .dizzy && !held {
            start(PetPlan(activity: .dizzy, seconds: 2, direction: plan.direction, speed: 1)); trail = []
        }
        let over = abs(p.x - body.position.x) < size * 0.6 && p.y > body.position.y && p.y < body.position.y + size * 1.1
        hover = over ? hover + dt : 0
        if hover >= 1 && plan.activity != .petted && !held { start(PetPlan(activity: .petted, seconds: 2.5, direction: plan.direction, speed: 1)) }
    }

    private func lookAtPointer(_ rig: inout PetRig) {
        guard rig.eyeOpen > 0.3 else { return }
        let p = senses.pointer(), dx = p.x - centre.x, dy = p.y - centre.y, d = hypot(dx, dy)
        guard d < 300, d > 1 else { return }
        rig.lookX = max(-1, min(1, dx / 150)); rig.lookY = max(-1, min(1, dy / 150))
    }
}
