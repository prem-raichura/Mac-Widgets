import AppKit
import MACWidgetsCore
import SwiftUI

// The redesign's controls (DESIGN/09_COMPONENT_SPECIFICATIONS.md), drawn from the looks in MACWidgetsCore.

/// What a button shows besides its label while work is going on or just finished.
public enum ButtonFeedback: Equatable, Sendable {
    case none, loading, success(String)
}

public enum FeedbackTiming {
    /// How long a button shows its result ("Saved") before its label comes back.
    public static let success = 1.2
}

private struct ButtonFeedbackKey: EnvironmentKey { static let defaultValue = ButtonFeedback.none }

private struct ButtonFocusedKey: EnvironmentKey { static let defaultValue = false }
private struct BehindSheetKey: EnvironmentKey { static let defaultValue = false }

/// Tells its content whether to look switched on. What is only out of reach behind a sheet keeps its look.
struct EnabledLook<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isBehindSheet) private var isBehindSheet
    @State private var own = true

    var body: some View {
        content(isBehindSheet ? own : isEnabled).onChange(of: isEnabled, initial: true) { if !isBehindSheet { own = isEnabled } }
    }
}

extension EnvironmentValues {
    var crystalButtonFeedback: ButtonFeedback {
        get { self[ButtonFeedbackKey.self] }
        set { self[ButtonFeedbackKey.self] = newValue }
    }

    var isBehindSheet: Bool {
        get { self[BehindSheetKey.self] }
        set { self[BehindSheetKey.self] = newValue }
    }

    /// Whether the Crystal button has keyboard focus; set by `crystalButton(_:small:)`, which owns the focus state.
    var crystalButtonFocused: Bool {
        get { self[ButtonFocusedKey.self] }
        set { self[ButtonFocusedKey.self] = newValue }
    }
}

/// Motion rules shared by the controls (D-036): Reduce Motion removes scale and slides, Low Power shortens springs.
enum CrystalMotion {
    static func pressScale(_ scale: Double, reduceMotion: Bool) -> Double { reduceMotion ? 1 : scale }

    static func slide(reduceMotion: Bool, lowPower: Bool) -> Animation { .token(.pop, lowPower: lowPower, reduceMotion: reduceMotion) }
}

private struct CrystalButtonModifier: ViewModifier {
    let kind: ButtonKind
    let small: Bool
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .buttonStyle(CrystalButtonStyle(kind, small: small))
            .focused($focused)
            .focusEffectDisabled()
            .environment(\.crystalButtonFocused, focused)
    }
}

public extension View {
    /// A Crystal pill button (D-033) with the design's own keyboard focus ring. Use this rather than
    /// `.buttonStyle(CrystalButtonStyle(...))`, which cannot know when its button has focus.
    func crystalButton(_ kind: ButtonKind = .primary, small: Bool = false) -> some View {
        modifier(CrystalButtonModifier(kind: kind, small: small))
    }

    /// Words that can be pressed: for what matters least on a page.
    func quietButton() -> some View { modifier(QuietButtonModifier()) }

    /// Shows a spinner (loading) or a one-word result (success) in a Crystal pill button, keeping its width.
    func buttonFeedback(_ feedback: ButtonFeedback) -> some View { environment(\.crystalButtonFeedback, feedback) }

    /// A clean row on reading glass (D-020).
    func row() -> some View {
        padding(.vertical, 10).padding(.horizontal, 14).glass(.reading, cornerRadius: RadiusToken.row.rawValue)
    }
}

public extension View {
    /// The design's ring around a control that has the keyboard.
    func focusRing(_ shape: some InsettableShape, isShown: Bool, dark: Bool) -> some View {
        overlay {
            if isShown {
                let ring = ButtonLook.focusRing(dark: dark)
                shape.inset(by: -(ring.offset + ring.width / 2)).stroke(Color(ring.color), lineWidth: ring.width)
            }
        }
    }
}

private struct QuietButtonModifier: ViewModifier {
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content.buttonStyle(QuietButtonStyle()).focused($focused).focusEffectDisabled().environment(\.crystalButtonFocused, focused)
    }
}

private struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { QuietButtonBody(configuration: configuration) }
}

private struct QuietButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.crystalButtonFocused) private var isFocused
    @Environment(\.designAppearance) private var appearance
    @State private var hovering = false

    var body: some View {
        EnabledLook { isEnabled in
            configuration.label.designType(.callout)
                .foregroundStyle(Color.token(hovering || configuration.isPressed ? .textPrimary : .textSecondary, in: appearance))
                .padding(.horizontal, 4).frame(minWidth: 28, minHeight: 28).contentShape(Rectangle())
                .focusRing(RoundedRectangle(cornerRadius: 8, style: .continuous).inset(by: 2), isShown: isFocused, dark: appearance.dark)
                .opacity(isEnabled ? 1 : 0.4)
        }
        .onHover { hovering = $0 }
    }
}

/// Sends away something that would stay.
public struct CloseButton: View {
    let action: () -> Void

    public init(action: @escaping () -> Void) { self.action = action }

    public var body: some View {
        Button(action: action) { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)) }.quietButton().accessibilityLabel("Close").help("Close")
    }
}

/// A Crystal pill button (D-033).
public struct CrystalButtonStyle: ButtonStyle {
    let kind: ButtonKind
    let small: Bool

    public init(_ kind: ButtonKind = .primary, small: Bool = false) {
        self.kind = kind; self.small = small
    }

    public func makeBody(configuration: Configuration) -> some View {
        CrystalButtonBody(configuration: configuration, kind: kind, small: small)
    }
}

private struct CrystalButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: ButtonKind
    let small: Bool
    @Environment(\.crystalButtonFocused) private var isFocused
    @Environment(\.designAppearance) private var appearance
    @Environment(\.crystalButtonFeedback) private var feedback
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    var body: some View { EnabledLook(content: button) }

    @ViewBuilder private func button(_ isEnabled: Bool) -> some View {
        let phase: ControlPhase = !isEnabled ? .disabled : configuration.isPressed ? .pressed : hovering ? .hover : .normal
        let look = ButtonLook.button(kind, phase, in: appearance)
        Group {
            if kind == .icon { surface(Circle(), look: look) } else { surface(Capsule(), look: look) }
        }
        .scaleEffect(CrystalMotion.pressScale(look.scale, reduceMotion: reduceMotion))
        .opacity(look.opacity)
        .animation(reduceMotion ? nil : .token(.press, lowPower: appearance.lowPower), value: configuration.isPressed)
        .onHover { hovering = $0 }
    }

    private func surface<S: InsettableShape>(_ shape: S, look: ButtonLook) -> some View {
        label(look)
            .designType(small ? .chip : .button)
            .foregroundStyle(Color(look.text))
            .padding(.horizontal, kind == .icon ? 0 : (small ? 12 : 16))
            .padding(.vertical, kind == .icon ? 0 : (small ? 5 : 8))
            .frame(width: kind == .icon ? 32 : nil, height: kind == .icon ? 32 : nil)
            .frame(minWidth: 28, minHeight: 28)
            .background {
                // Hover brightening is already in the fills (ButtonLook), so it never fades the text.
                shape.fill(LinearGradient(colors: [.fill(look.top, dark: appearance.dark), .fill(look.bottom, dark: appearance.dark)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color(look.glow?.color ?? RGBA(red: 0, green: 0, blue: 0, alpha: 0)), radius: (look.glow?.blur ?? 0) / 2, y: look.glow?.y ?? 0)
            }
            .overlay {
                shape.inset(by: look.rimWidth).strokeBorder(
                    LinearGradient(colors: [Color(look.highlight), Color(look.highlight.opacity(0))], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35)), lineWidth: 1)
                shape.strokeBorder(Color(look.rim), lineWidth: look.rimWidth)
            }
            .focusRing(shape, isShown: isFocused, dark: appearance.dark)
            .contentShape(shape)
    }

    @ViewBuilder private func label(_ look: ButtonLook) -> some View {
        switch feedback {
        case .none:
            configuration.label
        case .loading:
            // The spinner sits in the left padding, so the button keeps its width.
            configuration.label.overlay(alignment: .leading) {
                ProgressView().controlSize(.mini).tint(Color(look.text)).offset(x: small ? -11 : -14)
            }
        case .success(let word):
            ZStack { configuration.label.hidden(); Text(word) }
        }
    }
}

