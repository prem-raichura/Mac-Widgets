/// A season by day, for light mode (D-049). Skies, festivals and retro pictures are nights or rooms and stay dark.
public struct Daylight: Equatable, Sendable {
    /// Three for the sky from top to bottom, then the hill behind and the hill in front, as in `SnowScene.shades`.
    public let shades: [UInt32]
    /// Trunks and firs.
    public let wood: UInt32
    /// What falls: flakes, petals, drops or leaves.
    public let marks: [UInt32]
    /// Lies over the picture where words stand on it: just enough for the small grey ones, wherever they are.
    public let mist: RGBA

    private init(_ shades: [UInt32], wood: UInt32, marks: [UInt32]) {
        self.shades = shades
        self.wood = wood
        self.marks = marks
        let grounds = shades.map { RGBA(hex: $0) }, words = ColorToken.textSecondary.value(dark: false)
        let share = (0...100).map { Double($0) / 100 }.first { share in
            grounds.allSatisfy { ground in
                let misty = RGBA(hex: 0xF6F9FD, alpha: share).over(ground)
                return RGBA.contrast(words.over(misty), misty) >= 4.5
            }
        }
        mist = RGBA(hex: 0xF6F9FD, alpha: share ?? 1)
    }

    /// The darkest thing that can pass behind glass over the misty picture.
    public var darkest: RGBA {
        ([mist.over(RGBA(hex: wood))] + marks.map { RGBA(hex: $0) }).min { $0.luminance < $1.luminance }!
    }

    fileprivate static let snow = Daylight([0xB9C9E4, 0xD4DEEF, 0xEEF3FA, 0xC3D1E8, 0xF8FAFD], wood: 0x93A7C8, marks: [0xFFFFFF])
    fileprivate static let blossoms = Daylight([0xF3C6D3, 0xF7DAE3, 0xFBEEF2, 0xEFC3D0, 0xE8B4C4], wood: 0xB58593, marks: [0xE58FA8, 0xEFA9BC])
    fileprivate static let leaves = Daylight([0xEFC09A, 0xF3D3B6, 0xF7E6D2, 0xEAC09B, 0xE2B084], wood: 0xB08260, marks: [0xD97B4F, 0xD99A3F, 0xC76C52])
    fileprivate static let rain = Daylight([0x8E9FB6, 0xB1BECF, 0xD4DCE8, 0xA9B7CA, 0x9DADC3], wood: 0x7F92AE, marks: [0x5C78A8])
}

public extension VibeTheme {
    var daylight: Daylight? {
        switch self {
        case .snow: .snow
        case .blossoms: .blossoms
        case .leaves: .leaves
        case .rain: .rain
        default: nil
        }
    }
}
