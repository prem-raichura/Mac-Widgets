import Foundation

/// How Nimbus arrives on another desktop (Space). macOS says so only after the switch, so Nimbus is hidden at once
/// and then enters where it is; the macOS animation is never held up.
public enum PetEntrance: String, CaseIterable, Codable, Sendable {
    case door, portal, elevator, cloudTravel, tunnel, fold, curtain, rollingBall, paperPlane

    /// Seconds the Entrance takes.
    public var duration: Double {
        switch self {
        case .door: 2.2
        case .portal: 1.4
        case .elevator: 2.0
        case .cloudTravel: 2.4
        case .tunnel: 1.6
        case .fold: 1.6
        case .curtain: 1.8
        case .rollingBall: 1.5
        case .paperPlane: 2.0
        }
    }

    public var name: String {
        switch self {
        case .door: "Door"
        case .portal: "Portal"
        case .elevator: "Elevator"
        case .cloudTravel: "Cloud travel"
        case .tunnel: "Tunnel"
        case .fold: "Fold"
        case .curtain: "Curtain"
        case .rollingBall: "Rolling ball"
        case .paperPlane: "Paper plane"
        }
    }

    /// A random Entrance, never the one just played.
    public static func pick(previous: PetEntrance?, random: inout SeededRandom) -> PetEntrance {
        let choices = allCases.filter { $0 != previous }
        return choices.randomElement(using: &random) ?? .door
    }

    /// What the Entrance looks like at `t` (0 start, 1 end): Nimbus's visibility, offset (in body units), size and spin,
    /// and its prop. At 1 Nimbus is in its place and the prop is gone.
    public func frame(at t: Double) -> PetEntranceFrame {
        let t = min(max(t, 0), 1)
        func ramp(_ a: Double, _ b: Double) -> Double { let x = min(max((t - a) / (b - a), 0), 1); return x * x * (3 - 2 * x) }
        var f = PetEntranceFrame(shown: 1, offsetX: 0, offsetY: 0, scale: 1, spin: 0, prop: nil, propShown: 0, propOpen: 0)
        switch self {
        case .door:
            f.prop = .door; f.propShown = ramp(0, 0.12) * (1 - ramp(0.88, 1))
            f.propOpen = ramp(0.12, 0.3) * (1 - ramp(0.75, 0.88))
            // The door stands behind Nimbus: it appears in the doorway, small, and steps forward to full size.
            f.shown = ramp(0.25, 0.35); f.scale = 0.7 + 0.3 * ramp(0.32, 0.62)
        case .portal:
            f.prop = .portal; f.propShown = ramp(0, 0.2) * (1 - ramp(0.75, 1)); f.propOpen = ramp(0.1, 0.3)
            f.shown = ramp(0.25, 0.45); f.scale = 0.3 + 0.7 * ramp(0.25, 0.6); f.offsetY = 0.35 * (1 - ramp(0.25, 0.6))
        case .elevator:
            f.prop = .elevator; f.propShown = ramp(0, 0.1) * (1 - ramp(0.85, 1))
            f.propOpen = ramp(0.3, 0.45) * (1 - ramp(0.7, 0.82))
            f.shown = ramp(0.38, 0.48); f.scale = 0.7 + 0.3 * ramp(0.45, 0.72)
        case .cloudTravel:
            f.shown = ramp(0, 0.3); f.scale = 0.35 + 0.65 * ramp(0.4, 0.9)
            f.offsetX = 1.6 * (1 - ramp(0, 0.85)); f.offsetY = 0.6 * (1 - ramp(0, 0.85))
        case .tunnel:
            f.prop = .tunnel; f.propShown = ramp(0, 0.15) * (1 - ramp(0.75, 1))
            f.shown = ramp(0.15, 0.25); f.offsetY = -1.2 * (1 - ramp(0.2, 0.7)); f.scale = 0.85 + 0.15 * ramp(0.2, 0.7)
        case .fold:
            f.prop = .fold; f.propShown = ramp(0, 0.12) * (1 - ramp(0.7, 0.9)); f.propOpen = ramp(0.15, 0.6)
            f.shown = ramp(0.3, 0.45)
        case .curtain:
            f.prop = .curtain; f.propShown = ramp(0, 0.1) * (1 - ramp(0.85, 1))
            f.propOpen = (1 - ramp(0.05, 0.3)) + ramp(0.45, 0.75)
            f.shown = ramp(0.32, 0.42)
        case .rollingBall:
            f.offsetX = -1.6 * (1 - ramp(0, 0.8)); f.spin = 4 * .pi * (1 - ramp(0, 0.8)); f.scale = 0.75 + 0.25 * ramp(0.75, 1)
        case .paperPlane:
            f.shown = ramp(0, 0.15); f.offsetX = 1.4 * (1 - ramp(0, 0.8)); f.offsetY = 1.2 * (1 - ramp(0, 0.8))
            f.spin = -0.3 * (1 - ramp(0.6, 0.9)); f.scale = 0.6 + 0.4 * ramp(0.6, 0.95)
        }
        return f
    }
}

/// The props of the Entrances.
public enum EntranceProp: String, Sendable, CaseIterable { case door, portal, elevator, tunnel, fold, curtain }

/// One moment of an Entrance.
public struct PetEntranceFrame: Equatable, Sendable {
    /// Nimbus's visibility, 0...1.
    public var shown: Double
    /// Nimbus's offset from its place, in body units (about its size), and its size and turn.
    public var offsetX: Double, offsetY: Double, scale: Double, spin: Double
    public var prop: EntranceProp?
    /// The prop's visibility, and how open it is (0 shut, 1 open).
    public var propShown: Double, propOpen: Double

    /// Waking after an unlock: a small dot breathes for a moment, then grows into Nimbus.
    public static let wakeDuration = 1.6
    public static func wake(at t: Double) -> PetEntranceFrame {
        let t = min(max(t, 0), 1)
        let grow = min(max((t - 0.35) / 0.5, 0), 1), smooth = grow * grow * (3 - 2 * grow)
        let breath = t < 0.35 ? 0.035 * sin(.pi * t / 0.35) : 0
        return PetEntranceFrame(shown: 1, offsetX: 0, offsetY: 0, scale: 0.15 + breath + 0.85 * smooth, spin: 0, prop: nil, propShown: 0, propOpen: 0)
    }

    /// With Reduce Motion: Nimbus fades in where it is, nothing moves.
    public static let fadeDuration = 0.4
    public static func fade(at t: Double) -> PetEntranceFrame {
        PetEntranceFrame(shown: min(max(t, 0), 1), offsetX: 0, offsetY: 0, scale: 1, spin: 0, prop: nil, propShown: 0, propOpen: 0)
    }
}
