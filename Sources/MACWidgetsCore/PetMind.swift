import Foundation

/// How Nimbus is right now, each 0…1. They drift back to the Personality's base and are nudged by what happens.
/// (`PetMood` is the day's summary for the Today line; these are Nimbus's own inner levels.)
public struct PetMoodLevels: Equatable, Sendable {
    public var energy, curiosity, happiness, playfulness, sleepiness, focus, confidence, sociability, exploration: Double

    public init(energy: Double, curiosity: Double, happiness: Double, playfulness: Double, sleepiness: Double, focus: Double,
                confidence: Double, sociability: Double, exploration: Double) {
        self.energy = energy; self.curiosity = curiosity; self.happiness = happiness; self.playfulness = playfulness
        self.sleepiness = sleepiness; self.focus = focus; self.confidence = confidence; self.sociability = sociability
        self.exploration = exploration
    }

    nonisolated(unsafe) static let all: [WritableKeyPath<PetMoodLevels, Double>] = [\.energy, \.curiosity, \.happiness, \.playfulness, \.sleepiness, \.focus,
                                                                 \.confidence, \.sociability, \.exploration]
}

/// The owner's choice of character: the base levels Nimbus returns to.
public enum PetPersonality: String, CaseIterable, Codable, Sendable {
    case calm, curious, playful, sleepy, explorer, minimal

    /// Energy, curiosity, play and sleepiness from the design's table; the rest follow the character.
    public var base: PetMoodLevels {
        switch self {
        case .calm: .init(energy: 0.35, curiosity: 0.35, happiness: 0.6, playfulness: 0.25, sleepiness: 0.45, focus: 0.5, confidence: 0.5, sociability: 0.5, exploration: 0.3)
        case .curious: .init(energy: 0.5, curiosity: 0.85, happiness: 0.6, playfulness: 0.4, sleepiness: 0.3, focus: 0.4, confidence: 0.55, sociability: 0.55, exploration: 0.6)
        case .playful: .init(energy: 0.7, curiosity: 0.5, happiness: 0.7, playfulness: 0.85, sleepiness: 0.25, focus: 0.3, confidence: 0.6, sociability: 0.7, exploration: 0.5)
        case .sleepy: .init(energy: 0.25, curiosity: 0.3, happiness: 0.6, playfulness: 0.2, sleepiness: 0.8, focus: 0.3, confidence: 0.45, sociability: 0.5, exploration: 0.2)
        case .explorer: .init(energy: 0.75, curiosity: 0.75, happiness: 0.65, playfulness: 0.5, sleepiness: 0.2, focus: 0.4, confidence: 0.75, sociability: 0.45, exploration: 0.85)
        case .minimal: .init(energy: 0.2, curiosity: 0.2, happiness: 0.6, playfulness: 0.1, sleepiness: 0.5, focus: 0.5, confidence: 0.5, sociability: 0.4, exploration: 0.1)
        }
    }

    /// What the owner reads in Vibe › Pet.
    public var title: String {
        switch self {
        case .calm: "Calm"
        case .curious: "Curious"
        case .playful: "Playful"
        case .sleepy: "Sleepy"
        case .explorer: "Explorer"
        case .minimal: "Minimal"
        }
    }

    public var blurb: String {
        switch self {
        case .calm: "Sits a lot and walks slowly."
        case .curious: "Looks over edges and checks out new windows."
        case .playful: "Hops, rolls, spins and dances."
        case .sleepy: "Naps and lies on wide ledges."
        case .explorer: "Climbs walls, walks the ceiling, visits widgets."
        case .minimal: "Almost still, with only quiet reactions."
        }
    }
}

/// What Nimbus shows it feels, from its levels and what just happened.
public enum PetFeeling: String, CaseIterable, Sendable {
    case happy, curious, surprised, relaxed, excited, tired, confused, affectionate, concentrating

    /// How fast Nimbus blinks feeling this way (1 as usual).
    public var blinkPace: Double {
        switch self {
        case .tired: 0.5
        case .concentrating: 0.75
        case .excited: 1.4
        case .surprised: 1.2
        default: 1
        }
    }
}

/// Nimbus's mind: levels drifting back to the Personality with a 20-minute half-life, nudged by Events.
/// There is no punishment: nothing ever drops below its base for lack of attention.
public struct PetMind: Sendable {
    public var personality: PetPersonality { didSet { if personality != oldValue { levels = personality.base } } }
    public var levels: PetMoodLevels
    /// Seconds since something surprising or confusing happened.
    private var sinceSurprise = Double.infinity, sinceConfusion = Double.infinity

    public static let halfLife = 20.0 * 60

    public init(personality: PetPersonality) {
        self.personality = personality
        levels = personality.base
    }

    /// Time passes: every level moves halfway back to its base each 20 minutes. At night the base sleepiness is higher.
    public mutating func drift(dt: Double, hour: Int) {
        var goal = personality.base
        if hour >= 22 || hour < 7 { goal.sleepiness = min(1, goal.sleepiness + 0.35); goal.energy = max(0, goal.energy - 0.15) }
        let keep = pow(0.5, dt / Self.halfLife)
        for level in PetMoodLevels.all { levels[keyPath: level] = goal[keyPath: level] + (levels[keyPath: level] - goal[keyPath: level]) * keep }
        sinceSurprise += dt; sinceConfusion += dt
    }

