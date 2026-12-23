import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// A setting with its control on the right, on the same glass as the rows of the lists.
struct SettingRow<Control: View>: View {
    let title: String
    let note: String?
    let isSpoken: Bool
    @ViewBuilder let control: Control
    @Environment(\.designAppearance) private var appearance

    /// `note` is a quiet line under the title and its control. VoiceOver hears the title from the control, which has it as
    /// its name; `isSpoken` is for a title that says something the control does not.
    init(_ title: String, note: String? = nil, isSpoken: Bool = false, @ViewBuilder control: () -> Control) {
        self.title = title
        self.note = note
        self.isSpoken = isSpoken
        self.control = control()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Text(title).designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance)).lineLimit(1).layoutPriority(1).accessibilityHidden(!isSpoken)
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

/// A switch in a row of its own, with a quiet line under it when it needs one.
struct SettingToggle: View {
    let title: String
    @Binding var isOn: Bool
    let note: String?
    @Environment(\.designAppearance) private var appearance

    init(_ title: String, isOn: Binding<Bool>, note: String? = nil) {
        self.title = title
        self._isOn = isOn
        self.note = note
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Toggle(title, isOn: $isOn).toggleStyle(CrystalToggleStyle())
            if let note { QuietText(note) }
        }
        .row()
    }
}

/// The name of a group of rows.
struct RowCaption: View {
    let title: String
    @Environment(\.designAppearance) private var appearance

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance)).padding(.top, 12).accessibilityAddTraits(.isHeader)
    }
}

struct QuietText: View {
    let text: String
    @Environment(\.designAppearance) private var appearance

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).fixedSize(horizontal: false, vertical: true)
    }
}

/// One of many choices, in a menu behind a button that says the present one.
struct ChoiceMenu<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, name: String)]

    init(_ title: String, selection: Binding<Value>, options: [(value: Value, name: String)]) {
        self.title = title
        self._selection = selection
        self.options = options
    }

    var body: some View {
        let name = options.first { $0.value == selection }?.name ?? ""
        Menu {
            Picker(title, selection: $selection) { ForEach(options, id: \.value) { Text($0.name).tag($0.value) } }.pickerStyle(.inline).labelsHidden()
        } label: {
            Text("\(name) \(Image(systemName: "chevron.down"))").lineLimit(1)
        }
        .menuIndicator(.hidden).menuStyle(.button).crystalButton(.secondary, small: true).fixedSize()
        .accessibilityLabel("\(title), \(name)")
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
