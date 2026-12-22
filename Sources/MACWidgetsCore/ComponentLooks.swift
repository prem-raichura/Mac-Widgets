import Foundation

// How each redesign control looks in each state (DESIGN/09_COMPONENT_SPECIFICATIONS.md), as plain values.

public enum ButtonKind: CaseIterable, Sendable {
    case primary, secondary, destructive, icon
}

public enum ControlPhase: CaseIterable, Sendable {
    case normal, hover, pressed, disabled
}

/// A ring drawn around a control: keyboard focus, or a field's error.
public struct FocusRing: Equatable, Sendable {
    public var color: RGBA
    public var width: Double
    public var offset: Double

    public init(color: RGBA, width: Double, offset: Double) {
        self.color = color; self.width = width; self.offset = offset
    }
}

/// A Crystal pill button (D-033): a gradient fill, a rim, a top highlight and a soft coloured glow.
public struct ButtonLook: Equatable, Sendable {
    public var top: RGBA, bottom: RGBA, rim: RGBA, text: RGBA, highlight: RGBA
    public var rimWidth: Double, scale: Double, opacity: Double, brightness: Double
    public var glow: DesignShadow?

    public static func button(_ kind: ButtonKind, _ phase: ControlPhase, in appearance: DesignAppearance) -> ButtonLook {
        let dark = appearance.dark
        func white(_ alpha: Double) -> RGBA { RGBA(red: 1, green: 1, blue: 1, alpha: alpha) }
        let blue = ColorToken.brandBlue.value(dark: dark)
        var look: ButtonLook
        switch kind {
        case .primary:
            look = ButtonLook(top: ColorToken.buttonTop.value(dark: dark), bottom: ColorToken.buttonBottom.value(dark: dark), rim: white(0.55),
                              text: ColorToken.onAccent.value(dark: dark), highlight: white(0.45), rimWidth: 1, scale: 1, opacity: 1, brightness: 0,
                              glow: DesignShadow(y: 4, blur: 12, color: blue.opacity(0.35)))
        case .destructive:
            look = ButtonLook(top: ColorToken.destructiveTop.value(dark: dark), bottom: ColorToken.destructiveBottom.value(dark: dark), rim: white(0.50),
                              text: ColorToken.onAccent.value(dark: dark), highlight: white(0.35), rimWidth: 1, scale: 1, opacity: 1, brightness: 0,
                              glow: DesignShadow(y: 4, blur: 12, color: ColorToken.urgent.value(dark: dark).opacity(0.30)))
        case .secondary, .icon:
            look = ButtonLook(top: white(dark ? 0.12 : 0.75), bottom: white(dark ? 0.08 : 0.50), rim: white(dark ? 0.14 : 0.95),
                              text: kind == .icon ? blue : ColorToken.textPrimary.value(dark: dark), highlight: white(dark ? 0.16 : 1),
                              rimWidth: 1, scale: 1, opacity: 1, brightness: 0,
                              glow: DesignShadow(y: 3, blur: 10, color: dark ? RGBA(hex: 0x000000, alpha: 0.30) : RGBA(hex: 0x283246, alpha: 0.12)))
            if appearance.reduceTransparency || appearance.highContrastGlass {
                let solid = RGBA(hex: dark ? 0x263040 : 0xF2F5F9)
                look.top = solid; look.bottom = solid
            }
        }

        switch phase {
        case .normal: break
        case .hover:
            look.brightness = 0.06
            if let glow = look.glow { look.glow = DesignShadow(y: 6, blur: 16, color: glow.color) }
        case .pressed:
            look.scale = 0.96
        case .disabled:
            look.opacity = 0.4; look.glow = nil
        }

        if appearance.increaseContrast || appearance.highContrastGlass {
            look.rimWidth = 2
            look.rim = look.rim.opacity(1)
            look.glow = nil
        }
        return look
    }

    /// The keyboard focus ring around every button: dusk blue at 45%, 3 pt, 2 pt away.
    public static func focusRing(dark: Bool) -> FocusRing {
        FocusRing(color: ColorToken.brandBlue.value(dark: dark).opacity(0.45), width: 3, offset: 2)
    }
}
