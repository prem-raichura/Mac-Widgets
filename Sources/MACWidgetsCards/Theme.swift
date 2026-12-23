import MACWidgetsCore
import SwiftUI
import WidgetKit

/// The name at the top of a widget.
struct Title: View {
    @Environment(\.widgetLook) private var look
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).cardFont(13, emphasis: true)
            .foregroundStyle(look.accent == .blue ? .quiet : .planner).lineLimit(1)
    }
}

/// The one large number of a widget.
struct Figure: View {
    let text: String
    var size: CGFloat = 50

    var body: some View {
        Text(text)
            .numberMotion(text)
            .cardFont(size, isFigure: true)
            .monospacedDigit()
            .tracking(-size * 0.03)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
    }
}

/// The small text under a number.
struct Caption: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).numberMotion(text).cardFont(12).foregroundStyle(.quiet).lineLimit(1).minimumScaleFactor(0.8)
    }
}

/// A rounded label with a coloured fill, and a light fill in faded and tinted widgets, which lose colour.
struct CardChip: View {
    let text: String
    var symbol: String?
    var tone = Sentence.Tone.accent
    var size: CGFloat = 17
    var padding = CGSize(width: 10, height: 3)
    @Environment(\.widgetLook) private var look
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.colorScheme) private var scheme

    private var fill: Color {
        let dark = scheme == .dark
        return switch tone {
        case .accent: look.accentColor(dark: dark)
        case .weather, .warm: .token(.brandPeach, dark: dark)
        case .urgent: .token(.urgent, dark: dark)
        }
    }

    /// Peach is light in both modes, and the others are at night.
    private var ink: Color { .token([.weather, .warm].contains(tone) ? .onLift : .onAccent, dark: scheme == .dark) }

    var body: some View {
        HStack(spacing: 4) {
            Text(text).cardFont(size, emphasis: true).lineLimit(1)
            if let symbol { Image(systemName: symbol).font(.system(size: size - 2, weight: .semibold)).accessibilityHidden(true) }
        }
        .foregroundStyle(mode == .fullColor ? AnyShapeStyle(ink) : AnyShapeStyle(.primary))
        .widgetAccentable()
        .padding(.horizontal, padding.width).padding(.vertical, padding.height)
        .background { if mode == .fullColor { Capsule().fill(fill) } else { Capsule().fill(.primary.opacity(0.18)) } }
    }
}

/// Shown when there is nothing to draw yet, or when the data cannot be read.
struct Notice: View {
    let title: String
    let action: String
    var section: PlannerSection = .today
    /// Where a click leads when it is not a section of the main window.
    var link: DeepLink?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).cardFont(13, emphasis: true)
            Text(action).cardFont(12).foregroundStyle(.quiet)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
        .widgetURL((link ?? .show(section)).url)
    }

    static let broken = Notice(title: "Your data could not be read", action: "Open MAC Widgets to fix it.")
}
