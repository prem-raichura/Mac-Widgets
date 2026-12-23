import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

extension WidgetLook.Surface {
    var title: String {
        switch self {
        case .plain: "Crystal"
        case .gradient: "Colour"
        case .photo: "Photo"
        case .theme: "Theme"
        case .cover: "Cover"
        }
    }
}

/// What one tool of Widget Studio changes, on a small floating panel. Everything shows on the stage at once.
struct StudioPanel: View {
    let tool: StudioTool
    let model: AppModel
    let photoProblem: String?
    let hasPhoto: Bool
    let choosePhoto: () -> Void
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var draft: StudioDraft { model.style }

    private func look<Value>(_ path: WritableKeyPath<WidgetLook, Value>) -> Binding<Value> {
        Binding(get: { draft.look[keyPath: path] }, set: { draft.look[keyPath: path] = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tool.title).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance)).accessibilityAddTraits(.isHeader)
            content
        }
        .padding(14)
        .frame(width: 380, alignment: .leading)
        .glass(.floating, cornerRadius: RadiusToken.tile.rawValue)
        .elevation(.e4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tool.title)
    }

    @ViewBuilder private var content: some View {
        switch tool {
        case .content: StudioContent(model: model)
        case .layout: CrystalSegmented("Layout", selection: look(\.layout), options: [(.standard, "Standard"), (.sentence, "Sentence")])
        case .type:
            HStack(spacing: 6) { ForEach(WidgetLook.Face.allCases, id: \.self) { face($0) } }
            CrystalSegmented("Weight", selection: look(\.weight), options: WidgetLook.Weight.allCases.map { ($0, $0.rawValue.capitalized) })
        case .colour: HStack(spacing: 10) { ForEach(WidgetLook.Accent.allCases, id: \.self) { colour($0) } }
        case .background: background
        case .dim: CrystalSlider("Dim", value: look(\.dim), in: WidgetLook.dimmingRange)
        case .spacing:
            CrystalSegmented("Cells", selection: look(\.shape), options: [(.squares, "Squares"), (.dots, "Dots")])
            CrystalSlider("Spacing", value: look(\.spacing), in: 0.06...0.35)
        case .motion:
            CrystalSegmented("Motion", selection: look(\.motion), options: WidgetLook.Motion.allCases.map { ($0, $0.rawValue.capitalized) })
            if reduceMotion { QuietText("Reduce Motion is on, so nothing moves.") }
        }
    }

    @ViewBuilder private var background: some View {
        let current = draft.look.background
        // Photo comes last: stepping onto it with an arrow key asks for a file, and nothing may lie behind that.
        let surfaces = WidgetLook.Surface.allCases.filter { $0 != .photo && ($0 != .theme || draft.settings.vibe.shows(.widgets)) && ($0 != .cover || draft.kind == .song) } + [.photo]
        CrystalSegmented("Background", selection: Binding(get: { current }, set: { surface in
            if surface == .photo, !hasPhoto || draft.look.photo == nil { choosePhoto() } else { draft.look.background = surface }
        }), options: surfaces.map { ($0, $0.title) })
        if let photoProblem { RowNote(line: LiveLine(photoProblem, isProblem: true)) { _ in } }
        if current == .photo {
            if !hasPhoto { QuietText("The photo is gone. Choose another one.") }
            CrystalSegmented("Crop", selection: look(\.position), options: [(.start, "Start"), (.center, "Center"), (.end, "End")])
            Button("Choose photo…", action: choosePhoto).crystalButton(.secondary, small: true)
        }
    }

    private func face(_ face: WidgetLook.Face) -> some View {
        ChoiceTile(name: face.rawValue.capitalized, isChosen: draft.look.font == face) { draft.look.font = face } sample: {
            Text("Aa\(Text("1").font(face.font(size: 18, weight: .regular, for: .number)))").font(face.font(size: 20, weight: .regular))
        }
    }

    private func colour(_ accent: WidgetLook.Accent) -> some View {
        ColourDot(name: accent.rawValue.capitalized, color: accent.color(dark: appearance.dark), isChosen: draft.look.accent == accent) { draft.look.accent = accent }
    }
}

/// A sample with its name under it.
private struct ChoiceTile<Sample: View>: View {
    let name: String
    let isChosen: Bool
    let action: () -> Void
    @ViewBuilder let sample: Sample
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: RadiusToken.control.rawValue, style: .continuous), blue = Color.token(.brandBlue, in: appearance)
        Button(action: action) {
            VStack(spacing: 3) {
                sample
                Text(name).designType(.caption).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(Color.token(.textPrimary, in: appearance))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(blue.opacity(isChosen ? 0.14 : 0.05), in: shape)
            .overlay { if isChosen { shape.strokeBorder(blue, lineWidth: 1.5) } }
            .focusRing(shape, isShown: focused, dark: appearance.dark)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .focused($focused)
        .focusEffectDisabled()
        .accessibilityLabel(name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private struct ColourDot: View {
    let name: String
    let color: Color
    let isChosen: Bool
    let action: () -> Void
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        Button(action: action) {
            Circle().fill(color).frame(width: 22, height: 22)
                .overlay { if isChosen { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(appearance.dark ? .black : .white) } }
                .focusRing(Circle(), isShown: focused, dark: appearance.dark)
                .frame(width: 28, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focused)
        .focusEffectDisabled()
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
