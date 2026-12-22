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

extension EnvironmentValues {
    var crystalButtonFeedback: ButtonFeedback {
        get { self[ButtonFeedbackKey.self] }
        set { self[ButtonFeedbackKey.self] = newValue }
    }
}

public extension View {
    /// Shows a spinner (loading) or a one-word result (success) in a Crystal pill button, keeping its width.
    func buttonFeedback(_ feedback: ButtonFeedback) -> some View { environment(\.crystalButtonFeedback, feedback) }

    /// A clean row on reading glass (D-020).
    func row() -> some View {
        padding(.vertical, 10).padding(.horizontal, 14).glass(.reading, cornerRadius: RadiusToken.row.rawValue)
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
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused
    @Environment(\.designAppearance) private var appearance
    @Environment(\.crystalButtonFeedback) private var feedback
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    var body: some View {
        let phase: ControlPhase = !isEnabled ? .disabled : configuration.isPressed ? .pressed : hovering ? .hover : .normal
        let look = ButtonLook.button(kind, phase, in: appearance)
        Group {
            if kind == .icon { surface(Circle(), look: look) } else { surface(Capsule(), look: look) }
        }
        .scaleEffect(look.scale)
        .opacity(look.opacity)
        .animation(reduceMotion ? nil : .token(.press), value: configuration.isPressed)
        .onHover { hovering = $0 }
        .focusEffectDisabled()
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
                shape.fill(LinearGradient(colors: [Color(look.top), Color(look.bottom)], startPoint: .top, endPoint: .bottom))
                    .brightness(look.brightness)
                    .shadow(color: Color(look.glow?.color ?? RGBA(red: 0, green: 0, blue: 0, alpha: 0)), radius: (look.glow?.blur ?? 0) / 2, y: look.glow?.y ?? 0)
            }
            .overlay {
                shape.inset(by: look.rimWidth).strokeBorder(
                    LinearGradient(colors: [Color(look.highlight), Color(look.highlight.opacity(0))], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35)), lineWidth: 1)
                shape.strokeBorder(Color(look.rim), lineWidth: look.rimWidth)
            }
            .overlay {
                if isFocused {
                    let ring = ButtonLook.focusRing(dark: appearance.dark)
                    shape.inset(by: -(ring.offset + ring.width / 2)).stroke(Color(ring.color), lineWidth: ring.width)
                }
            }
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

/// A recessed glass field with its label above and, when there is one, its error below (D-034).
public struct CrystalField: View {
    let label: String
    @Binding var text: String
    let error: String?
    let prompt: String
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.designAppearance) private var appearance

    public init(_ label: String, text: Binding<String>, error: String? = nil, prompt: String = "") {
        self.label = label; self._text = text; self.error = error; self.prompt = prompt
    }

    public var body: some View {
        let state: FieldState = !isEnabled ? .disabled : error != nil ? (focused ? .focusedError : .error) : (focused ? .focused : .normal)
        let look = ControlLook.field(state, in: appearance)
        let shape = RoundedRectangle(cornerRadius: RadiusToken.control.rawValue, style: .continuous)
        VStack(alignment: .leading, spacing: 5) {
            Text(label).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance))
            TextField(label, text: $text, prompt: prompt.isEmpty ? nil : Text(prompt))
                .textFieldStyle(.plain)
                .designType(.body)
                .foregroundStyle(Color(look.text))
                .focused($focused)
                .padding(.vertical, 7)
                .padding(.horizontal, 11)
                .background(shape.fill(Color(look.fill)))
                .overlay {
                    // The inner shadow that makes the field sit pressed into the glass.
                    shape.stroke(Color(look.innerShadow.color), lineWidth: 2)
                        .blur(radius: look.innerShadow.blur / 2)
                        .offset(y: look.innerShadow.y)
                        .mask(shape)
                }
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
        .animation(.token(.press), value: focused)
    }
}

/// A switch: a raised crystal track when on, recessed glass when off (D-034).
public struct CrystalToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View { CrystalSwitch(configuration: configuration) }
}

