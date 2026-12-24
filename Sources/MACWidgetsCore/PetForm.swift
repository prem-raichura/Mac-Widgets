import Foundation
import simd

/// Where a Form is measured from: the body's middle, its size, and the ground line it stands on (body units).
public struct PetFormFrame: Sendable, Equatable {
    public let centre: SIMD3<Float>
    public let radius: Float
    public let ground: Float

    public init(_ shape: PetShape) {
        // The ground is where the feet touch the Ledge; the ball of this radius rests on it.
        ground = shape.feet[0].y - 0.18 * 0.8
        radius = shape == .cloud ? 0.9 : 0.92
        centre = [0, ground + radius, 0]
    }
}

/// A shape Nimbus can take for a while and come back from: every point of the body moves to a new place,
/// so the same triangles make every Form (a blend shape each).
public enum PetForm: String, CaseIterable, Sendable, Hashable {
    case body, ball, sleepingCloud, dot, parachute, balloon, wings, spring, droplet, umbrella, hammock, capsule, paperPlane, shell, ghost,
         spaceship, climber

    /// Where the body point `v` (with outward `normal`) goes in this Form.
    public func place(_ v: SIMD3<Float>, normal: SIMD3<Float>, in frame: PetFormFrame) -> SIMD3<Float> {
        if self == .body { return v }
        let c = frame.centre, r = frame.radius, g = frame.ground
        let p = v - c, length = simd_length(p)
        let dir = length > 1e-5 ? p / length : (simd_length(normal) > 1e-5 ? simd_normalize(normal) : SIMD3<Float>(0, 1, 0))
        var out: SIMD3<Float>
        switch self {
        case .body:
            return v
        case .ball:
            // Exactly on the ball: nothing else applies.
            return c + dir * r
        case .dot:
            return SIMD3<Float>(0, g + r * 0.25, 0) + dir * (r * 0.25)
        case .sleepingCloud:
            out = [v.x * 1.15, g + (v.y - g) * 0.55, v.z * 1.05]
        case .parachute:
            let rim = c.y + 0.15 * r
            let height = dir.y >= 0 ? dir.y * r * 0.95 : dir.y * r * 0.12
            out = [dir.x * r * 1.4, rim + height, dir.z * r * 1.12]
        case .balloon:
            out = c + [0, 0.3 * r, 0] + dir * r * SIMD3<Float>(0.95, 1.12, 0.95)
            // A little knot at the bottom.
            if dir.y < -0.85 { let pinch = 1 - (-dir.y - 0.85) / 0.15 * 0.6; out.x *= pinch; out.z *= pinch }
        case .wings:
            let side = Self.smooth(0.35, 0.9, abs(dir.x))
            out = [v.x * (1 + 0.7 * side), v.y + (c.y + 0.15 * r - v.y) * 0.45 * side, v.z * (1 - 0.55 * side)]
        case .spring:
            let up = (v.y - g) * 1.15
            let ring = 0.85 + 0.05 * sin(up * 10)
            out = [v.x * ring, g + up, v.z * ring]
        case .droplet:
            out = c + dir * r
            if dir.y > 0 { let narrow = 1 - 0.8 * pow(dir.y, 1.5); out.x = c.x + dir.x * r * narrow; out.z = c.z + dir.z * r * narrow; out.y = c.y + dir.y * r * 1.3 }
        case .umbrella:
            // A drooping dome, a thin handle, and a small body under it.
            let h = (dir.x * dir.x + dir.z * dir.z).squareRoot()
            let ax = h > 1e-5 ? dir.x / h : 0, az = h > 1e-5 ? dir.z / h : 0
            let rim = c.y + 0.05 * r, stalk = 0.09 * r, small = 0.4 * r, joint = asin(stalk / small)
            let radius: Float, y: Float
            if dir.y > 0.1 {
                let phi = (dir.y - 0.1) / 0.9 * .pi / 2
                radius = 1.45 * r * cos(phi); y = rim + 0.85 * r * sin(phi)
            } else if dir.y > -0.05 {
                let u = (0.1 - dir.y) / 0.15
                radius = 1.45 * r + (stalk - 1.45 * r) * u; y = rim + 0.06 * r * u
            } else if dir.y > -0.35 {
                let u = (-0.05 - dir.y) / 0.3
                radius = stalk; y = rim + 0.06 * r + (g + small + small * cos(joint) - rim - 0.06 * r) * u
            } else {
                let phi = joint + (.pi - joint) * (-0.35 - dir.y) / 0.65
                radius = small * sin(phi); y = g + small + small * cos(phi)
            }
            out = [ax * radius, y, az * radius * 0.85]
        case .hammock:
            let x = Self.fit(v.x * 1.8)
            let sag = 0.22 * r * (1 - (x / 1.6) * (x / 1.6))
            out = [x, c.y - 0.1 * r + (v.y - c.y) * 0.35 - sag, v.z * 0.8]
        case .capsule:
            let q = p.x * p.x * p.x * p.x + p.y * p.y * p.y * p.y + p.z * p.z * p.z * p.z
            let box = length > 1e-5 ? p / pow(q, 0.25) : SIMD3<Float>(0, 1, 0)
            out = SIMD3<Float>(0, g + 0.8 * r, 0) + box * r * SIMD3<Float>(1.15, 0.8, 0.75)
        case .paperPlane:
            let x = Self.fit(v.x * 1.3)
            let taper = 0.25 + 0.75 * (1 - (x + 1.6) / 3.2)
            let z = v.z * taper * 1.2
            out = [x, c.y + (v.y - c.y) * 0.18 + abs(z) * 0.35, z]
        case .shell:
            out = [dir.x * r * 1.12, max(c.y + dir.y * r * 0.9, g + 0.06), dir.z * r * 1.12]
        case .ghost:
            out = c + dir * r * SIMD3<Float>(0.85, 1, 0.85)
            if dir.y < 0 {
                let k = -dir.y
                out.y = c.y + dir.y * r * 0.9 + 0.08 * r * k * sin(atan2(dir.z, dir.x) * 6)
                out.x = c.x + dir.x * r * 0.85 * (1 + 0.3 * k); out.z = c.z + dir.z * r * 0.85 * (1 + 0.3 * k)
            }
        case .spaceship:
            out = c + SIMD3<Float>(dir.x * r * 1.5, dir.y * r * 0.3, dir.z * r * 1.3)
            if dir.y > 0.55 { out.y += (dir.y - 0.55) / 0.45 * 0.45 * r }
        case .climber:
            out = [v.x * 0.78, g + (v.y - g) * 1.08, v.z * 0.88]
        }
        // Never through the Ledge, never out of the picture.
        out.x = Self.fit(out.x)
        out.y = min(max(out.y, g), 1.65)
        return out
    }

