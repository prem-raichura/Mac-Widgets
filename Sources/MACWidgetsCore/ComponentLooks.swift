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
            if let glow = look.glow { look.glow = DesignShadow(y: 6, blur: 16, color: glow.color) }
            // A button brightens by 6% on hover only if its text stays at 4.5:1 or more. White text on blue or red
            // would fade, so those show hover by their glow alone (owner decision on review I3).
            let base = ColorToken.base.value(dark: dark)
            let top = look.top.brightened(0.06), bottom = look.bottom.brightened(0.06)
            if [top, bottom].allSatisfy({ RGBA.contrast(look.text, $0.over(base)) >= 4.5 }) {
                look.top = top; look.bottom = bottom; look.brightness = 0.06
            }
        case .pressed:
            look.scale = 0.96
        case .disabled:
            look.opacity = 0.4; look.glow = nil
        }

        if appearance.increaseContrast || appearance.highContrastGlass {
            look.rimWidth = 2
            // A white rim vanishes on light glass; glass-filled buttons get the dark text colour as their edge instead.
            look.rim = (kind == .secondary || kind == .icon) ? ControlLook.strongEdge(dark: dark) : look.rim.opacity(1)
            look.glow = nil
        }
        return look
    }

    /// The keyboard focus ring around every button: dusk blue at 45%, 3 pt, 2 pt away.
    public static func focusRing(dark: Bool) -> FocusRing {
        FocusRing(color: ColorToken.brandBlue.value(dark: dark).opacity(0.45), width: 3, offset: 2)
    }
}

public enum FieldState: Sendable {
    case normal, focused, error, focusedError, disabled
}

/// A recessed glass field (D-034): what you type into sits pressed into the glass.
public struct FieldLook: Equatable, Sendable {
    public var fill: RGBA, rim: RGBA, text: RGBA
    public var rimWidth: Double
    public var ring: FocusRing?
    public var innerShadow: DesignShadow
    public var opacity: Double
}

/// A switch: the track is raised crystal when on, recessed glass when off.
public struct SwitchLook: Equatable, Sendable {
    public var top: RGBA, bottom: RGBA, knob: RGBA, rim: RGBA
    public var knobOffset: Double, rimWidth: Double
}

public enum SwitchMetrics {
    public static let trackWidth = 34.0
    public static let trackHeight = 20.0
    public static let knob = 16.0
    public static let travel = 14.0
    public static let duration = 0.18
}

/// A segmented control: a recessed track with the chosen segment as a raised white pill.
public struct SegmentLook: Equatable, Sendable {
    public var track: RGBA, selectedTop: RGBA, selectedBottom: RGBA, selectedText: RGBA, text: RGBA, trackRim: RGBA
    public var trackRimWidth: Double
}

public enum ChipTone: CaseIterable, Sendable {
    case accent, urgent, peach, warning, quiet
}

public struct ChipLook: Equatable, Sendable {
    public var fill: RGBA, text: RGBA
    public var rim: RGBA?
    public var rimWidth: Double
}

public enum ControlLook {
    /// The edge used when Increase Contrast or high-contrast glass is on: the text colour at full strength.
    public static func strongEdge(dark: Bool) -> RGBA { RGBA(hex: dark ? 0xE6EBF3 : 0x26303D) }

    static func strengthened(_ appearance: DesignAppearance) -> Bool { appearance.increaseContrast || appearance.highContrastGlass }

    /// The recessed fill shared by fields, the off switch and segment tracks.
    static func recessedFill(in appearance: DesignAppearance) -> RGBA {
        if appearance.reduceTransparency || appearance.highContrastGlass { return RGBA(hex: appearance.dark ? 0x263040 : 0xF2F5F9) }
        return appearance.dark ? RGBA(red: 0, green: 0, blue: 0, alpha: 0.25) : RGBA(red: 232/255, green: 238/255, blue: 246/255, alpha: 0.55)
    }

