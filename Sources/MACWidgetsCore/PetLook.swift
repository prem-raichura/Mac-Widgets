import Foundation
import simd

/// Nimbus's colours. Each look belongs to a mood or a kind of weather.
public enum PetLook: String, Codable, CaseIterable, Identifiable, Sendable {
    case pearl, sunset, storm, rain, night, snow

    public var id: String { rawValue }
    public var name: String { rawValue.capitalized }

    public enum Extra: Sendable { case none, lightning, rainbow, stars, snow }

    public var base: SIMD3<Float> {
        switch self {
        case .pearl: [0.97, 0.96, 1.0]
        case .sunset: [1.0, 0.66, 0.74]
        case .storm: [0.8, 0.8, 0.88]
        case .rain: [0.7, 0.82, 1.0]
        case .night: [0.35, 0.37, 0.7]
        case .snow: [0.9, 0.95, 1.0]
        }
    }
    /// The colour of the parts turned away from the light.
    public var shade: SIMD3<Float> {
        switch self {
        case .pearl: [0.82, 0.82, 0.96]
        case .sunset: [0.95, 0.45, 0.65]
        case .storm: [0.5, 0.5, 0.66]
        case .rain: [0.45, 0.6, 1.0]
        case .night: [0.25, 0.27, 0.55]
        case .snow: [0.68, 0.8, 1.0]
        }
    }
    /// The glow at the edges, where the light comes through.
    public var glow: SIMD3<Float> {
        switch self {
        case .pearl: [0.85, 0.72, 1.0]
        case .sunset: [1.0, 0.55, 0.12]
        case .storm: [0.65, 0.45, 1.0]
        case .rain: [0.25, 0.55, 1.0]
        case .night: [0.5, 0.55, 1.0]
        case .snow: [0.45, 0.78, 1.0]
        }
    }
    public var iris: (inner: SIMD3<Float>, outer: SIMD3<Float>) {
        switch self {
        case .pearl: ([0.55, 0.45, 1], [0.12, 0.1, 0.3])
        case .sunset: ([1, 0.7, 0.3], [0.45, 0.2, 0.15])
        case .storm: ([0.75, 0.75, 0.85], [0.25, 0.25, 0.32])
        case .rain: ([0.35, 0.55, 1], [0.08, 0.12, 0.35])
        case .night: ([0.5, 0.5, 1], [0.1, 0.1, 0.3])
        case .snow: ([0.45, 0.7, 1], [0.1, 0.2, 0.4])
        }
    }
    public var extra: Extra {
        switch self {
        case .pearl, .sunset: .none
        case .storm: .lightning
        case .rain: .rainbow
        case .night: .stars
        case .snow: .snow
        }
    }

    /// Asleep is night; a scare is a storm; joy is a sunset; then the weather; the evening glows; otherwise pearl.
    public static func automatic(_ s: PetSignals, action: PetActivity) -> PetLook {
        if [.sleep, .nap].contains(action) || s.isNight { return .night }
        if [.surprised, .dizzy].contains(action) { return .storm }
        if [.party, .cheer, .clap, .rainbow].contains(action) { return .sunset }
        switch s.weather {
        case .rain: return .rain
        case .snow: return .snow
        case .clear: break
        }
        return (18..<21).contains(s.hour) ? .sunset : .pearl
    }
}

/// Nimbus's body: a wide cloud, or one chubby snowball with ear muffs.
public enum PetShape: String, Codable, CaseIterable, Identifiable, Sendable {
    case cloud, snowball

    public var id: String { rawValue }
    public var name: String { self == .cloud ? "Cloud" : "Snowball" }

    /// Overlapping balls (centre, radius) that melt into one smooth body.
    public var puffs: [(SIMD3<Float>, Float)] {
        var random = PuffRandom(state: 11)
        switch self {
        case .cloud:
            var puffs: [(SIMD3<Float>, Float)] = [([0, 0.02, 0.22], 0.66)]
            for i in 0..<9 {
                let x = Float(i) / 8 * 2.3 - 1.15, y = -0.22 + random.next() * 0.05, z = -0.1 + random.next() * 0.2
                puffs.append(([x, y, z], 0.33 + random.next() * 0.08))
            }
            for (x, y, r) in [(-0.7, 0.18, 0.45), (0.72, 0.16, 0.43), (-0.3, 0.55, 0.5), (0.3, 0.6, 0.52), (0.0, 0.8, 0.38), (-1.0, 0.0, 0.34),
                              (1.02, 0.0, 0.33)] as [(Float, Float, Float)] {
                puffs.append(([x, y, -0.15 + random.next() * 0.15], r))
            }
            return puffs
        case .snowball:
            let centre: SIMD3<Float> = [0, 0.05, 0], radius: Float = 0.86
            var puffs: [(SIMD3<Float>, Float)] = [(centre, radius)]
            for _ in 0..<14 {
                let around = random.next() * .pi * 2, down = random.next() * .pi * 0.9 + 0.05
                let d: SIMD3<Float> = [cos(around) * sin(down), cos(down), sin(around) * sin(down) * 0.7 + 0.15]
                puffs.append((centre + d * radius * 0.78, radius * (0.32 + random.next() * 0.14)))
            }
            return puffs
        }
    }
    /// The height of the eyes' middle, and how large the face is.
    public var faceY: Float { self == .cloud ? 0.02 : 0.22 }
    public var faceScale: Float { self == .cloud ? 1 : 0.9 }
    public var hands: [SIMD3<Float>] { self == .cloud ? [[-1.22, -0.12, 0.3], [1.22, -0.12, 0.3]] : [[-0.98, -0.1, 0.25], [0.98, -0.1, 0.25]] }
    public var feet: [SIMD3<Float>] { self == .cloud ? [[-0.38, -0.66, 0.42], [0.38, -0.66, 0.42]] : [[-0.34, -0.84, 0.36], [0.34, -0.84, 0.36]] }
    public var handRadius: Float { self == .cloud ? 0.16 : 0.17 }

    /// A snowball when it is cold or snowy, or with the snow theme; otherwise a cloud.
    public static func automatic(_ s: PetSignals) -> PetShape {
        s.snowTheme || s.weather == .snow || (s.temperature.map { $0 < 2 } ?? false) ? .snowball : .cloud
    }
}

/// The small generator the approved drawing was made with, so the shapes stay exactly as chosen.
private struct PuffRandom {
    var state: UInt64
    mutating func next() -> Float {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Float((state >> 33) % 10_000) / 10_000
    }
}
