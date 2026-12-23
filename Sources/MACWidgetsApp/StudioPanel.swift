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
    /// A background that still needs something: a photo, or a theme.
    @State private var wanted: WidgetLook.Surface?
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var draft: StudioDraft { model.style }

    private func look<Value>(_ path: WritableKeyPath<WidgetLook, Value>) -> Binding<Value> {
        Binding(get: { draft.look[keyPath: path] }, set: { draft.look[keyPath: path] = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tool.title).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance)).accessibilityAddTraits(.isHeader)
            // The room around it is for the rings of what has the keyboard.
            HugHeight { ScrollView { VStack(alignment: .leading, spacing: 10) { content }.frame(maxWidth: .infinity, alignment: .leading).padding(5) }.scrollBounceBehavior(.basedOnSize).frame(maxHeight: 330) }
                .padding(-5)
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
        case .dim: if draft.look.background == .plain { QuietText("Crystal cannot be dimmed. Choose another background to dim it.") } else { dim }
        case .spacing:
            slider("Margin", look(\.margin), WidgetLook.marginRange)
            if draft.kind.hasCells {
                CrystalSegmented("Cells", selection: look(\.shape), options: [(.squares, "Squares"), (.dots, "Dots")])
                slider("Gaps", look(\.spacing), 0.06...0.35)
            }
        case .motion:
            CrystalSegmented("Motion", selection: look(\.motion), options: WidgetLook.Motion.allCases.map { ($0, $0.rawValue.capitalized) })
            if reduceMotion { QuietText("Reduce Motion is on, so nothing moves.") }
        }
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack(spacing: 12) {
            Text(title).designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance)).frame(width: 60, alignment: .leading).accessibilityHidden(true)
            CrystalSlider(title, value: value, in: range)
        }
    }

    /// A photo is always dark enough for white words. The others are readable by themselves, and get calmer.
    @ViewBuilder private var dim: some View {
        if draft.look.background == .photo { slider("Dim", look(\.dim), WidgetLook.dimmingRange) } else { slider("Dim", look(\.shade), WidgetLook.shadeRange) }
        // The stage shows crystal then, which does not change.
        let theme = draft.settings.vibe.theme(on: model.today)
        if draft.look.background == .theme, theme == .none { QuietText("No theme shows today. You see this when one does.") }
        if draft.look.background == .theme, theme.daylight != nil { QuietText("In light mode this makes the picture lighter, because its words are dark.") }
        if draft.look.background == .cover { QuietText("You see this while a song is there.") }
    }

    @ViewBuilder private var background: some View {
        let vibe = draft.settings.vibe, current = wanted ?? draft.look.background
        CrystalSegmented("Background", selection: Binding(get: { current }, set: choose),
                         options: ([.plain, .photo, .theme, .gradient] + (draft.kind == .song ? [.cover] : [])).map { (surface: WidgetLook.Surface) in (surface, surface.title) })
            .onChange(of: draft.look.background) { wanted = nil }
        if let photoProblem { RowNote(line: LiveLine(photoProblem, isProblem: true)) { _ in } }
        if current == .photo {
            if wanted == nil {
                if !hasPhoto { QuietText("The photo is gone. Choose another one.") }
                CrystalSegmented("Crop", selection: look(\.position), options: [(.start, "Start"), (.center, "Centre"), (.end, "End")])
            }
            Button("Choose photo…", action: choosePhoto).crystalButton(hasPhoto && wanted == nil ? .secondary : .primary, small: true)
        } else if wanted == .theme {
            if vibe.theme == .none, !vibe.festivals {
                QuietText("Use a theme first.")
                Button("Open Themes") { model.show(.themes) }.crystalButton(.primary, small: true)
            } else {
                QuietText("Themes are off for widgets. This turns them on for every widget without a style of its own.")
                Button("Turn on") { turnOnThemes() }.crystalButton(.primary, small: true)
            }
        }
        if wanted == nil, current != .plain { dim }
    }

    /// The arrow keys pass over every background, so none of them may open anything by itself.
    private func choose(_ surface: WidgetLook.Surface) {
        let isReady = switch surface {
        case .photo: hasPhoto && draft.look.photo != nil
        case .theme: draft.settings.vibe.shows(.widgets)
        case .plain, .gradient, .cover: true
        }
        wanted = isReady || surface == draft.look.background ? nil : surface
        if isReady { draft.look.background = surface }
    }

    private func turnOnThemes() {
        guard model.update({ $0.studio.vibe.set(.widgets, shown: true) }) else { return }
        draft.look.background = .theme
        wanted = nil
    }

    private func face(_ face: WidgetLook.Face) -> some View {
        ChoiceTile(name: face.rawValue.capitalized, isChosen: draft.look.font == face) { draft.look.font = face } sample: {
            Text("Aa\(Text("1").font(face.font(size: 18, weight: .regular)))").font(face.font(size: 20, weight: .regular, script: true))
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