/// A small button at the end of a field, such as a calendar.
public struct FieldButton {
    let symbol: String, label: String
    let action: () -> Void

    public init(symbol: String, label: String, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.action = action
    }
}

/// A recessed glass field with its label above and, when there is one, its error below (D-034).
public struct CrystalField: View {
    let label: String
    @Binding var text: String
    let error: String?
    let prompt: String
    let button: FieldButton?
    let showsLabel: Bool
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Without its label in a row that already says it. VoiceOver hears it in any case.
    public init(_ label: String, text: Binding<String>, error: String? = nil, prompt: String = "", button: FieldButton? = nil, showsLabel: Bool = true) {
        self.label = label; self._text = text; self.error = error; self.prompt = prompt; self.button = button; self.showsLabel = showsLabel
    }

    public var body: some View { EnabledLook(content: field) }

    @ViewBuilder private func field(_ isEnabled: Bool) -> some View {
        let state: FieldState = !isEnabled ? .disabled : error != nil ? (focused ? .focusedError : .error) : (focused ? .focused : .normal)
        let look = ControlLook.field(state, in: appearance)
        let shape = RoundedRectangle(cornerRadius: RadiusToken.control.rawValue, style: .continuous)
        VStack(alignment: .leading, spacing: 5) {
            // The field itself carries the label for VoiceOver, so the caption is not read twice.
            if showsLabel { Text(label).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance)).accessibilityHidden(true) }
            // Always a prompt (possibly empty): with none, macOS shows the label again inside the empty field.
            TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(Color.token(.textSecondary, in: appearance).opacity(0.8)))
                .textFieldStyle(.plain)
                .designType(.body)
                .foregroundStyle(Color(look.text))
                .focused($focused)
                // Here and not further out, where they would name the button too. With a prompt, macOS gives VoiceOver
                // the prompt and drops the label.
                .accessibilityLabel(label)
                .accessibilityHint(error ?? "")
                .padding(.vertical, 7)
                .padding(.leading, 11)
                .padding(.trailing, button == nil ? 11 : 36)
                .overlay(alignment: .trailing) {
                    if let button {
                        Button(action: button.action) {
                            Image(systemName: button.symbol).foregroundStyle(Color.token(.brandBlue, in: appearance))
                                .frame(width: 32, height: 28).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(button.label)
                        .help(button.label)
                    }
                }
                .background(shape.fill(Color.fill(look.fill, dark: appearance.dark)))
                .overlay { InnerShadow(shape: shape, shadow: look.innerShadow) }
                .overlay(shape.strokeBorder(Color(look.rim), lineWidth: look.rimWidth))
                .overlay {
                    if let ring = look.ring {
                        shape.inset(by: -(ring.offset + ring.width / 2)).stroke(Color(ring.color), lineWidth: ring.width)
                    }
                }
            if let error {
                Text(error).designType(.caption).foregroundStyle(Color.token(.urgentText, dark: appearance.dark))
            }
        }
        .opacity(look.opacity)
        .animation(reduceMotion ? nil : .token(.press, lowPower: appearance.lowPower), value: focused)
        .onChange(of: error) { _, newError in
            if let newError { AccessibilityNotification.Announcement(newError).post() }
        }
    }
}

/// What makes a field, a switch and a slider sit pressed into the glass.
private struct InnerShadow<S: Shape>: View {
    let shape: S
    let shadow: DesignShadow

    var body: some View { shape.stroke(Color(shadow.color), lineWidth: 2).blur(radius: shadow.blur / 2).offset(y: shadow.y).mask(shape) }
}

/// A switch: a raised crystal track when on, recessed glass when off (D-034).
public struct CrystalToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View { CrystalSwitch(configuration: configuration) }
}

