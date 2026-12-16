import Foundation

/// SplitMix64: the same seed gives the same choices, so tests can follow the brain.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

public enum PetActivity: String, CaseIterable, Sendable {
    // What Nimbus does on its own.
    case walk, run, float, jump, sit, lookAround, wave, yawn, nap, followPointer, peek, spin, bask, puff
    // Reactions and states.
    case read, glance, clap, stretch, party, cheer, hop, dance, comfort, sleep, dizzy, petted, surprised, held, thrown
    case shiver, fan, catchSnow, sneeze, butterfly, rainbow
    // In the Room: on Windows, Widgets, Walls and the Ceiling.
    case climb, hang, pullUp, slideDown, edgeSit, lieFlat, lookOver, crawl, tiptoe, sneak, reachTop, rideWindow, balance, tripRecover,
         landPuff, lookUp, lookDown
    /// Going somewhere along a Route.
    case explore
    // Widgets as furniture, and hiding behind Windows.
    case widgetHop, restBetweenWidgets, hideBehind, peekSide, slideRoundEdge
    // The screen as a room: Walls, Ceiling and floor.
    case wallLean, wallCling, ceilingHang, ceilingWalk, swing, dropFromCeiling, peekEdge, rollFloor, cornerSit, stretchLong
    // The Dock, the menu bar and the notch.
    case dockSkate, dockRest, sitUnderMenuBar, notchPeek
    /// Curling up under a blanket before the Mac sleeps.
    case curlUp
    /// The charger is in: a short glow. Dark mode: sitting by a little lamp.
    case charge, nightLamp
    /// From how Nimbus feels: dreaming when tired, hugging itself when affectionate, laughing when happy,
    /// meditating when relaxed, a puzzled look when confused.
    case dream, hugSelf, laugh, meditate, confusedLook
    case attentiveWatch, glassesOn, typeAlong, coffeeSip, curiousPause
    case laptopWork, terminalWork, notebookWrite, brushPaint, cinemaSit, musicSway
    case pointerChase, pointerCatch, sitBesidePointer, fallBackPlayfully

    /// It goes somewhere while doing it.
    /// Keeps still: drawn only now and then (a blink), not many times a second.
    public var isStill: Bool {
        [.sit, .sleep, .nap, .read, .glance, .bask, .comfort, .edgeSit, .lieFlat, .lookUp, .lookDown, .lookOver,
         .restBetweenWidgets, .hideBehind, .wallLean, .cornerSit, .ceilingHang, .peekEdge, .dockRest, .sitUnderMenuBar, .curlUp, .nightLamp,
         .dream, .meditate, .attentiveWatch, .cinemaSit, .sitBesidePointer].contains(self)
    }
    public var moves: Bool { [.walk, .run, .float, .jump, .followPointer, .pointerChase, .peek, .thrown, .crawl, .tiptoe, .sneak, .climb, .explore, .rollFloor, .dockSkate].contains(self) }
    public var isRare: Bool { [.sneeze, .butterfly, .rainbow].contains(self) }
}

public struct PetPlan: Equatable, Sendable {
    public var activity: PetActivity
    public var seconds: Double
    /// -1 to the left, 1 to the right.
    public var direction: Int
    public var speed: Double

    public init(activity: PetActivity, seconds: Double, direction: Int, speed: Double) {
        self.activity = activity; self.seconds = seconds; self.direction = direction; self.speed = speed
    }
}

/// Where Nimbus is, as far as choosing what to do goes.
public struct PetPlace: Equatable, Sendable {
    public var hold: PetHold
    /// Near the end of its Ledge, on this side.
    public var edge: Side?
    /// How wide its Ledge is, times its size.
    public var room: Double
    /// On a Window or Widget rather than the floor.
    public var raised: Bool
    /// Somewhere reachable worth going to.
    public var canExplore: Bool
    /// Standing on a Widget; how many Widgets the Room has.
    public var onWidget: Bool
    public var widgets: Int
    /// A gap between two Widgets to rest in; a Window in front to hide behind.
    public var nearGap: Bool
    public var hideSpot: Bool
    /// Where a Ledge meets a Wall; a Wall to hop onto; a Display edge to peek round.
    public var atCorner: Bool
    public var nearWall: Bool
    public var canPeek: Bool
    /// How long Nimbus has kept still, in seconds.
    public var stillSeconds: Double
    /// Standing on the Dock; the Display has a notch.
    public var onDock: Bool
    public var notch: Bool
    /// The owner lets Nimbus climb Walls and hang from the Ceiling.
    public var climbs = true
    /// Put down in the air by the owner: it stays there.
    public var hovering = false
    /// With Calm on: the share of the last ten minutes Nimbus spent lively (moving or gesturing). 0 with Calm off.
    public var movedShare = 0.0

