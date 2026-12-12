import SwiftUI
import WidgetKit

/// The colours of the app and its widgets: one blue for progress and one grey for supporting text.
/// Everything else is the system's black and white.
public struct PlannerStyle: ShapeStyle {
    enum Role { case accent, quiet }
    let role: Role

    public func resolve(in environment: EnvironmentValues) -> Color {
        // The system colours faded and tinted widgets itself.
        guard environment.widgetRenderingMode == .fullColor else { return role == .accent ? .primary : .secondary }
        let dark = environment.colorScheme == .dark
        return switch role {
        case .accent: Color(hex: dark ? 0x8E9BFF : 0x4453E0)
        case .quiet: Color(hex: dark ? 0xA0A1A8 : 0x62646C)
        }
    }
}

extension ShapeStyle where Self == PlannerStyle {
    /// Progress, completed days and the current selection.
    public static var planner: PlannerStyle { PlannerStyle(role: .accent) }
    /// Dates, units and headings. Darker than the system's secondary colour, so small text stays readable.
    public static var quiet: PlannerStyle { PlannerStyle(role: .quiet) }
}

extension Color {
    /// A background that white text stays readable on, in light and dark mode.
    public static let plannerFill = Color(hex: 0x4453E0)

    fileprivate init(hex: UInt32) {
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
}