private struct CrystalSwitch: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let look = ControlLook.toggle(on: configuration.isOn, in: appearance)
        HStack(spacing: 12) {
            configuration.label.designType(.body).foregroundStyle(Color.token(.textPrimary, dark: appearance.dark))
                .accessibilityHidden(true)   // The switch says it.
            Spacer(minLength: 0)
            Button { configuration.isOn.toggle() } label: {
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [.fill(look.top, dark: appearance.dark), .fill(look.bottom, dark: appearance.dark)], startPoint: .top, endPoint: .bottom))
                        .overlay { if !configuration.isOn { InnerShadow(shape: Capsule(), shadow: ControlLook.field(.normal, in: appearance).innerShadow) } }
                        .overlay(Capsule().strokeBorder(Color(look.rim), lineWidth: look.rimWidth))
                    Circle().fill(Color(look.knob))
                        .frame(width: SwitchMetrics.knob, height: SwitchMetrics.knob)
                        .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
                        .offset(x: (SwitchMetrics.trackHeight - SwitchMetrics.knob) / 2 + look.knobOffset)
                }
                .frame(width: SwitchMetrics.trackWidth, height: SwitchMetrics.trackHeight)
                .animation(reduceMotion ? .linear(duration: MotionTiming.reducedFade) : .easeInOut(duration: SwitchMetrics.duration), value: configuration.isOn)
                // A 28 pt target around the 20 pt track (D-041).
                .frame(minWidth: 40, minHeight: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // One switch with its name, also when the Tab key lands on it.
            .accessibilityLabel { _ in configuration.label }
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(configuration.isOn ? "On" : "Off")
        }
        .modifier(PaleWhenDisabled())
    }
}

private struct PaleWhenDisabled: ViewModifier {
    func body(content: Content) -> some View { EnabledLook { content.opacity($0 ? 1 : 0.4) } }
}

/// Equally wide parts. Where that is too narrow for the longest word, each part gets what it needs and a share of the rest.
struct Segments: Layout {
    static func widths(_ own: [CGFloat], in width: CGFloat?) -> [CGFloat] {
        guard let widest = own.max() else { return [] }
        let count = CGFloat(own.count)
        guard let width, width.isFinite else { return own.map { _ in widest } }
        if width >= widest * count { return own.map { _ in width / count } }
        let rest = (width - own.reduce(0, +)) / count
        return own.map { max($0 + rest, 0) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let own = subviews.map { $0.sizeThatFits(.unspecified) }
        return CGSize(width: Self.widths(own.map(\.width), in: proposal.width).reduce(0, +), height: own.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (view, width) in zip(subviews, Self.widths(subviews.map { $0.sizeThatFits(.unspecified).width }, in: bounds.width)) {
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width
        }
    }
}

/// A segmented choice: a recessed track with the chosen option raised (D-034). Left and right arrows move the choice, and
/// Space goes to the next one.
public struct CrystalSegmented<Value: Hashable>: View {
    let label: String
    @Binding var selection: Value
    let options: [(Value, String)]
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pill
    @FocusState private var focused: Bool

    public init(_ label: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.label = label; self._selection = selection; self.options = options
    }

    public var body: some View {
        let look = ControlLook.segment(in: appearance)
        Segments {
            ForEach(options.indices, id: \.self) { index in
                let value = options[index].0
                let chosen = value == selection
                Button { selection = value } label: {
                    Text(options[index].1)
                        .designType(chosen ? .chip : .callout)
                        .foregroundStyle(Color(chosen ? look.selectedText : look.text))
                        .lineLimit(1)
                        .padding(.vertical, 5)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity)
                        .background {
                            if chosen {
                                Capsule().fill(LinearGradient(colors: [.fill(look.selectedTop, dark: appearance.dark), .fill(look.selectedBottom, dark: appearance.dark)], startPoint: .top, endPoint: .bottom))
                                    .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                                    // With Reduce Motion the pill fades to its new place instead of sliding.
                                    .matchedGeometryEffect(id: reduceMotion ? "pill-\(index)" : "pill", in: pill)
                            }
                        }
                        .frame(minHeight: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusable(false)   // One stop for the Tab key; the arrows choose.
            }
        }
        .padding(2)
        .background {
            // Recessed like a field: the same inner shadow, so the track reads on light glass.
            let inner = ControlLook.field(.normal, in: appearance).innerShadow
            Capsule().fill(Color.fill(look.track, dark: appearance.dark))
                .overlay { Capsule().stroke(Color(inner.color), lineWidth: 2).blur(radius: inner.blur / 2).offset(y: inner.y).mask(Capsule()) }
                .overlay(Capsule().strokeBorder(Color(look.trackRim), lineWidth: look.trackRimWidth))
        }
        .animation(CrystalMotion.slide(reduceMotion: reduceMotion, lowPower: appearance.lowPower), value: selection)
        .focusRing(Capsule(), isShown: focused, dark: appearance.dark)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        // One element with its name and what is chosen, as the Tab key finds it. Each choice is an action, for VoiceOver and
        // Voice Control. A button, because macOS gives the value of an element without a role to nobody.
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(label)
        .accessibilityValue(options.first { $0.0 == selection }?.1 ?? "")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(1)
            case .decrement: move(-1)
            @unknown default: break
            }
        }
        .accessibilityAction { next() }
        .accessibilityActions {
            ForEach(options.indices, id: \.self) { index in Button(options[index].1) { selection = options[index].0 } }
        }
        .onKeyPress(.leftArrow) { move(-1); return .handled }
        .onKeyPress(.rightArrow) { move(1); return .handled }
        .onKeyPress(.space) { next(); return .handled }
    }

    /// After the last one comes the first.
    private func next() {
        guard let index = options.firstIndex(where: { $0.0 == selection }) else { return }
        selection = options[(index + 1) % options.count].0
    }

    private func move(_ step: Int) {
        guard let index = options.firstIndex(where: { $0.0 == selection }) else { return }
        selection = options[min(max(index + step, 0), options.count - 1)].0
    }
}

/// − and + beside the value (D-034).
public struct CrystalStepper: View {
    let label: String
    @Binding var value: Int
    let step: Int
    let range: ClosedRange<Int>
    let unit: String
    let one: String?
    let repeats: Bool

