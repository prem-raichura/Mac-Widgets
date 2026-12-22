import Foundation

/// A colour as plain numbers (sRGB, each part 0...1), so the redesign's colour rules test without SwiftUI.
public struct RGBA: Equatable, Sendable {
    public var red: Double, green: Double, blue: Double, alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
    }

    public init(hex: UInt32, alpha: Double = 1) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, alpha: alpha)
    }

    /// The colour as 0xRRGGBB, each part rounded; the alpha is left out.
    public var hex: UInt32 {
        func part(_ value: Double) -> UInt32 { UInt32((min(max(value, 0), 1) * 255).rounded()) }
        return part(red) << 16 | part(green) << 8 | part(blue)
    }

    public func opacity(_ alpha: Double) -> RGBA { RGBA(red: red, green: green, blue: blue, alpha: alpha) }

    /// This colour painted over `backdrop` (normal blending). An opaque backdrop gives an opaque result.
    public func over(_ backdrop: RGBA) -> RGBA {
        let outAlpha = alpha + backdrop.alpha * (1 - alpha)
        guard outAlpha > 0 else { return RGBA(red: 0, green: 0, blue: 0, alpha: 0) }
        func mix(_ top: Double, _ bottom: Double) -> Double { (top * alpha + bottom * backdrop.alpha * (1 - alpha)) / outAlpha }
        return RGBA(red: mix(red, backdrop.red), green: mix(green, backdrop.green), blue: mix(blue, backdrop.blue), alpha: outAlpha)
    }

    /// WCAG relative luminance of the red, green and blue parts.
    public var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// WCAG contrast ratio between two colours (1 to 21). Alpha is ignored: composite first with `over`.
    public static func contrast(_ a: RGBA, _ b: RGBA) -> Double {
        let lighter = max(a.luminance, b.luminance), darker = min(a.luminance, b.luminance)
        return (lighter + 0.05) / (darker + 0.05)
    }
}

/// The redesign's named colours (DESIGN/06_DESIGN_SYSTEM.md), in light and dark.
public enum ColorToken: CaseIterable, Sendable {
    case brandBlue, brandPeach, textPrimary, textSecondary, onAccent, onLift, urgent, warning, base
    case buttonTop, buttonBottom, destructiveTop, destructiveBottom
    /// Red used as text (error lines): a shade deeper than `urgent` so it reaches 4.5:1 on every glass level.
    case urgentText

    /// The colour under every appearance setting: high-contrast glass makes secondary text darker (D-041).
    public func value(in appearance: DesignAppearance) -> RGBA {
        let plain = value(dark: appearance.dark)
        guard self == .textSecondary, appearance.highContrastGlass else { return plain }
        return plain.opacity(appearance.dark ? 0.90 : 0.88)
    }

    public func value(dark: Bool) -> RGBA {
        let (light, night): (UInt32, UInt32) = switch self {
        case .brandBlue: (0x4A6A9A, 0x8FA9D6)
        case .brandPeach: (0xE0916B, 0xF0A582)
        case .textPrimary, .textSecondary: (0x26303D, 0xE6EBF3)
        case .onAccent: (0xFFFFFF, 0x141A24)
        case .onLift: (0x141A24, 0x141A24)
        case .urgent: (0xB8483A, 0xE0705F)
        case .warning: (0xE2A33E, 0xE3B25A)
        case .base: (0xE6EAF0, 0x121722)
        case .buttonTop: (0x52729F, 0x9AB2DC)
        case .buttonBottom: (0x46659A, 0x86A0CF)
        case .destructiveTop: (0xC05244, 0xE57D6D)
        case .destructiveBottom: (0xB8483A, 0xE0705F)
        case .urgentText: (0xB04537, 0xE68676)
        }
        return RGBA(hex: dark ? night : light, alpha: self == .textSecondary ? 0.72 : 1)
    }
}
