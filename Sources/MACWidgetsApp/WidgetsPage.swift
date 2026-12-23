import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

/// Widget Studio: one widget on a stage (D-024). Its tools are in the `StudioDock` at the bottom of the window.
struct WidgetsPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    @State private var showsSample = false
    @State private var showsTomorrow = false
    @State private var isSaved = false
    @FocusState private var onSave: Bool
    @Environment(WeatherService.self) private var weather: WeatherService?
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var draft: StudioDraft { model.style }
    private var motion: Animation? { reduceMotion ? nil : .token(.pop, lowPower: appearance.lowPower) }
    /// What the widgets show with the style that is not saved yet.
    private var data: AppData { var data = model.data; data.studio = draft.settings; return data }

    var body: some View {
        VStack(spacing: 14) {
            top.arrives(0)
            stage.arrives(1)
        }
        .frame(maxWidth: .infinity)
        .task(id: draft.look.photo) { draft.photo = draft.look.photo.flatMap { draft.imports[$0] }.flatMap(BackgroundPhoto.decode) ?? model.photo(draft.look.photo) }
        .onChange(of: draft.kind) { showsTomorrow = false; draft.photoProblem = nil }
        .onDisappear { draft.tool = nil; draft.photoProblem = nil }
    }

    // MARK: The top

    private var top: some View {
        let subject = data.subject(of: draft.kind)
        return HStack(spacing: 8) {
            Menu {
                Section { kinds(nil) }
                Section(Pillar.progress.label) { kinds(.progress) }
                Section(Pillar.live.label) { kinds(.live) }
            } label: {
                Text("\(subject ?? draft.kind.name) \(Image(systemName: "chevron.down"))")
            }
            .menuIndicator(.hidden).menuStyle(.button).crystalButton(.secondary, small: true).fixedSize()
            .accessibilityLabel((["Widget", draft.kind.name] + [subject].compactMap { $0 }).joined(separator: ", "))
            .help(draft.kind.name)
            Spacer(minLength: 12)
            more
            Button(draft.changesOthers ? "Revert all" : "Revert") { withAnimation(motion) { draft.revert() }; onSave = true }
                .crystalButton(.secondary, small: true)
                .disabled(!draft.isChanged)
                .help(draft.changesOthers ? "All widgets go back to what was saved" : "Back to what was saved")
            Button("Save", action: save)
                .crystalButton(.primary, small: true)
                .buttonFeedback(isSaved ? .success("Saved") : .none)
                .keyboardShortcut("s", modifiers: .command)
                .focused($onSave)
                .takesFocusBack(model, as: .style)
        }
        .frame(minHeight: 32)
    }

    private func kinds(_ pillar: Pillar?) -> some View {
        ForEach(StudioKind.allCases.filter { $0.pillar == pillar }) { kind in
            Button(([data.subject(of: kind)].compactMap { $0 } + [kind.name]).joined(separator: ", ")) { withAnimation(motion) { draft.kind = kind } }
        }
    }

    private var more: some View {
        Menu {
            Menu("Copy style from") {
                ForEach(StudioKind.allCases.filter { $0 != draft.kind }) { source in Button(source.name) { draft.look = draft.settings.look(source) } }
            }
            Button("Reset style") { draft.settings.resetLook(draft.kind) }
            Divider()
            Toggle("Show sample data", isOn: $showsSample)
            Toggle("Show tomorrow", isOn: $showsTomorrow)
        } label: {
            Image(systemName: "ellipsis")
        }
        .menuIndicator(.hidden).menuStyle(.button).crystalButton(.icon).fixedSize()
        .accessibilityLabel("More")
        .help("Copy or reset the style, or preview with other data")
    }

    private func save() {
        guard draft.isChanged else { return }
        guard model.saveStyle() else { return }
        AccessibilityNotification.Announcement("Saved").post()
        isSaved = true
        Task {
            try? await Task.sleep(for: .seconds(FeedbackTiming.success))
            isSaved = false
        }
    }

    // MARK: The stage

    /// Day widgets are shown at the start of the day; the Greeting at the time, as on the desktop.
    static func previewDate(kind: StudioKind, today: Day, tomorrow: Bool, now: Date, calendar: Calendar = .current) -> Date {
        if kind == .greeting { return tomorrow ? calendar.date(byAdding: .day, value: 1, to: now) ?? now : now }
        return (tomorrow ? today.adding(1) : today).startOfDay(calendar: calendar)
    }

    private var standing: String? { showsSample ? "Sample data" : showsTomorrow ? "Tomorrow" : draft.isChanged ? "Save to use your changes on the desktop." : nil }

    private var stage: some View {
        let kind = draft.kind, family = draft.family
        return VStack(spacing: 14) {
            if kind.sizes.count > 1 {
                CrystalSegmented("Size", selection: Binding(get: { family }, set: { draft.size = $0 }), options: kind.cardSizes.map { ($0.family, $0.name) }).fixedSize()
            }
            widget(kind, family)
                .shadow(color: .black.opacity(appearance.dark ? 0.45 : 0.18), radius: 16, y: 9)
                .animation(motion, value: draft.look)
                .animation(motion, value: showsSample)
                .animation(motion, value: showsTomorrow)
                .id(kind)
                .transition(.opacity)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Preview of \(kind.name)")
            // Its line stays free, so that nothing jumps when there is something to say.
            Text(standing ?? " ").accessibilityHidden(standing == nil)
                .designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
        }
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
    }

    private func widget(_ kind: StudioKind, _ family: WidgetFamily) -> some View {
        var data = showsSample ? AppData.sample : model.data
        data.studio = draft.settings
        let date = Self.previewDate(kind: kind, today: model.today, tomorrow: showsTomorrow, now: .now)
        let entry = GoalEntry(date: date, data: data, photo: draft.photo, github: showsSample ? .sample : gitHub.activity,
                              song: showsSample ? .sample : songs.song, cover: showsSample ? nil : model.cover(songs.song),
                              weather: showsSample ? .sample : weather?.weather)
        return WidgetCard(kind: kind, entry: entry, family: family, preview: true)
            .modifier(DesktopColours(model: model))
            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.primary.opacity(0.08)) }
    }
}

