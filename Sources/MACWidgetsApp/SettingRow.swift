import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// A setting with its control on the right, on the same glass as the rows of the lists.
struct SettingRow<Control: View>: View {
    let title: String
    let note: String?
    @ViewBuilder let control: Control
    @Environment(\.designAppearance) private var appearance

    /// `note` is a quiet line under the title and its control.
    init(_ title: String, note: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.note = note
        self.control = control()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Text(title).designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance)).lineLimit(1).layoutPriority(1).accessibilityHidden(true)
                Spacer(minLength: 0)
                control
            }
            if let note {
                Text(note).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .row()
    }
}

/// How much of the session or break is over.
struct ProgressLine: View {
    let fraction: Double
    let isBreak: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let color = Color.token(isBreak ? .brandPeach : .brandBlue, in: appearance)
        GeometryReader { space in
            Capsule().fill(color.opacity(0.2))
                .overlay(alignment: .leading) { Capsule().fill(color).frame(width: space.size.width * fraction) }
                .clipShape(Capsule())
        }
        // Without an animation: a second is less than half a point, and moving that costs 6% of a processor for hours.
        .frame(height: 5)
        .accessibilityHidden(true)   // The sentence says it.
    }
}

/// Something to know, on the glass of the rows: its name on the left, what it is on the right.
struct ValueRow: View {
    let title: String
    let value: String
    var help: String?
    @Environment(\.designAppearance) private var appearance

    init(_ title: String, value: String, help: String? = nil) {
        self.title = title
        self.value = value
        self.help = help
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title).designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance)).fixedSize()
            Spacer(minLength: 0)
            Text(value).designType(.body).foregroundStyle(Color.token(.textSecondary, in: appearance)).multilineTextAlignment(.trailing)
        }
        .frame(minHeight: 28)
        .row()
        .help(help ?? "")
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)   // Without a role, macOS gives the value to nobody.
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityHint(help ?? "")
    }
}
