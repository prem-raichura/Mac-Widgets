import MACWidgetsCore
import SwiftUI
import WidgetKit

/// The name at the top of a widget.
struct Title: View {
    @Environment(\.widgetLook) private var look
    let text: String
    let kind: CardText

    /// A name that somebody typed is words, also with a number in it, as in the lists of names.
    init(_ text: String, for kind: CardText? = nil) {
        self.text = text
        self.kind = kind ?? .of(text)
    }

    var body: some View {
        Text(text).cardFont(13, emphasis: true, for: kind)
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
            .cardFont(size, for: .of(text))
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
        Text(text).numberMotion(text).cardFont(12, for: .of(text)).foregroundStyle(.quiet).lineLimit(1).minimumScaleFactor(0.8)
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

    static let broken = Notice(title: "Goals could not be read", action: "Open MAC Widgets to fix your data.")
}