    /// `one` is the unit of a single one: "1 commit", "2 commits". With `repeats`, − and + go on while they are held
    /// down: only where not every step writes the file.
    public init(_ label: String, value: Binding<Int>, step: Int = 1, range: ClosedRange<Int>, unit: String = "", one: String? = nil, repeats: Bool = false) {
        self.repeats = repeats; self.label = label; self._value = value; self.step = step; self.range = range; self.unit = unit; self.one = one
    }

    static func text(_ value: Int, unit: String, one: String?) -> String {
        let unit = value == 1 ? one ?? unit : unit
        return unit.isEmpty ? "\(value)" : "\(value) \(unit)"
    }

    private func text(_ value: Int) -> String { Self.text(value, unit: unit, one: one) }

    public var body: some View {
        HStack(spacing: 6) {
            Button { change(-step) } label: { Image(systemName: "minus") }
                .crystalButton(.icon)
                .disabled(value <= range.lowerBound)
                .accessibilityLabel("Decrease \(label)")
            // As wide as its longest number, so that the + stays where it is.
            CrystalChip(text(value), tone: .quiet, widest: [text(range.lowerBound), text(range.upperBound)].max { $0.count < $1.count })
                .accessibilityLabel(label)
                .accessibilityValue(text(value))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: change(step)
                    case .decrement: change(-step)
                    @unknown default: break
                    }
                }
            Button { change(step) } label: { Image(systemName: "plus") }
                .crystalButton(.icon)
                .disabled(value >= range.upperBound)
                .accessibilityLabel("Increase \(label)")
        }
        .buttonRepeatBehavior(repeats ? .enabled : .disabled)
        .accessibilityElement(children: .contain)
    }

    private func change(_ delta: Int) { value = min(max(value + delta, range.lowerBound), range.upperBound) }
}