    public static func field(_ state: FieldState, in appearance: DesignAppearance) -> FieldLook {
        let dark = appearance.dark
        var look = FieldLook(fill: recessedFill(in: appearance), rim: RGBA(red: 1, green: 1, blue: 1, alpha: dark ? 0.14 : 0.85),
                             text: ColorToken.textPrimary.value(dark: dark), rimWidth: 1, ring: nil,
                             innerShadow: DesignShadow(y: 1, blur: 3, color: RGBA(hex: 0x283246, alpha: 0.14)), opacity: 1)
        switch state {
        case .normal: break
        case .focused: look.ring = FocusRing(color: ColorToken.brandBlue.value(dark: dark).opacity(0.35), width: 3, offset: 0)
        // An error ring wins over the focus ring, so the problem stays visible while typing the fix.
        case .error, .focusedError: look.ring = FocusRing(color: ColorToken.urgent.value(dark: dark).opacity(0.70), width: 2, offset: 0)
        case .disabled: look.opacity = 0.4
        }
        if strengthened(appearance) {
            look.rimWidth = 2
            look.rim = strongEdge(dark: dark)
        }
        return look
    }

    public static func toggle(on: Bool, in appearance: DesignAppearance) -> SwitchLook {
        let dark = appearance.dark
        let knob = dark ? RGBA(hex: 0xE6EBF3) : RGBA(hex: 0xFFFFFF)
        let rim = strengthened(appearance) ? strongEdge(dark: dark) : RGBA(red: 1, green: 1, blue: 1, alpha: dark ? 0.14 : on ? 0.6 : 0.85)
        let rimWidth = strengthened(appearance) ? 2.0 : 1.0
        if on {
            return SwitchLook(top: ColorToken.buttonTop.value(dark: dark), bottom: ColorToken.buttonBottom.value(dark: dark), knob: knob, rim: rim,
                              knobOffset: SwitchMetrics.travel, rimWidth: rimWidth)
        }
        let fill = recessedFill(in: appearance)
        return SwitchLook(top: fill, bottom: fill, knob: knob, rim: rim, knobOffset: 0, rimWidth: rimWidth)
    }

    public static func segment(in appearance: DesignAppearance) -> SegmentLook {
        SegmentLook(track: recessedFill(in: appearance), selectedTop: RGBA(red: 1, green: 1, blue: 1, alpha: 0.96),
                    selectedBottom: RGBA(red: 246/255, green: 249/255, blue: 253/255, alpha: 0.82),
                    selectedText: RGBA(hex: 0x26303D), text: ColorToken.textPrimary.value(dark: appearance.dark),
                    trackRim: strengthened(appearance) ? strongEdge(dark: appearance.dark) : RGBA(red: 1, green: 1, blue: 1, alpha: appearance.dark ? 0.10 : 0.7),
                    trackRimWidth: strengthened(appearance) ? 2 : 1)
    }

    public static func chip(_ tone: ChipTone, in appearance: DesignAppearance) -> ChipLook {
        let dark = appearance.dark
        switch tone {
        case .accent: return ChipLook(fill: ColorToken.brandBlue.value(dark: dark), text: ColorToken.onAccent.value(dark: dark), rim: nil, rimWidth: 1)
        case .urgent: return ChipLook(fill: ColorToken.urgent.value(dark: dark), text: ColorToken.onAccent.value(dark: dark), rim: nil, rimWidth: 1)
        case .peach: return ChipLook(fill: ColorToken.brandPeach.value(dark: dark), text: ColorToken.onLift.value(dark: dark), rim: nil, rimWidth: 1)
        case .warning: return ChipLook(fill: ColorToken.warning.value(dark: dark), text: ColorToken.onLift.value(dark: dark), rim: nil, rimWidth: 1)
        case .quiet:
            let glass = GlassMaterial.resolve(.reading, in: appearance)
            return ChipLook(fill: glass.top, text: ColorToken.textPrimary.value(dark: dark),
                            rim: strengthened(appearance) ? strongEdge(dark: dark) : glass.rim, rimWidth: strengthened(appearance) ? 2 : 1)
        }
    }

    /// Rows sit on reading glass (D-020), drawn with `RadiusToken.row`.
    public static func row(in appearance: DesignAppearance) -> GlassMaterial { GlassMaterial.resolve(.reading, in: appearance) }
}

private extension RGBA {
    /// 6% brighter: translucent white glass gets more white, solid colours move toward white.
    func brightened(_ amount: Double) -> RGBA {
        if alpha < 1 { return opacity(min(alpha + amount, 1)) }
        return RGBA(red: red + (1 - red) * amount, green: green + (1 - green) * amount, blue: blue + (1 - blue) * amount, alpha: 1)
    }
}
