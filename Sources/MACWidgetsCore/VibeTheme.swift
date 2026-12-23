import Foundation

/// Colours, art and movement for the Vibe area, the desktop and the widgets. `none` leaves everything as it is.
public enum VibeTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case none, blossoms, rain, leaves, snow, automatic
    case stars, aurora, sunset
    /// Retro: a turntable, a cassette, an 8-bit landscape. Song covers match them.
    case vinyl, cassette, pixel
    /// Festival themes are shown only on their days, with Festivals switched on; never chosen as an everyday theme.
    case christmas, newYear, diwali, holi, ganeshChaturthi, navratri, rakshaBandhan

    /// The themes the owner can choose for every day.
    public static let everyday: [VibeTheme] = allCases.filter { $0.festival == nil }

    public var isRetro: Bool { [.vinyl, .cassette, .pixel].contains(self) }

    /// The festival this theme belongs to.
    public var festival: Festival? { Festival(rawValue: rawValue) }

    /// The sky has its own colours. Preserve the owner's seasonal wallpaper choice for later.
    public var skyPalette: SnowScene? {
        switch self {
        case .stars: .night
        case .aurora: .aurora
        case .sunset: .dawn
        // Retro and festivals have dark skies too, so text on them stays readable.
        case .vinyl: .dusk
        case .cassette: .dawn
        case .pixel: .night
        case .christmas, .newYear, .navratri: .night
        case .diwali: .dusk
        case .ganeshChaturthi: .forest
        case .holi: .aurora
        case .rakshaBandhan: .dawn
        default: nil
        }
    }

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .none: "None"
        case .snow: "Snow"
        case .blossoms: "Blossoms"
        case .rain: "Rain"
        case .leaves: "Leaves"
        case .automatic: "Automatic"
        case .stars: "Stars"
        case .aurora: "Northern lights"
        case .sunset: "Sunset"
        case .vinyl: "Vinyl"
        case .cassette: "Cassette"
        case .pixel: "Pixel"
        case .christmas, .newYear, .diwali, .holi, .ganeshChaturthi, .navratri, .rakshaBandhan: festival!.name
        }
    }
}

/// The pictures of the snow theme.
public enum SnowScene: String, Codable, CaseIterable, Identifiable, Sendable {
    case dusk, night, dawn, aurora, forest

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .dusk: "Dusk"
        case .night: "Starry night"
        case .dawn: "Dawn"
        case .aurora: "Northern lights"
        case .forest: "Forest"
        }
    }

    /// Three for the sky from top to bottom, then the hill behind and the hill in front. Text can be on any
    /// of them, so they are dark in light mode too. Night mist, with a breath of dusk blue, peach, teal or fir (D-032).
    public var shades: [UInt32] {
        switch self {
        case .dusk: [0x111621, 0x1C2739, 0x2A3751, 0x26334B, 0x33415D]
        case .night: [0x06070C, 0x0D111B, 0x161E2C, 0x131926, 0x1E283A]
        case .dawn: [0x181A28, 0x312A3D, 0x523545, 0x342E42, 0x443A4E]
        case .aurora: [0x09121A, 0x10222D, 0x1A3943, 0x162F39, 0x23434D]
        case .forest: [0x0E191E, 0x17282C, 0x233836, 0x1A2D2E, 0x2D4543]
        }
    }

    /// The brightest place of the picture besides stars and flakes: the moon's and the sun's glow and the northern lights.
    public var brightest: RGBA {
        switch self {
        case .dusk: RGBA(hex: 0x33415D)
        case .night: RGBA(hex: 0x4A5468)
        case .dawn: RGBA(hex: 0xB0766A)
        case .aurora: RGBA(hex: 0x5F8F9A)
        case .forest: RGBA(hex: 0x2D4543)
        }
    }
}

public struct VibeSettings: Codable, Equatable, Sendable {
    public enum Hemisphere: String, Codable, Sendable { case north, south }
    public enum Place: String, Codable, CaseIterable, Sendable { case app, desktop, saver, widgets, wallpaper }

    public static let intensityRange = 0.3...1.0

    public var theme = VibeTheme.none
    public var hemisphere = Hemisphere.north
    public var scene = SnowScene.dusk
    /// Widgets stay crystal glass until somebody wants the theme there too (D-050).
    public var places: Set<Place> = [.app]
    /// The version whose first places these were. Before 3.0 widgets had the theme without being asked.
    private var placesSince = 3
    /// Density of seasonal particles or brightness of the moving sky.
    public var intensity = 0.6
    public var movesOnBattery = false
    /// Festival themes on their days (off until the owner switches them on), for the festivals ticked.
    public var festivals = false
    public var festivalChoices = Set(Festival.allCases)

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = VibeSettings()
        theme = values.value(.theme, or: standard.theme)
        hemisphere = values.value(.hemisphere, or: standard.hemisphere)
        scene = values.value(.scene, or: standard.scene)
        places = values.value(.places, or: nil as [String]?).map { Set($0.compactMap(Place.init)) } ?? standard.places
        if values.value(.placesSince, or: 0) < 3 { places.remove(.widgets) }
        let range = Self.intensityRange
        intensity = min(range.upperBound, max(range.lowerBound, values.value(.intensity, or: standard.intensity)))
        movesOnBattery = values.value(.movesOnBattery, or: standard.movesOnBattery)
        festivals = values.value(.festivals, or: standard.festivals)
        festivalChoices = values.value(.festivalChoices, or: nil as [String]?).map { Set($0.compactMap(Festival.init)) } ?? standard.festivalChoices
    }

    /// Use the date of the picture, including future widget entries. Never replace the saved choice.
    public func theme(on day: Day) -> VibeTheme {
        if festivals, let today = Festival.on(day), festivalChoices.contains(today.festival) { return today.festival.theme }
        return ownTheme(on: day)
    }

    /// The owner's own theme on `day`, without festivals: the season for Automatic.
    private func ownTheme(on day: Day) -> VibeTheme {
        guard theme == .automatic else { return theme }
        let month = (day.month - 1 + (hemisphere == .south ? 6 : 0)) % 12 + 1
        switch month {
        case 3...5: return .blossoms
        case 6...8: return .rain
        case 9...11: return .leaves
        default: return .snow
        }
    }

    /// Automatic follows the season and the festivals (D-023). Turning it off keeps the picture the owner is looking at.
    public mutating func setAutomatic(_ enabled: Bool, on day: Day) {
        theme = enabled ? .automatic : ownTheme(on: day)
        if enabled { setAllFestivals(true) }
    }

    /// Whether a place can show a theme at all (with Festivals on, also on festival days only).
    public func shows(_ place: Place) -> Bool { (theme != .none || festivals) && places.contains(place) }

    /// Whether a place shows a theme on `day`.
    public func shows(_ place: Place, on day: Day) -> Bool { theme(on: day) != .none && places.contains(place) }

    /// Where a theme shows, also before one is chosen.
    public mutating func set(_ place: Place, shown: Bool) {
        if shown { places.insert(place) } else { places.remove(place) }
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