/// A value between two ends: a recessed track, filled up to a white knob (D-034). The arrow keys move it.
public struct CrystalSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    /// The mouse stops at each step too.
    private let snaps: Bool
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance
    private static let track = 5.0, knob = 16.0

    /// `step` is one press of an arrow key, and what the mouse can reach. Without it, the keys go a twentieth of the way.
    public init(_ label: String, value: Binding<Double>, in range: ClosedRange<Double>, step: Double? = nil) {
        self.label = label; self._value = value; self.range = range; snaps = step != nil
        self.step = step ?? (range.upperBound - range.lowerBound) / 20
    }

    private var fraction: Double { min(max((value - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1) }

    public var body: some View {
        let field = ControlLook.field(.normal, in: appearance)
        GeometryReader { space in
            let way = max(space.size.width - Self.knob, 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.token(.brandBlue, in: appearance).opacity(0.18))
                    .overlay { InnerShadow(shape: Capsule(), shadow: field.innerShadow) }
                    .overlay(Capsule().strokeBorder(Color(field.rim), lineWidth: field.rimWidth))
                    .frame(height: Self.track)
                Capsule().fill(Color.token(.brandBlue, in: appearance)).frame(width: Self.knob / 2 + way * fraction, height: Self.track)
                Circle().fill(.white)
                    .overlay(Circle().strokeBorder(Color(ControlLook.strongEdge(dark: false)).opacity(appearance.increaseContrast || appearance.highContrastGlass ? 1 : 0.12)))
                    .shadow(color: .black.opacity(0.28), radius: 2, y: 1)
                    .frame(width: Self.knob, height: Self.knob)
                    .focusRing(Circle(), isShown: focused, dark: appearance.dark)
                    .offset(x: way * fraction)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { set(to: ($0.location.x - Self.knob / 2) / way) })
        }
        .frame(height: 28)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { move(-1) }
        .onKeyPress(.rightArrow) { move(1) }
        .onKeyPress(.downArrow) { move(-1) }
        .onKeyPress(.upArrow) { move(1) }
        .accessibilityRepresentation { Slider(value: $value, in: range, step: step) { Text(label) } }
    }

    private func set(to fraction: Double) {
        let new = Self.value(at: fraction, in: range, step: snaps ? step : nil)
        if new != value { value = new }
    }

    static func value(at fraction: Double, in range: ClosedRange<Double>, step: Double?) -> Double {
        let way = min(max(fraction, 0), 1) * (range.upperBound - range.lowerBound)
        return min(range.lowerBound + (step.map { (way / $0).rounded() * $0 } ?? way), range.upperBound)
    }

    private func move(_ direction: Double) -> KeyPress.Result {
        value = min(max(value + direction * step, range.lowerBound), range.upperBound)
        return .handled
    }
}

/// A small pill carrying a number or a word (D-020).
public struct CrystalChip: View {
    let text: Text
    let tone: ChipTone
    let widest: String?
    let isLarge: Bool
    @Environment(\.designAppearance) private var appearance

    /// `widest` keeps room for a longer text. `isLarge` is for a chip in a display sentence.
    public init(_ text: String, tone: ChipTone = .accent, widest: String? = nil, isLarge: Bool = false) {
        self.init(Text(text), tone: tone, widest: widest, isLarge: isLarge)
    }

    /// For a text with a symbol in it.
    public init(_ text: Text, tone: ChipTone = .accent, widest: String? = nil, isLarge: Bool = false) {
        self.text = text; self.tone = tone; self.widest = widest; self.isLarge = isLarge
    }

    public var body: some View {
        let look = ControlLook.chip(tone, in: appearance)
        ZStack {
            if let widest { Text(widest).hidden() }
            text
        }
            .designType(isLarge ? .title : .chip)
            .foregroundStyle(Color(look.text))
            .lineLimit(1)
            .padding(.vertical, isLarge ? 3 : 5)
            .padding(.horizontal, isLarge ? 14 : 10)
            .background(Capsule().fill(Color.fill(look.fill, dark: appearance.dark)))
            .overlay {
                if let rim = look.rim { Capsule().strokeBorder(Color(rim), lineWidth: look.rimWidth) }
            }
    }
}
