import MACWidgetsCore
import SwiftUI
import WidgetKit

/// The name at the top of a widget.
struct Title: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.system(size: 13, weight: .medium)).foregroundStyle(.quiet).lineLimit(1)
    }
}

/// The one large number of a widget.
struct Figure: View {
    let text: String
    var size: CGFloat = 50

    var body: some View {
        Text(text)
            .font(.system(size: size))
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
        Text(text).font(.system(size: 12)).foregroundStyle(.quiet).lineLimit(1).minimumScaleFactor(0.8)
    }
}

/// Shown when there is nothing to draw yet, or when the data cannot be read.
struct Notice: View {
    let title: String
    let action: String
    var section: PlannerSection = .today

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 13, weight: .medium))
            Text(action).font(.system(size: 12)).foregroundStyle(.quiet)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
        .widgetURL(DeepLink.show(section).url)
    }

    static let broken = Notice(title: "Goals could not be read", action: "Open MAC Widgets to fix your data.")
}
