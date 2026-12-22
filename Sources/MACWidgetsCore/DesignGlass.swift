import Foundation

/// How strong a surface's glass is (D-008): clearest where it floats, densest where you read.
public enum GlassLevel: CaseIterable, Sendable {
    case floating, window, reading, solid
}

/// The settings that change how glass looks: appearance, the person's accessibility choices and Low Power Mode.
public struct DesignAppearance: Equatable, Sendable {
    public var dark: Bool, reduceTransparency: Bool, increaseContrast: Bool, highContrastGlass: Bool, lowPower: Bool

    public init(dark: Bool = false, reduceTransparency: Bool = false, increaseContrast: Bool = false,
                highContrastGlass: Bool = false, lowPower: Bool = false) {
        self.dark = dark; self.reduceTransparency = reduceTransparency; self.increaseContrast = increaseContrast
        self.highContrastGlass = highContrastGlass; self.lowPower = lowPower
    }
}

/// One glass surface, ready to draw: a gradient (`top` to `bottom`) over an optional `floor`, a rim and a top highlight.
public struct GlassMaterial: Equatable, Sendable {
    public var top: RGBA, bottom: RGBA, floor: RGBA, rim: RGBA, highlight: RGBA
    public var blur: Double, saturation: Double, rimWidth: Double
    public var isSolid: Bool

    /// The surface for `level` under `appearance`. With a `backdrop` (the wallpaper behind it), a floor of solid colour
    /// is added only as thick as needed for primary and secondary text to reach 4.5:1 (DESIGN/06, D-041).
    public static func resolve(_ level: GlassLevel, in appearance: DesignAppearance, over backdrop: RGBA? = nil) -> GlassMaterial {
        let dark = appearance.dark
        let solidColor = RGBA(hex: dark ? 0x263040 : 0xF2F5F9)
        var rim = dark ? RGBA(red: 1, green: 1, blue: 1, alpha: 0.14) : RGBA(red: 1, green: 1, blue: 1, alpha: 0.85)
        var rimWidth = 1.0
        if appearance.highContrastGlass {
            rim = dark ? RGBA(red: 230/255, green: 235/255, blue: 243/255, alpha: 0.6) : RGBA(red: 38/255, green: 48/255, blue: 61/255, alpha: 0.55)
            rimWidth = 2
        } else if appearance.increaseContrast {
            rimWidth = 2
        }
        let highlight = RGBA(red: 1, green: 1, blue: 1, alpha: dark ? 0.16 : 1)

        let solid = level == .solid || appearance.reduceTransparency || appearance.highContrastGlass || (appearance.lowPower && level != .floating)
        if solid {
            return GlassMaterial(top: solidColor, bottom: solidColor, floor: solidColor.opacity(0), rim: rim, highlight: highlight,
                                 blur: 0, saturation: 1, rimWidth: rimWidth, isSolid: true)
        }

        let (top, bottom, blur, saturation): (RGBA, RGBA, Double, Double) = switch level {
        case .floating:
            (RGBA(red: 1, green: 1, blue: 1, alpha: dark ? 0.12 : 0.30), RGBA(red: 1, green: 1, blue: 1, alpha: dark ? 0.08 : 0.18), 14, 2.0)
        case .window:
            dark ? (RGBA(red: 38/255, green: 48/255, blue: 64/255, alpha: 0.62), RGBA(red: 28/255, green: 36/255, blue: 50/255, alpha: 0.70), 22, 1.75)
                 : (RGBA(red: 246/255, green: 249/255, blue: 253/255, alpha: 0.58), RGBA(red: 232/255, green: 238/255, blue: 246/255, alpha: 0.42), 22, 1.75)
        case .reading, .solid:
            dark ? (RGBA(red: 22/255, green: 29/255, blue: 41/255, alpha: 0.78), RGBA(red: 22/255, green: 29/255, blue: 41/255, alpha: 0.78), 0, 1.0)
                 : (RGBA(red: 246/255, green: 249/255, blue: 253/255, alpha: 0.86), RGBA(red: 246/255, green: 249/255, blue: 253/255, alpha: 0.86), 0, 1.0)
        }
        // Dark mode thickens toward the darkest colour (the base), so light text and the lifted blue and red still pass;
        // the lighter solid colour cannot carry light accent text over a white backdrop.
        let floorColor = dark ? ColorToken.base.value(dark: true) : solidColor
        var material = GlassMaterial(top: top, bottom: bottom, floor: floorColor.opacity(0), rim: rim, highlight: highlight,
                                     blur: blur, saturation: saturation, rimWidth: rimWidth, isSolid: false)
        if let backdrop {
            let secondary = ColorToken.textSecondary.value(dark: dark)
            let solidTexts = [ColorToken.textPrimary, .brandBlue, .urgentText].map { $0.value(dark: dark) }
            func readable(_ surface: RGBA) -> Bool {
                solidTexts.allSatisfy { RGBA.contrast($0, surface) >= 4.5 } && RGBA.contrast(secondary.over(surface), surface) >= 4.5
            }
            for step in 0...100 {
                material.floor = floorColor.opacity(Double(step) / 100)
                if readable(material.surfaceTop(over: backdrop)) && readable(material.surfaceBottom(over: backdrop)) { break }
            }
        }
        return material
    }

    /// Displays blend in their own colour space. Measured on screen, translucent white over a dark surface comes out
    /// 25 to 40% stronger than in sRGB, most over the darkest; dark tints, and white over light surfaces, come out as calculated.
    static let whiteOnDarkGain = 1.4

    /// The colour to draw so that the screen shows `color` as designed: translucent white gets that much thinner in dark mode.
    public static func drawn(_ color: RGBA, dark: Bool) -> RGBA {
        dark && color.alpha <= 0.3 && color.luminance > 0.9 ? color.opacity(color.alpha / whiteOnDarkGain) : color
    }

    /// What the top edge looks like over `backdrop` (made opaque): the gradient's top over the floor over the backdrop.
    public func surfaceTop(over backdrop: RGBA) -> RGBA { top.over(floor.over(backdrop.opacity(1))) }

    /// What the bottom edge looks like over `backdrop` (made opaque).
    public func surfaceBottom(over backdrop: RGBA) -> RGBA { bottom.over(floor.over(backdrop.opacity(1))) }
}