    public init(hold: PetHold, edge: Side?, room: Double, raised: Bool, canExplore: Bool,
                onWidget: Bool = false, widgets: Int = 0, nearGap: Bool = false, hideSpot: Bool = false,
                atCorner: Bool = false, nearWall: Bool = false, canPeek: Bool = false, stillSeconds: Double = 0,
                onDock: Bool = false, notch: Bool = false) {
        self.hold = hold; self.edge = edge; self.room = room; self.raised = raised; self.canExplore = canExplore
        self.onWidget = onWidget; self.widgets = widgets; self.nearGap = nearGap; self.hideSpot = hideSpot
        self.atCorner = atCorner; self.nearWall = nearWall; self.canPeek = canPeek; self.stillSeconds = stillSeconds
        self.onDock = onDock; self.notch = notch
    }
    public static let floor = PetPlace(hold: .standing, edge: nil, room: 10, raised: false, canExplore: false)
}

/// Nimbus's own mind: what it does next is chosen at random from what fits the moment, never twice in a row and never in a fixed order.
public struct PetBrain: Sendable {
    private var random: SeededRandom
    private var recent: [PetActivity] = []
    private var sinceRare: Double = 0
    private var waiting: PetPlan?

    public init(seed: UInt64) { random = SeededRandom(seed: seed) }

    /// Activities that are drawn many times a second.
    public static let lively = Set(PetActivity.allCases.filter { !$0.isStill })
    /// With Calm on, the most of any ten minutes Nimbus spends lively.
    public static let livelyBudget = 0.2

    public static func reaction(to app: AppKind) -> PetActivity? {
        switch app {
        case .code: .laptopWork
        case .terminal: .terminalWork
        case .notes: .notebookWrite
        case .design: .brushPaint
        case .video: .cinemaSit
        case .music: .musicSway
        case .calls, .calendar, .browser: .attentiveWatch
        case .finder: .lookAround
        case .presentation, .other: nil
        }
    }

    public static func typing(_ band: TypingRhythm.Band, quiet: Bool) -> PetActivity {
        if quiet { return .attentiveWatch }
        switch band {
        case .calm, .attentive: return .attentiveWatch
        case .fast: return .typeAlong
        case .long: return .coffeeSip
        case .stopped: return .curiousPause
        }
    }