/// The tools of the widget on the stage, always in sight at the bottom of the window. The open panel lies over the stage.
struct StudioDock: View {
    let model: AppModel
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageMargin) private var margin

    /// What of the stage can lie under the glass, when it is not as light or as dark as the window. The glass is then thick
    /// enough for its words.
    private var backdrop: RGBA? {
        let surface = model.style.look.background, isDay = surface == .theme && model.style.settings.vibe.theme(on: model.today).daylight != nil
        let desktop = DesktopColours.scheme(model.data.appearance.scheme, own: appearance.dark ? .dark : .light, macIsDark: MacColours.shared.isDark)
        let isDark = surface == .plain || isDay ? desktop == .dark : true
        return isDark == appearance.dark ? nil : RGBA(hex: isDark ? 0x000000 : 0xFFFFFF)
    }

    var body: some View {
        let draft = model.style, tools = StudioTool.tools(for: draft.kind), motion: Animation? = reduceMotion ? nil : .token(.pop, lowPower: appearance.lowPower)
        VStack(spacing: 10) {
            if let tool = draft.tool, tools.contains(tool) {
                StudioPanel(tool: tool, model: model, photoProblem: draft.photoProblem, hasPhoto: draft.photo != nil, choosePhoto: draft.choosePhoto)
                    .id("\(tool.rawValue)-\(draft.kind.rawValue)")
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.94, anchor: .bottom).combined(with: .opacity))
            }
            StudioToolbar(tools: tools, open: draft.tool) { pressed in withAnimation(motion) { draft.tool = draft.tool == pressed ? nil : pressed } }.arrives(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, margin).padding(.bottom, 18)
        .environment(\.designBackdrop, backdrop)
        .onGeometryChange(for: Double.self) { $0.size.height } action: { draft.dockHeight = $0 }
        // Esc closes the panel, also without keyboard navigation, when no button can have the keyboard.
        .background {
            if draft.tool != nil {
                Button("Close panel") { withAnimation(motion) { draft.tool = nil } }.keyboardShortcut(.cancelAction).focusable(false).opacity(0).accessibilityHidden(true)
            }
        }
    }
}

/// The tools of a widget on floating glass. The one that is open is filled.
private struct StudioToolbar: View {
    let tools: [StudioTool]
    let open: StudioTool?
    let press: (StudioTool) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(side: 12)
            // With larger text, closer together before anything is out of sight.
            row(side: 6)
            ScrollView(.horizontal) { row(side: 6) }.scrollIndicators(.never)
        }
        .glass(.floating, cornerRadius: RadiusToken.pill.rawValue)
        .elevation(.e4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Style")
    }

    private func row(side: Double) -> some View {
        HStack(spacing: 4) { ForEach(tools) { tool in ToolButton(title: tool.title, isOpen: tool == open, side: side) { press(tool) } } }.padding(5)
    }
}

private struct ToolButton: View {
    let title: String
    let isOpen: Bool
    let side: Double
    let action: () -> Void
    @State private var hovering = false
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let look = ButtonLook.button(.primary, .normal, in: appearance)
        Button(action: action) {
            Text(title).designType(.button).foregroundStyle(isOpen ? Color(look.text) : Color.token(.textPrimary, in: appearance)).lineLimit(1).fixedSize()
                .padding(.horizontal, side).frame(minHeight: 28)
                .background {
                    if isOpen {
                        Capsule().fill(LinearGradient(colors: [Color(look.top), Color(look.bottom)], startPoint: .top, endPoint: .bottom))
                    } else if hovering {
                        Capsule().fill(Color.token(.brandBlue, in: appearance).opacity(0.10))
                    }
                }
                .focusRing(Capsule(), isShown: focused, dark: appearance.dark)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focused($focused)
        .focusEffectDisabled()
        .onHover { hovering = $0 }
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}

/// The one question of the Widgets page (D-024).
struct UnsavedStyle: View {
    let model: AppModel
    @FocusState private var onSave: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("The widgets on your desktop still have their old style.").designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance))
            HStack(spacing: 8) {
                Button("Don’t save") { model.leaveStyle(saving: false) }.crystalButton(.secondary)
                Spacer(minLength: 0)
                Button("Cancel") { model.closeEditor() }.crystalButton(.secondary).keyboardShortcut(.cancelAction)
                Button("Save") { model.leaveStyle(saving: true) }.crystalButton(.primary).keyboardShortcut(.defaultAction).focused($onSave)
            }
        }
        .onAppear { onSave = true }
    }
}
