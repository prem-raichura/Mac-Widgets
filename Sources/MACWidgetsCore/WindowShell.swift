import Foundation

/// The size of the window in points (D-042).
public struct WindowSize: Equatable, Sendable {
    public var width: Double, height: Double

    public init(width: Double, height: Double) {
        self.width = width; self.height = height
    }

    public static let standard = WindowSize(width: 1000, height: 680)
    public static let smallest = WindowSize(width: 760, height: 520)

    /// This size on a screen with `room`, never below the smallest.
    public func fitting(_ room: WindowSize) -> WindowSize {
        WindowSize(width: max(Self.smallest.width, min(width, room.width)), height: max(Self.smallest.height, min(height, room.height)))
    }
}

public enum FogPhase: Sendable {
    /// Before it opens, in use, and while it closes.
    case veiled, clear, leaving
}

/// How the window's content looks while the fog clears or frosts over (D-039).
public struct FogLook: Equatable, Sendable {
    public var scale: Double, veil: Double

    public init(scale: Double, veil: Double) {
        self.scale = scale; self.veil = veil
    }

    /// `reduced` is for Reduce Motion and Reduce Transparency, where the window only fades.
    public static func look(_ phase: FogPhase, reduced: Bool) -> FogLook {
        guard !reduced else { return FogLook(scale: 1, veil: 0) }
        return switch phase {
        case .veiled: FogLook(scale: 0.96, veil: 1)
        case .clear: FogLook(scale: 1, veil: 0)
        case .leaving: FogLook(scale: 0.98, veil: 1)
        }
    }

    public static let frosting = 0.2
    public static func closingTime(reduced: Bool) -> Double { reduced ? MotionTiming.reducedFade : MotionTiming.exit }
}

extension RGBA {
    /// The hardest colour that macOS's window blur lets through behind the window: measured on screen over black in
    /// light mode and over white in dark mode. Glass that reads over it reads over any wallpaper or other window.
    public static func windowBackdrop(dark: Bool) -> RGBA { RGBA(hex: dark ? 0x5A5A5B : 0xCECECF) }
}

/// The soft light in the window's glass. macOS lets almost nothing of the wallpaper through its blur, so the approved peach
/// and dusk blue are drawn: as strong as every text on them allows.
public enum WindowLight {
    public static func peach(dark: Bool) -> RGBA { RGBA(hex: dark ? 0x433431 : 0xFCEBE1) }
    public static func blue(dark: Bool) -> RGBA { RGBA(hex: dark ? 0x253654 : 0xE3ECFC) }
}

/// The frost of a widget (D-029). A widget cannot see what is behind it, and white or black wallpaper through a thin glass
/// would take its words away. So the peach and the dusk blue of the approved picture are drawn, as strong as small text on
/// them allows.
public enum WidgetFrost {
    public static func shades(dark: Bool) -> [RGBA] { (dark ? [0x2B3648, 0x1D2635] : [0xF8FAFD, 0xE6EDF6]).map { RGBA(hex: $0) } }
    public static func peach(dark: Bool) -> RGBA { RGBA(hex: dark ? 0x433940 : 0xFBE8DC) }
    public static func blue(dark: Bool) -> RGBA { RGBA(hex: dark ? 0x2A3B5B : 0xE0EAFA) }
    /// On the lock screen and the screen saver: Night mist, dark enough for grey text also in front of white.
    public static let onPicture = RGBA(hex: 0x121722, alpha: 0.84)

    /// Everything that text of a widget can stand on.
    public static func grounds(dark: Bool) -> [RGBA] { shades(dark: dark) + [peach(dark: dark), blue(dark: dark)] }
}

/// The colours of the sidebar, a floating glass on top of the window's glass.
public struct SidebarLook: Equatable, Sendable {
    public var glass: GlassMaterial
    public var text: RGBA, group: RGBA, selection: RGBA, hover: RGBA, icon: RGBA, detail: RGBA
    /// The name of the open page, in a blue that reads on its pill.
    public var selectedText: RGBA
    /// What lies behind the text at the top and the bottom.
    public var surfaces: [RGBA]

    public static func look(in appearance: DesignAppearance) -> SidebarLook {
        let dark = appearance.dark
        let behind = RGBA.windowBackdrop(dark: dark)
        let window = GlassMaterial.resolve(.window, in: appearance, over: behind)
        let top = window.surfaceTop(over: behind), bottom = window.surfaceBottom(over: behind)
        // Thick enough for the harder of the two ends.
        let harder = (dark ? top.luminance > bottom.luminance : top.luminance < bottom.luminance) ? top : bottom
        let glass = GlassMaterial.resolve(.floating, in: appearance, over: harder)
        let blue = ColorToken.brandBlue.value(in: appearance), text = ColorToken.textPrimary.value(in: appearance)
        return SidebarLook(glass: glass, text: text, group: ColorToken.textSecondary.value(in: appearance),
                           selection: blue.opacity(0.17), hover: text.opacity(0.07),
                           icon: blue, detail: ColorToken.brandPeach.value(in: appearance), selectedText: RGBA(hex: dark ? 0xB4C8EA : 0x3A5680),
                           surfaces: [glass.surfaceTop(over: top), glass.surfaceBottom(over: bottom)])
    }
}
