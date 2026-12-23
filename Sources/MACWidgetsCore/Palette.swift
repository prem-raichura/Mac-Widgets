import SwiftUI
import WidgetKit

private struct LookKey: EnvironmentKey {
    static let defaultValue = WidgetLook()
}

public extension EnvironmentValues {
    var widgetLook: WidgetLook {
        get { self[LookKey.self] }
        set { self[LookKey.self] = newValue }
    }
}

public extension WidgetLook.Accent {
    func color(dark: Bool) -> Color { Color(hex: hex(dark: dark)) }

    /// Dusk blue first, and the others as calm as it (D-009, D-032). Text in the light ones reads on the frost, and text in
    /// the dark ones on Night mist, on every sky and on the lock screen, each with at least 4.5:1.
    func hex(dark: Bool) -> UInt32 {
        let pair: (UInt32, UInt32) = switch self {
        case .blue: (0x4A6A9A, 0xA3BAE6)
        case .teal: (0x236A67, 0x8AD2C6)
        case .amber: (0x9A4D2A, 0xF2B48E)
        case .rose: (0x9E3F5B, 0xF0AABB)
        case .violet: (0x6A4F9C, 0xCBB9EC)
        case .graphite: (0x37404D, 0xE6EBF3)
        }
        return dark ? pair.1 : pair.0
    }
}
public extension WidgetLook {
    /// On the dark frost, blue is the dusk blue of the app. Over pictures it has to be paler.
    func accentHex(dark: Bool) -> UInt32 { dark && accent == .blue && background == .plain ? ColorToken.brandBlue.value(dark: true).hex : accent.hex(dark: dark) }
    func accentColor(dark: Bool) -> Color { Color(hex: accentHex(dark: dark)) }
}

public extension SnowScene {
    var colors: [Color] { shades.map(Color.init(hex:)) }
}

public extension Song {
    var tintColor: Color? { tint.map(Color.init(hex:)) }
}

public extension VibeSettings {
    /// From the sky down to the ground. Empty without a theme.
    var colors: [Color] { theme == .none ? [] : (theme.skyPalette ?? scene).colors }

    /// The colours of what shows on `day` (a festival included). Empty on a day without a theme.
    func colors(on day: Day) -> [Color] {
        let shown = theme(on: day)
        return shown == .none ? [] : (shown.skyPalette ?? scene).colors
    }

    /// What of the theme's picture on `day` makes words behind glass hardest to read: the brightest thing in it, and by
    /// day the darkest. Nil without a theme.
    /// Flakes, petals, leaves and drops can be white; the skies and festivals lie under a black veil of 75%.
    func backdrop(on day: Day, dark: Bool) -> RGBA? {
        if !dark, let light = theme(on: day).daylight { return light.darkest }
        return brightestBackdrop(on: day)
    }

    private func brightestBackdrop(on day: Day) -> RGBA? {
        let shown = theme(on: day)
        return shown == .none ? nil : RGBA(hex: shown.skyPalette == nil ? 0xFFFFFF : 0x404040)
    }
}

public struct PlannerStyle: ShapeStyle {
    enum Role { case accent, quiet, ink }
    let role: Role

    public func resolve(in environment: EnvironmentValues) -> Color {
        // The system colours faded and tinted widgets itself.
        guard environment.widgetRenderingMode == .fullColor else { return role == .quiet ? .secondary : .primary }
        let dark = environment.colorScheme == .dark
        // In light mode the only picture behind a widget is a season by day, whose mist was made for these words.
        let isOnFrost = environment.widgetLook.background == .plain, words = ColorToken.textPrimary.value(dark: dark)
        return switch role {
        case .accent: environment.widgetLook.accentColor(dark: dark)
        case .ink: isOnFrost || !dark ? Color(hex: words.hex) : .primary
        case .quiet: isOnFrost ? Color(hex: dark ? 0xADB0B9 : 0x62646C) : dark ? .white.opacity(0.92) : Color(hex: words.hex).opacity(0.72)
        }
    }
}

extension ShapeStyle where Self == PlannerStyle {
    /// Progress, completed days and the current selection.
    public static var planner: PlannerStyle { PlannerStyle(role: .accent) }
    /// Dates, units and headings. Darker than the system's secondary colour, so small text stays readable.
    public static var quiet: PlannerStyle { PlannerStyle(role: .quiet) }
    /// Words and numbers: a deep blue-grey on the frost, white on pictures.
    public static var ink: PlannerStyle { PlannerStyle(role: .ink) }
}

extension Color {
    /// A background that white text stays readable on, in light and dark mode.
    public static let plannerFill = Color(hex: 0x4A6A9A)

    package init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// A thin progress line.
public struct Meter: View {
    private let fraction: Double

    public init(_ fraction: Double) { self.fraction = min(max(fraction, 0), 1) }

    public var body: some View {
        GeometryReader { bounds in
            Capsule().fill(.primary.opacity(0.12))
                .overlay(alignment: .leading) {
                    if fraction > 0 {
                        Capsule().fill(.planner).frame(width: max(bounds.size.height, bounds.size.width * fraction))
                            .widgetAccentable()
                    }
                }
        }
        .frame(height: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(fraction.wholePercent) percent")
    }
}

extension Double {
    /// At most one decimal, such as "40" or "3.2".
    public var short: String { formatted(.number.precision(.fractionLength(0...1))) }

    /// A 0 to 1 fraction as a rounded percentage that only reaches 100 when it is complete.
    public var wholePercent: Int { self >= 1 ? 100 : min(Int((self * 100).rounded()), 99) }
}

extension Day {
    /// Such as "31 Dec", in the order the Mac's region uses. Dates about a year away or more include the year.
    public func shortDate(seenFrom today: Day) -> String {
        let style = Date.FormatStyle.dateTime.day().month(.abbreviated)
        return startOfDay().formatted(abs(today.days(to: self)) < 330 ? style : style.year())
    }

    /// Such as "Sun, 7 Feb". Far away, the year matters more than the weekday.
    public func weekdayDate(seenFrom today: Day) -> String {
        abs(today.days(to: self)) < 330 ? startOfDay().formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) : shortDate(seenFrom: today)
    }
}

extension MoodLevel {
    public func color(dark: Bool) -> Color { Color(hex: hex(dark: dark)) }
}
