import Foundation

/// What the screen saver shows. At first nothing personal, because everybody near a locked Mac can read it.
public struct LockScreenSettings: Codable, Equatable, Sendable {
    /// More would be too small to read from a distance.
    public static let limit = 4

    public var showsClock = true
    /// In the order in which they were chosen.
    public private(set) var widgets: [StudioKind] = []
    /// `none` is plain black.
    public var theme = VibeTheme.snow
    public var scene = SnowScene.night

    public var isFull: Bool { widgets.count >= Self.limit }

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = LockScreenSettings()
        showsClock = values.value(.showsClock, or: standard.showsClock)
        theme = values.value(.theme, or: standard.theme)
        scene = values.value(.scene, or: standard.scene)
        values.value(.widgets, or: [String]()).compactMap(StudioKind.init).forEach { set($0, shown: true) }
    }

    public mutating func set(_ kind: StudioKind, shown: Bool) {
        if !shown {
            widgets.removeAll { $0 == kind }
        } else if !isFull, !widgets.contains(kind) {
            widgets.append(kind)
        }
    }
}
