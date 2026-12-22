import Foundation

/// The text size setting (D-041): multiplies every type size and line height.
public enum TextSize: Double, CaseIterable, Sendable, Codable {
    case smaller = 0.9, standard = 1.0, larger = 1.15, largest = 1.3
}

public enum FontWeightToken: Sendable {
    case regular, medium, semibold, bold
}

/// The type scale (DESIGN/06 §3), in SF Pro Rounded.
public enum TypeToken: CaseIterable, Sendable {
    case display, title, headline, body, callout, caption, chip, button

    public var size: Double {
        switch self {
        case .display: 30
        case .title: 22
        case .headline: 15
        case .body, .button: 13
        case .callout: 12
        case .caption, .chip: 11
        }
    }

    public var lineHeight: Double {
        switch self {
        case .display: 38
        case .title: 28
        case .headline: 20
        case .body, .button: 18
        case .callout: 16
        case .caption, .chip: 14
        }
    }

    public var weight: FontWeightToken {
        switch self {
        case .display, .title, .chip: .bold
        case .headline, .button: .semibold
        case .caption: .medium
        case .body, .callout: .regular
        }
    }

    public func size(_ textSize: TextSize) -> Double { size * textSize.rawValue }
    public func lineHeight(_ textSize: TextSize) -> Double { lineHeight * textSize.rawValue }
}

/// The 4 pt spacing steps.
public enum SpaceToken: Double, CaseIterable, Sendable {
    case s1 = 4, s2 = 8, s3 = 12, s4 = 16, s5 = 20, s6 = 24, s8 = 32, s10 = 40, s12 = 48
}

/// Corner radii; `pill` is fully round.
public enum RadiusToken: Double, CaseIterable, Sendable {
    case pill = 999, control = 11, row = 10, tile = 14, sheet = 18
}

/// The blue at the top of a Live page's hero, which runs out towards its bottom (D-021). Only primary and secondary text
/// stay readable on it.
public enum HeroWash {
    public static let strength = 0.14
}

/// SF Symbol sizes (D-016).
public enum IconSize: Double, CaseIterable, Sendable {
    case row = 13, sidebar = 15, tile = 17
}

public struct DesignShadow: Equatable, Sendable {
    public var y: Double, blur: Double, color: RGBA

    public init(y: Double, blur: Double, color: RGBA) {
        self.y = y; self.blur = blur; self.color = color
    }
}

/// Elevation (DESIGN/06 §6): the same offsets in dark, with black at 2.5 times the opacity.
public enum Elevation: Int, CaseIterable, Sendable {
    case e0, e1, e2, e3, e4

    public func shadow(dark: Bool) -> DesignShadow? {
        let values: (y: Double, blur: Double, light: Double, dark: Double)? = switch self {
        case .e0: nil
        case .e1: (3, 10, 0.12, 0.30)
        case .e2: (12, 30, 0.16, 0.40)
        case .e3: (16, 34, 0.18, 0.45)
        case .e4: (10, 22, 0.20, 0.50)
        }
        guard let values else { return nil }
        let color = dark ? RGBA(hex: 0x000000, alpha: values.dark) : RGBA(hex: 0x283246, alpha: values.light)
        return DesignShadow(y: values.y, blur: values.blur, color: color)
    }
}

public struct SpringToken: Equatable, Sendable {
    public var response: Double, damping: Double

    public init(response: Double, damping: Double) {
        self.response = response; self.damping = damping
    }
}

/// The springs of "Springy and alive" (D-036).
public enum MotionToken: CaseIterable, Sendable {
    case pop, arrive, press, release

    public var spring: SpringToken {
        switch self {
        case .pop: SpringToken(response: 0.42, damping: 0.72)
        case .arrive: SpringToken(response: 0.48, damping: 0.78)
        case .press: SpringToken(response: 0.18, damping: 0.70)
        case .release: SpringToken(response: 0.35, damping: 0.80)
        }
    }

    /// Low Power Mode shortens every spring to 70% of its time (D-043).
    public func spring(lowPower: Bool) -> SpringToken {
        lowPower ? SpringToken(response: spring.response * 0.7, damping: spring.damping) : spring
    }
}

public enum MotionTiming {
    public static let exit = 0.22
    public static let stagger = 0.05
    public static let staggerCap = 5
    public static let reducedFade = 0.15
    public static let fogClear = 0.4

    /// How long row `index` waits before it arrives: 0.05 s apart, capped at the 6th row; none under Low Power or Reduce Motion.
    public static func staggerDelay(index: Int, lowPower: Bool, reduceMotion: Bool) -> Double {
        guard !lowPower, !reduceMotion else { return 0 }
        return Double(min(max(index, 0), staggerCap)) * stagger
    }
}