    public mutating func next(_ s: PetSignals, quietFocus: Bool, reduceMotion: Bool, busy: Bool, place: PetPlace = .floor, mind: PetMind? = nil) -> PetPlan {
        if s.isFocusing && quietFocus { return remember(plan(.read)) }
        if let held = waiting { waiting = nil; return remember(held) }
        if s.sleepsNow { return remember(plan(.sleep)) }
        var weights: [PetActivity: Double] = [.walk: 5, .run: 1.5, .float: 2, .jump: 3, .sit: 3, .lookAround: 2.5, .wave: 1, .yawn: 1,
                                            .nap: 1, .peek: 1, .spin: 0.7, .puff: 0.8]
        if s.weather == .clear && (8..<19).contains(s.hour) { weights[.bask] = 1 }
        // What the place allows: sitting on an edge, looking over it, lying on a wide Ledge, going somewhere.
        weights[.crawl] = 0.6; weights[.tiptoe] = 0.6; weights[.sneak] = 0.5; weights[.lookUp] = 0.8
        if place.raised { weights[.lookDown] = 0.8 }
        if place.raised, place.edge != nil { weights[.edgeSit] = 2.5; weights[.lookOver] = 1.5 }
        if place.room >= 1.4 { weights[.lieFlat] = 1 }
        // Going places, up Walls and over gaps, is what the owner wants to see most.
        if place.canExplore { weights[.explore] = 7 }
        // Widgets are furniture.
        if place.onWidget && place.widgets >= 2 { weights[.widgetHop] = 2 }
        if place.nearGap { weights[.restBetweenWidgets] = 1.5 }
        if place.onWidget && place.edge != nil { weights[.slideRoundEdge] = 1.2; weights[.peekSide] = 0.8 }
        if place.hideSpot { weights[.hideBehind] = 1 }
        // The screen as a room.
        if place.atCorner { weights[.wallLean] = 1.2; weights[.cornerSit] = 1.2 }
        if place.nearWall { weights[.wallCling] = 2 }
        if place.canPeek { weights[.peekEdge] = 1 }
        if !place.raised { weights[.rollFloor] = 0.6 }
        if place.stillSeconds >= 600 { weights[.stretchLong] = 40 }
        if place.onDock { weights[.dockSkate] = 1.2; weights[.dockRest] = 1 }
        if s.hour >= 21 { weights[.yawn, default: 0] *= 3 }
        if s.songPlaying { weights[.dance] = 9 }
        if s.weather == .snow { weights[.catchSnow] = 2 }
        if let t = s.temperature, t < 0 { weights[.shiver] = 1.5 }
        if let t = s.temperature, t > 30 { weights[.fan] = 1.5 }
        if (s.battery ?? 1) < 0.2 && !s.charging { weights[.nap, default: 0] *= 3; weights[.yawn, default: 0] *= 2 }
        if busy { for action in [PetActivity.run, .jump, .spin] { weights[action]? *= 0.25 } }
        // How Nimbus feels brings its own Activities.
        if let mind {
            switch mind.feeling {
            case .tired: weights[.dream] = 1.2
            case .affectionate: weights[.hugSelf] = 1.5
            case .happy, .excited: weights[.laugh] = 1.2
            case .relaxed: weights[.meditate] = 0.8
            case .confused: weights[.confusedLook] = 3
            default: break
            }
        }
        // Holding on, only what can be done from there, whatever the music, weather or time add.
        switch place.hold {
        case .upsideDown:
            weights = [.ceilingHang: 3, .ceilingWalk: 2, .swing: 1.5, .dropFromCeiling: 1.5, .lookDown: 1, .wave: 0.5, .sitUnderMenuBar: 1.2]
            if place.notch { weights[.notchPeek] = 1.5 }
        case .clinging: weights = [.wallCling: 1, .slideDown: 1]
        case .hanging: weights = [.hang: 1, .pullUp: 2]
        case .floating where place.hovering:
            weights = [.float: 3, .lookAround: 2, .wave: 1, .yawn: 1, .lookDown: 1, .spin: 0.5]
            if s.songPlaying { weights[.dance] = 6 }
        default: break
        }
        // Climbing switched off: no Wall or Ceiling play, and anything caught up there comes down.
        if !place.climbs {
            switch place.hold {
            case .upsideDown: weights = [.dropFromCeiling: 1]
            case .clinging: weights = [.slideDown: 1]
            default: for action in [PetActivity.wallLean, .wallCling, .cornerSit, .ceilingHang, .ceilingWalk, .swing, .dropFromCeiling, .sitUnderMenuBar, .notchPeek] { weights[action] = nil }
            }
        }
        // The mind leans the choice: a sleepy Nimbus rests more, an explorer climbs more.
        if let mind { for (action, weight) in weights { weights[action] = weight * mind.weight(action) } }
        if reduceMotion { for action in [PetActivity.jump, .spin, .run, .float, .puff, .rollFloor, .swing] { weights[action] = nil } }
        // Calm: lively for a fifth of the last ten minutes, then mostly still until the share drops.
        if place.movedShare >= Self.livelyBudget { for action in weights.keys where !action.isStill { weights[action]! *= 0.01 } }
        let holdingOn: Bool = switch place.hold { case .upsideDown, .clinging, .hanging: true; default: false }
        if !holdingOn, sinceRare >= 20 * 60, Double.random(in: 0..<1, using: &random) < 0.02 {
            let rare: [PetActivity] = [.sneeze, .butterfly, .rainbow].filter { $0 != recent.last }
            return remember(plan(rare.randomElement(using: &random) ?? .sneeze))
        }
        // Not the same twice in a row, unless it is the only thing to do there.
        if let last = recent.last, weights.count > 1 { weights[last] = nil }
        for action in recent.dropLast() { weights[action]? *= 0.35 }
        let total = weights.values.reduce(0, +)
        guard total > 0 else { return remember(plan(place.hold == .upsideDown ? .dropFromCeiling : .sit)) }
        var pick = Double.random(in: 0..<total, using: &random)
        for (action, weight) in weights.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            pick -= weight
            if pick < 0 { return remember(plan(action)) }
        }
        return remember(plan(.sit))
    }

    public mutating func react(to event: PetEvent, quietFocus: Bool, focusing: Bool, personality: PetPersonality = .curious) -> PetPlan? {
        let action: PetActivity? = switch event {
        case .focusStarted: .read
        case .focusEnding: .glance
        case .roundDone: .clap
        case .restStarted, .morning: .stretch
        case .habitDone, .goodMood: .hop
        case .charging: .charge
        case .appLaunched, .displayRemoved: .lookAround
        case .appQuit: .surprised
        case .batteryFull, .energySaving(false): .stretch
        case .energySaving(true): .yawn
        case .darkMode: .nightLamp
        case .lightMode: .bask
        case .displayAdded: .explore
        case .settingsOpened: .lookUp
        case .startup: nil
        case .longWork: .stretchLong
        case .appUpdated: .cheer
        case .allHabitsDone, .goalReached: .party
        case .commitsPushed: .cheer
        case .songStarted: .dance
        case .sadMood: .comfort
        case .wentAway: .nap
        case .welcomeBack: .wave
        case .bedtime: .sleep
        case .evening, .lowBattery: .yawn
        case .songStopped: nil
        }
        guard var action else { return nil }
        // Minimal: only quiet Reactions.
        if personality == .minimal {
            switch action {
            case .party, .cheer, .hop: action = .wave
            case .dance, .explore: action = .lookAround
            default: break
            }
        }
        var made = plan(action)
        switch event {
        case .darkMode: made.seconds = 20
        case .lightMode: made.seconds = 10
        case .charging: made.seconds = 2
        default: break
        }
        // While a round runs quietly, only focus news gets through; the most important of the rest waits for its end.
        if focusing && quietFocus && ![.read, .glance, .clap].contains(action) {
            if waiting.map({ Self.rank($0.activity) < Self.rank(action) }) ?? true { waiting = made }
            return nil
        }
        return remember(made)
    }

    private static func rank(_ action: PetActivity) -> Int {
        switch action { case .party: 4; case .cheer: 3; case .comfort: 3; case .hop: 2; default: 1 }
    }

    private mutating func plan(_ action: PetActivity) -> PetPlan {
        let range: ClosedRange<Double> = switch action {
        case .walk: 3...9
        case .sit: 4...14
        case .nap: 10...30
        case .dream: 12...30
        case .meditate: 8...20
        case .float: 3...8
        case .dance: 4...10
        case .read: 20...45
        case .sleep: 60...120
        case .comfort: 5...8
        case .party: 2.5...3.5
        case .edgeSit: 6...20
        case .lieFlat: 8...25
        case .hang: 3...8
        case .crawl, .tiptoe, .sneak: 3...7
        case .explore: 20...60
        case .widgetHop: 1.2...2
        case .restBetweenWidgets: 8...20
        case .hideBehind: 3...6
        case .peekSide: 2...4
        case .slideRoundEdge: 3...5
        case .wallLean, .cornerSit: 5...14
        case .wallCling: 3...6
        case .ceilingHang: 3...7
        case .ceilingWalk: 4...9
        case .swing: 4...8
        case .dropFromCeiling: 6...8
        case .peekEdge: 4...9
        case .rollFloor: 2...4
        case .stretchLong: 3...4
        case .dockSkate: 4...8
        case .dockRest: 6...15
        case .sitUnderMenuBar: 5...10
        case .notchPeek: 4...7
        default: 1.5...4
        }
        return PetPlan(activity: action, seconds: Double.random(in: range, using: &random), direction: Bool.random(using: &random) ? 1 : -1,
                       speed: Double.random(in: 0.7...1.4, using: &random))
    }

    private mutating func remember(_ plan: PetPlan) -> PetPlan {
        recent = Array((recent + [plan.activity]).suffix(4))
        sinceRare = plan.activity.isRare ? 0 : sinceRare + plan.seconds
        return plan
    }
}