private struct CrystalSwitch: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.designAppearance) private var appearance
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let look = ControlLook.toggle(on: configuration.isOn, in: appearance)
        HStack(spacing: 12) {
            configuration.label.designType(.body).foregroundStyle(Color.token(.textPrimary, dark: appearance.dark))
            Spacer(minLength: 0)
            Button { configuration.isOn.toggle() } label: {
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [Color(look.top), Color(look.bottom)], startPoint: .top, endPoint: .bottom))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(appearance.dark ? 0.14 : 0.6), lineWidth: 1))
                    Circle().fill(Color(look.knob))
                        .frame(width: SwitchMetrics.knob, height: SwitchMetrics.knob)
                        .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
                        .offset(x: (SwitchMetrics.trackHeight - SwitchMetrics.knob) / 2 + look.knobOffset)
                }
                .frame(width: SwitchMetrics.trackWidth, height: SwitchMetrics.trackHeight)
                .animation(reduceMotion ? .linear(duration: MotionTiming.reducedFade) : .easeInOut(duration: SwitchMetrics.duration), value: configuration.isOn)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(configuration.isOn ? "On" : "Off")
        }
        .opacity(isEnabled ? 1 : 0.4)
    }
}

/// A segmented choice: a recessed track with the chosen option raised (D-034). Left and right arrows move the choice.
public struct CrystalSegmented<Value: Hashable>: View {
    let label: String
    @Binding var selection: Value
    let options: [(Value, String)]
    @Environment(\.designAppearance) private var appearance
    @Namespace private var pill

    public init(_ label: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.label = label; self._selection = selection; self.options = options
    }

    public var body: some View {
        let look = ControlLook.segment(in: appearance)
        HStack(spacing: 0) {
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
                                Capsule().fill(LinearGradient(colors: [Color(look.selectedTop), Color(look.selectedBottom)], startPoint: .top, endPoint: .bottom))
                                    .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(3)
        .background {
            // Recessed like a field: the same inner shadow, so the track reads on light glass.
            let inner = ControlLook.field(.normal, in: appearance).innerShadow
            Capsule().fill(Color(look.track))
                .overlay { Capsule().stroke(Color(inner.color), lineWidth: 2).blur(radius: inner.blur / 2).offset(y: inner.y).mask(Capsule()) }
                .overlay(Capsule().strokeBorder(Color.white.opacity(appearance.dark ? 0.10 : 0.7), lineWidth: 1))
        }
        .animation(.token(.pop), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .focusable()
        .onKeyPress(.leftArrow) { move(-1); return .handled }
        .onKeyPress(.rightArrow) { move(1); return .handled }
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

    public init(_ label: String, value: Binding<Int>, step: Int = 1, range: ClosedRange<Int>) {
        self.label = label; self._value = value; self.step = step; self.range = range
    }

    public var body: some View {
        HStack(spacing: 6) {
            Button { change(-step) } label: { Image(systemName: "minus") }
                .buttonStyle(CrystalButtonStyle(.icon))
                .disabled(value <= range.lowerBound)
                .accessibilityLabel("Less \(label)")
            CrystalChip("\(value)", tone: .quiet)
            Button { change(step) } label: { Image(systemName: "plus") }
                .buttonStyle(CrystalButtonStyle(.icon))
                .disabled(value >= range.upperBound)
                .accessibilityLabel("More \(label)")
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(step)
            case .decrement: change(-step)
            @unknown default: break
            }
        }
    }

    private func change(_ delta: Int) { value = min(max(value + delta, range.lowerBound), range.upperBound) }
}

/// A small pill carrying a number or a word (D-020).
public struct CrystalChip: View {
    let text: String
    let tone: ChipTone
    @Environment(\.designAppearance) private var appearance

    public init(_ text: String, tone: ChipTone = .accent) {
        self.text = text; self.tone = tone
    }

    public var body: some View {
        let look = ControlLook.chip(tone, in: appearance)
        Text(text)
            .designType(.chip)
            .foregroundStyle(Color(look.text))
            .lineLimit(1)
            .padding(.vertical, 5)
            .padding(.horizontal, 10)
            .background(Capsule().fill(Color(look.fill)))
            .overlay {
                if let rim = look.rim { Capsule().strokeBorder(Color(rim), lineWidth: 1) }
            }
    }
}
