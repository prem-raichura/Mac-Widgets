import Foundation

/// Colours, art and movement for the Vibe area, the desktop and the widgets. `none` leaves everything as it is.
public enum VibeTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case none, snow

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .none: "None"
        case .snow: "Snow"
        }
    }

    /// The shades that can be behind text, from the sky down to the ground. They are dark in light mode too.
    public var shadesBehindText: [UInt32] {
        switch self {
        case .none: []
        case .snow: [0x0E1430, 0x1B2547, 0x2A3560, 0x263157, 0x323F6B]
        }
    }
}

public struct VibeSettings: Codable, Equatable, Sendable {
    public enum Place: String, Codable, CaseIterable, Sendable { case app, desktop, saver, widgets }

    public static let intensityRange = 0.3...1.0

    public var theme = VibeTheme.none
    public var places: Set<Place> = [.app, .widgets]
    /// How much falls, from a few flakes to a lot.
    public var intensity = 0.6
    public var movesOnBattery = false

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = VibeSettings()
        theme = values.value(.theme, or: standard.theme)
        places = values.value(.places, or: nil as [String]?).map { Set($0.compactMap(Place.init)) } ?? standard.places
        let range = Self.intensityRange
        intensity = min(range.upperBound, max(range.lowerBound, values.value(.intensity, or: standard.intensity)))
        movesOnBattery = values.value(.movesOnBattery, or: standard.movesOnBattery)
    }

    public func shows(_ place: Place) -> Bool { theme != .none && places.contains(place) }

    /// Without a theme, the first switch starts the snow in that one place only.
    public mutating func set(_ place: Place, shown: Bool) {
        if shown, theme == .none {
            theme = .snow
            places = [place]
        } else if shown {
            places.insert(place)
        } else {
            places.remove(place)
        }
    }
}

/// The same numbers for the same seed, so that a widget keeps its picture when macOS draws it again.
public struct SeededNumbers: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}

/// Flakes at rest, spread over a picture. Every day has its own.
public struct SnowField: Equatable, Sendable {
    /// All values go from 0 to 1.
    public struct Flake: Equatable, Sendable {
        public let x, y, size, opacity: Double
    }

    public let flakes: [Flake]

    public init(day: Day, count: Int) {
        var numbers = SeededNumbers(seed: UInt64(Day.earliest.days(to: day)))
        flakes = (0..<count).map { _ in
            // Most flakes are small and faint, as if they were further away.
            let near = pow(Double.random(in: 0...1, using: &numbers), 2)
            return Flake(x: .random(in: 0...1, using: &numbers), y: .random(in: 0...1, using: &numbers),
                         size: near, opacity: 0.25 + near * 0.6)
        }
    }
}