    /// Where the face goes in this Form, for the face's point `v` on the plain body.
    public func faceAt(_ v: SIMD3<Float>, in frame: PetFormFrame) -> SIMD3<Float> {
        // Under the umbrella, the face is on the small body, not on the handle.
        if self == .umbrella { return [0, frame.ground + 0.4 * frame.radius, 0.4 * frame.radius * 0.85] }
        // The narrower front is rounder: a little further out, so that the smile stays on the fur.
        return place(v, normal: [0, 0, 1], in: frame) + (self == .climber ? [0, 0, 0.07 * frame.radius] : .zero)
    }

    /// How large the face is in this Form.
    public var faceScale: Float {
        switch self {
        case .body, .sleepingCloud: 1
        case .ball: 0.72
        case .dot: 0.32
        case .parachute, .capsule, .shell: 0.8
        case .climber: 0.88
        case .balloon, .ghost: 0.9
        case .wings, .spring: 0.85
        case .droplet, .hammock: 0.75
        case .umbrella: 0.6
        case .paperPlane: 0.55
        case .spaceship: 0.7
        }
    }

    /// Whether the round hands and feet stay out in this Form.
    public var showsLimbs: Bool { [.body, .parachute, .spring, .umbrella, .climber].contains(self) }

    /// How far this Form moves the body, 0…1: a larger change deforms for longer.
    public var reach: Double {
        switch self {
        case .body: 0
        case .sleepingCloud, .spring, .climber: 0.4
        case .balloon, .capsule, .shell, .ghost: 0.5
        case .ball, .droplet: 0.6
        case .wings, .hammock: 0.7
        case .parachute, .umbrella, .spaceship: 0.8
        case .paperPlane: 0.9
        case .dot: 1
        }
    }

    /// Wide points come in softly toward the picture's edge.
    static func fit(_ x: Float) -> Float {
        let edge: Float = 1.2, room: Float = 0.38
        guard abs(x) > edge else { return x }
        return (x < 0 ? -1 : 1) * (edge + room * tanh((abs(x) - edge) / room))
    }

    static func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// How much of the new Form shows over time: a small squash away first (prepare, 0.12 s), the change (0.25–0.45 s),
/// a bounce past it, and settling. Going back is the same timeline toward the body.
public struct PetFormTimeline: Sendable, Equatable {
    public let from: PetForm, to: PetForm
    public let duration: Double
    private let reduceMotion: Bool
    private let deform: Double

    static let prepare = 0.12, settle = 0.3, anticipation = 0.12, overshoot = 0.12

    public init(from: PetForm, to: PetForm, reduceMotion: Bool = false) {
        self.from = from; self.to = to; self.reduceMotion = reduceMotion
        deform = 0.25 + 0.2 * max(from.reach, to.reach)
        duration = reduceMotion ? 0.25 : Self.prepare + deform + Self.settle
    }

    /// 0 shows `from`, 1 shows `to`; below 0 and above 1 are the squash before and the bounce after.
    public func weight(at t: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= duration { return 1 }
        if reduceMotion { return t / duration }
        if t < Self.prepare { return -Self.anticipation * sin(.pi * t / Self.prepare) }
        let u = (t - Self.prepare) / deform
        if u < 1 { return (1 + Self.overshoot) * (1 - pow(1 - u, 3)) }
        let v = (t - Self.prepare - deform) / Self.settle
        return 1 + Self.overshoot * (1 - v) * (1 - v) * cos(3 * .pi * v)
    }
}
