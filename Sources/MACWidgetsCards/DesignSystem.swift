import AppKit
import MACWidgetsCore
import SwiftUI

// SwiftUI helpers for the redesign's tokens (DESIGN/06_DESIGN_SYSTEM.md). The values and rules live in MACWidgetsCore.

public extension Color {
    init(_ rgba: RGBA) {
        self.init(.sRGB, red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }

    /// For translucent fills: shows `rgba` on screen as designed, see `GlassMaterial.drawn`.
    static func fill(_ rgba: RGBA, dark: Bool) -> Color { Color(GlassMaterial.drawn(rgba, dark: dark)) }

    static func token(_ token: ColorToken, dark: Bool) -> Color { Color(token.value(dark: dark)) }

    /// The colour under every appearance setting (high-contrast glass darkens secondary text).
    static func token(_ token: ColorToken, in appearance: DesignAppearance) -> Color { Color(token.value(in: appearance)) }
}

private struct TextSizeKey: EnvironmentKey { static let defaultValue = TextSize.standard }
private struct HighContrastGlassKey: EnvironmentKey { static let defaultValue = false }
private struct LowPowerKey: EnvironmentKey { static let defaultValue = false }
private struct SeenKey: EnvironmentKey { static let defaultValue = true }
private struct BackdropKey: EnvironmentKey { static let defaultValue: RGBA? = nil }
private struct AppearanceOverrideKey: EnvironmentKey { static let defaultValue: DesignAppearance? = nil }

public extension EnvironmentValues {
    /// The person's text size setting (D-041).
    var designTextSize: TextSize {
        get { self[TextSizeKey.self] }
        set { self[TextSizeKey.self] = newValue }
    }

    /// The app's own high-contrast glass setting (D-041), separate from the system's Increase Contrast.
    var highContrastGlass: Bool {
        get { self[HighContrastGlassKey.self] }
        set { self[HighContrastGlassKey.self] = newValue }
    }

    /// Whether Low Power Mode is on; the app sets it from ProcessInfo.
    var designLowPower: Bool {
        get { self[LowPowerKey.self] }
        set { self[LowPowerKey.self] = newValue }
    }

    /// Whether anybody can see the window. What moves every second rests while nobody can.
    var designIsSeen: Bool {
        get { self[SeenKey.self] }
        set { self[SeenKey.self] = newValue }
    }

    /// The wallpaper colour behind a surface, when known, so glass can keep text readable over it.
    var designBackdrop: RGBA? {
        get { self[BackdropKey.self] }
        set { self[BackdropKey.self] = newValue }
    }

    /// Replaces every appearance setting at once; for the design gallery and previews only.
    var designAppearanceOverride: DesignAppearance? {
        get { self[AppearanceOverrideKey.self] }
        set { self[AppearanceOverrideKey.self] = newValue }
    }

    /// The appearance glass and colours follow: the override if set, otherwise the system and the app's settings.
    var designAppearance: DesignAppearance {
        designAppearanceOverride ?? DesignAppearance(
            dark: colorScheme == .dark, reduceTransparency: accessibilityReduceTransparency,
            increaseContrast: colorSchemeContrast == .increased, highContrastGlass: highContrastGlass, lowPower: designLowPower)
    }
}

public extension Font {
    static func token(_ token: TypeToken, textSize: TextSize) -> Font {
        let weight: Font.Weight = switch token.weight {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        }
        return .system(size: token.size(textSize), weight: weight, design: .rounded).monospacedDigit()
    }
}

private struct DesignTypeModifier: ViewModifier {
    let token: TypeToken
    @Environment(\.designTextSize) private var textSize

    func body(content: Content) -> some View {
        // SwiftUI adds line spacing on top of the font's own line height, so only the difference to the spec's
        // line height is added between lines, and half of it above and below so one line is exactly that tall too.
        let extra = max(0, token.lineHeight(textSize) - Self.naturalLineHeight(token, textSize))
        return content.font(.token(token, textSize: textSize)).lineSpacing(extra).padding(.vertical, extra / 2)
    }

    /// The line height a rounded system font of this token and size has by itself.
    static func naturalLineHeight(_ token: TypeToken, _ textSize: TextSize) -> Double {
        let weight: NSFont.Weight = switch token.weight {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        }
        let size = token.size(textSize)
        let system = NSFont.systemFont(ofSize: size, weight: weight)
        let rounded = system.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? system
        return NSLayoutManager().defaultLineHeight(for: rounded)
    }
}

private struct GlassModifier: ViewModifier {
    let level: GlassLevel
    let cornerRadius: Double
    @Environment(\.designAppearance) private var appearance
    @Environment(\.designBackdrop) private var backdrop

    func body(content: Content) -> some View {
        let glass = GlassMaterial.resolve(level, in: appearance, over: backdrop)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .background {
                ZStack {
                    // SwiftUI exposes no blur radius: 14 pt maps to the thinnest material, 22 pt to the thin one.
                    if glass.blur > 0 { shape.fill(glass.blur < 18 ? Material.ultraThinMaterial : Material.thinMaterial) }
                    shape.fill(Color(glass.floor))
                    shape.fill(LinearGradient(colors: [.fill(glass.top, dark: appearance.dark), .fill(glass.bottom, dark: appearance.dark)], startPoint: .top, endPoint: .bottom))
                }
            }
            .overlay {
                shape.strokeBorder(Color(glass.rim), lineWidth: glass.rimWidth)
                shape.strokeBorder(LinearGradient(colors: [Color(glass.highlight), Color(glass.highlight.opacity(0))],
                                                  startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.3)), lineWidth: 1)
            }
            .clipShape(shape)
    }
}

private struct ElevationModifier: ViewModifier {
    let elevation: Elevation
    @Environment(\.designAppearance) private var appearance

    func body(content: Content) -> some View {
        if let shadow = elevation.shadow(dark: appearance.dark) {
            content.shadow(color: Color(shadow.color), radius: shadow.blur / 2, x: 0, y: shadow.y)
        } else {
            content
        }
    }
}

public extension View {
    /// Font and line spacing of `token` at the person's text size.
    func designType(_ token: TypeToken) -> some View { modifier(DesignTypeModifier(token: token)) }

    /// A Crystal edge glass surface (D-007) of `level` behind this view.
    func glass(_ level: GlassLevel, cornerRadius: Double) -> some View { modifier(GlassModifier(level: level, cornerRadius: cornerRadius)) }

    /// The shadow of `elevation`; a CSS blur becomes a SwiftUI radius of half its size.
    func elevation(_ elevation: Elevation) -> some View { modifier(ElevationModifier(elevation: elevation)) }
}

public extension Animation {
    /// The spring of `token`; Reduce Motion turns every move into a short fade (D-036).
    static func token(_ token: MotionToken, lowPower: Bool = false, reduceMotion: Bool = false) -> Animation {
        if reduceMotion { return .linear(duration: MotionTiming.reducedFade) }
        let spring = token.spring(lowPower: lowPower)
        return .spring(response: spring.response, dampingFraction: spring.damping)
    }

    /// Anything leaving: quicker than arriving, with no overshoot.
    static var designExit: Animation { .easeIn(duration: MotionTiming.exit) }
}
