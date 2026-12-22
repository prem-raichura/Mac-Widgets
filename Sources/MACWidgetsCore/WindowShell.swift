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

/// The colours of the sidebar, a floating glass on top of the window's glass.
public struct SidebarLook: Equatable, Sendable {
    public var glass: GlassMaterial
    public var text: RGBA, group: RGBA, selection: RGBA, hover: RGBA, selectedIcon: RGBA, selectedDetail: RGBA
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
                           selectedIcon: blue, selectedDetail: ColorToken.brandPeach.value(in: appearance),
                           surfaces: [glass.surfaceTop(over: top), glass.surfaceBottom(over: bottom)])
    }
}
