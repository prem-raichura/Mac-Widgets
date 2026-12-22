import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import UniformTypeIdentifiers

/// Where a theme shows and how much of it moves, in the sheet over the Themes page (D-023).
struct ThemeOptions: View {
    let model: AppModel
    /// Saved after a short rest, so that the widgets are not redrawn at every step.
    @State private var intensity: Double?
    @State private var problem: String?
    @FocusState private var onDone: Bool
    @Environment(\.designAppearance) private var appearance

    private var vibe: VibeSettings { model.data.studio.vibe }
    private var current: VibeTheme { vibe.theme(on: model.today) }
    /// For the skies. Festivals fall like the seasons.
    private var isSky: Bool { current.skyPalette != nil && current.festival == nil && !current.isRetro }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            caption("Show it")
            place(.app, "In this window")
            place(.widgets, "On widgets", note: "Widgets with a style of their own keep it.")
            place(.desktop, isSky ? "In the sky of the desktop" : "Falling on the desktop")
            place(.saver, "In the screen saver")
            place(.wallpaper, "As wallpaper", note: "Covers yours while the app runs.")
            if current.skyPalette == nil, current != .none { scenes }
            SettingRow("Picture for another Mac") { Button("Save picture…", action: savePicture).crystalButton(.secondary, small: true).disabled(current == .none) }
            if let problem { RowNote(line: LiveLine(problem, isProblem: true)) { _ in } }
            caption("Movement")
            SettingRow(isSky ? "Brightness" : "Amount") {
                CrystalSlider(isSky ? "Brightness" : "Amount", value: Binding(get: { intensity ?? vibe.intensity }, set: { intensity = $0 }), in: VibeSettings.intensityRange)
                    .frame(width: 200)
            }
            .task(id: intensity) {
                try? await Task.sleep(for: .milliseconds(400))
                if !Task.isCancelled { saveIntensity() }
            }
            .onDisappear(perform: saveIntensity)
            toggle("Move on battery too", isOn: \.movesOnBattery, note: "Motion always rests in Low Power Mode and with Reduce Motion.")
            caption("Seasons and festivals")
            SettingRow("Seasons of") {
                CrystalSegmented("Seasons of", selection: binding(\.hemisphere), options: [(.north, "The north"), (.south, "The south")]).fixedSize()
            }
            VStack(alignment: .leading, spacing: 2) {
                Toggle("Festivals on their days", isOn: Binding(get: { vibe.festivals }, set: { on in model.update { $0.studio.vibe.setAllFestivals(on) } }))
                    .toggleStyle(CrystalToggleStyle())
                note("A festival’s picture replaces your theme on its days. Choose single ones in the strip. Moving dates are known to \(String(Festival.lastKnownYear)), for New Delhi.")
            }
            .row()
            HStack {
                Spacer(minLength: 0)
                Button("Done") { model.closeEditor() }.crystalButton(.primary).keyboardShortcut(.defaultAction).focused($onDone)
            }
            .padding(.top, 8)
        }
        .onAppear { onDone = true }
        .background { Button("Close") { model.closeEditor() }.keyboardShortcut(.cancelAction).focusable(false).opacity(0).accessibilityHidden(true) }
    }

    private func caption(_ title: String) -> some View {
        Text(title).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance)).padding(.top, 8).accessibilityAddTraits(.isHeader)
    }

    private func note(_ text: String) -> some View {
        Text(text).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).fixedSize(horizontal: false, vertical: true)
    }

    private func binding<Value>(_ path: WritableKeyPath<VibeSettings, Value>) -> Binding<Value> {
        Binding(get: { vibe[keyPath: path] }, set: { value in model.update { $0.studio.vibe[keyPath: path] = value } })
    }

    private func toggle(_ title: String, isOn path: WritableKeyPath<VibeSettings, Bool>, note text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Toggle(title, isOn: binding(path)).toggleStyle(CrystalToggleStyle())
            note(text)
        }
        .row()
    }

    private func place(_ place: VibeSettings.Place, _ title: String, note text: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Toggle(title, isOn: Binding(get: { vibe.shows(place) }, set: { on in model.update { $0.studio.vibe.set(place, shown: on) } })).toggleStyle(CrystalToggleStyle())
            if let text { note(text) }
        }
        .row()
    }

    /// The hills behind the seasons.
    private var scenes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Landscape").designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance))
            HStack(alignment: .top, spacing: 10) {
                ForEach(SnowScene.allCases) { scene in
                    PictureTile(name: scene.name, isChosen: scene == vibe.scene) { model.update { $0.studio.vibe.scene = scene } } art: {
                        ThemeArt(current, scene: scene, day: model.today)
                    }
                }
            }
        }
        .row()
    }

    private func saveIntensity() {
        guard let value = intensity else { return }
        model.update { $0.studio.vibe.intensity = value }
        intensity = nil
    }

    /// In the size of the display. People can use it in System Settings, which the app leaves alone.
    private func savePicture() {
        problem = nil
        let screen = NSScreen.main, size = screen?.frame.size ?? CGSize(width: 1920, height: 1200)
        let renderer = ImageRenderer(content: ThemeArt(current, scene: vibe.scene, day: model.today).frame(width: size.width, height: size.height))
        renderer.scale = screen?.backingScaleFactor ?? 2
        FilePanel.save(as: current.skyPalette != nil ? "\(current.name).png" : "\(current.name) \(vibe.scene.name).png", [.png]) { url in
            do {
                guard let image = renderer.cgImage, let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to: url, options: .atomic)
            } catch {
                problem = "The picture could not be saved. \(error.localizedDescription)"
            }
        }
    }
}

/// A small picture to choose, with its name. The art is drawn as for a whole screen.
struct PictureTile<Art: View>: View {
    let name: String
    let isChosen: Bool
    let action: () -> Void
    @ViewBuilder let art: Art
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: RadiusToken.row.rawValue, style: .continuous)
        Button(action: action) {
            VStack(spacing: 5) {
                Color.clear.aspectRatio(1.6, contentMode: .fit).overlay {
                    GeometryReader { box in art.frame(width: 960, height: 600).scaleEffect(box.size.width / 960, anchor: .topLeading) }
                }
                .clipShape(shape)
                .overlay { shape.strokeBorder(Color.token(isChosen ? .brandBlue : .textPrimary, in: appearance).opacity(isChosen ? 1 : 0.14), lineWidth: isChosen ? 2.5 : 1) }
                .focusRing(shape, isShown: focused, dark: appearance.dark)
                Text(name).designType(.caption).foregroundStyle(Color.token(.textPrimary, in: appearance)).lineLimit(1).minimumScaleFactor(0.85)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focused)
        .focusEffectDisabled()
        .accessibilityLabel(name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