    /// What happened moves the levels a little (each stays within 0…1).
    public mutating func nudge(_ event: PetEvent) {
        func add(_ level: WritableKeyPath<PetMoodLevels, Double>, _ amount: Double) { levels[keyPath: level] = min(1, max(0, levels[keyPath: level] + amount)) }
        switch event {
        case .commitsPushed: add(\.happiness, 0.2); add(\.confidence, 0.1)
        case .habitDone, .goodMood: add(\.happiness, 0.15)
        case .allHabitsDone, .goalReached: add(\.happiness, 0.3); add(\.energy, 0.1)
        case .songStarted: add(\.playfulness, 0.15); add(\.energy, 0.1)
        case .focusStarted: add(\.focus, 0.3)
        case .roundDone: add(\.focus, -0.1); add(\.happiness, 0.1)
        case .sadMood: add(\.sociability, 0.25)
        case .welcomeBack: add(\.sociability, 0.15); add(\.happiness, 0.1)
        case .energySaving(true), .lowBattery: add(\.energy, -0.2)
        case .charging, .batteryFull: add(\.energy, 0.15)
        case .appQuit: sinceSurprise = 0
        case .displayAdded, .appLaunched: add(\.curiosity, 0.1)
        case .displayRemoved: sinceConfusion = 0
        case .bedtime: add(\.sleepiness, 0.2)
        case .morning: add(\.energy, 0.15); add(\.sleepiness, -0.2)
        case .longWork: add(\.energy, -0.1)
        default: break
        }
    }

    public var feeling: PetFeeling {
        let l = levels
        // What just happened shows first; tiredness is the resting state underneath.
        if sinceSurprise < 5 { return .surprised }
        if sinceConfusion < 5 { return .confused }
        if l.focus > 0.65 { return .concentrating }
        if l.happiness > 0.8 && l.energy > 0.6 { return .excited }
        if l.sociability > 0.75 { return .affectionate }
        if l.happiness > 0.75 { return .happy }
        if l.sleepiness > 0.6 || l.energy < 0.15 { return .tired }
        if l.curiosity > 0.9 { return .curious }
        return .relaxed
    }

    /// How much more (or less) likely a free choice is in this mind: about 1 for an even-tempered Nimbus.
    public func weight(_ activity: PetActivity) -> Double {
        let l = levels
        let w: Double = switch activity {
        case .sit, .nap, .lieFlat, .yawn, .sleep, .dockRest, .cornerSit, .restBetweenWidgets, .bask, .edgeSit, .wallLean:
            0.5 + l.sleepiness + (1 - l.energy) * 0.5
        case .explore, .climb, .wallCling, .ceilingWalk, .ceilingHang, .widgetHop, .jump, .lookOver, .swing:
            0.4 + l.exploration * 1.2 + l.energy * 0.4
        case .hop, .spin, .puff, .rollFloor, .dance, .followPointer, .run, .dockSkate:
            0.3 + l.playfulness * 1.2 + l.energy * 0.4
        case .lookAround, .peek, .peekSide, .peekEdge, .lookUp, .lookDown, .notchPeek, .sneak, .tiptoe, .crawl, .hideBehind:
            0.4 + l.curiosity * 1.2
        default:
            0.6 + l.energy * 0.6
        }
        // Minimal: almost still.
        if personality == .minimal && !activity.isStill { return w * 0.12 }
        return w
    }
}

/// Which matters most when things happen at once: a higher rank interrupts a lower one, and lower ones wait.
public enum PetPriority: Int, CaseIterable, Sendable, Comparable {
    case safety = 7, privacy = 6, hands = 5, system = 4, news = 3, context = 2, free = 1

    public func interrupts(_ other: PetPriority) -> Bool { rawValue > other.rawValue }
    public static func < (a: PetPriority, b: PetPriority) -> Bool { a.rawValue < b.rawValue }

    /// The rank of an Event.
    public static func of(_ event: PetEvent) -> PetPriority {
        switch event {
        case .displayRemoved: .safety
        case .charging, .lowBattery, .batteryFull, .energySaving, .startup, .wentAway, .welcomeBack, .appUpdated: .system
        case .appLaunched, .appQuit, .darkMode, .lightMode, .displayAdded, .settingsOpened, .longWork: .context
        default: .news
        }
    }
}

/// While the owner is active, big moves take at most a fifth of any ten minutes; small idles are always fine.
public struct AttentionBudget: Sendable {
    public static let window = 600.0, share = 0.2
    /// Spent seconds in 10-second slots: cheap to keep at 60 frames a second.
    private static let slot = 10.0, slots = 60
    private var seconds = [Double](repeating: 0, count: slots), stamps = [Int](repeating: Int.min, count: slots)

    public init() {}

    public mutating func spend(_ amount: Double, at now: Date) {
        let index = Int((now.timeIntervalSince1970 / Self.slot).rounded(.down)), i = ((index % Self.slots) + Self.slots) % Self.slots
        if stamps[i] != index { stamps[i] = index; seconds[i] = 0 }
        seconds[i] += amount
    }

    /// The share of the last ten minutes spent on big moves.
    public func share(at now: Date) -> Double {
        let index = Int((now.timeIntervalSince1970 / Self.slot).rounded(.down))
        return zip(seconds, stamps).filter { $0.1 != Int.min && index - $0.1 >= 0 && index - $0.1 < Self.slots }.reduce(0) { $0 + $1.0 } / Self.window
    }

    public func allows(bigMove: Bool, at now: Date) -> Bool { !bigMove || share(at: now) < Self.share }
}
