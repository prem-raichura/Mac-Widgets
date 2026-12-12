import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import UniformTypeIdentifiers

struct ThemesPage: View {
    let model: AppModel
    let rest: String?
    /// Saved after a short rest, so that the widgets are not redrawn at every step. Mouse, keyboard and
    /// VoiceOver all end up here.
    @State private var intensity: Double?
    @State private var saveProblem: String?

    private var vibe: VibeSettings { model.data.studio.vibe }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            FlowLayout(spacing: 16) {
                ForEach(VibeTheme.allCases) { theme in tile(theme) }
            }
            if vibe.theme == .snow {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeading(title: "Picture")
                    FlowLayout(spacing: 14) { ForEach(SnowScene.allCases) { scene in tile(scene) } }
                }
                .vibePanel(vibe)
            }
            VStack(alignment: .leading, spacing: 14) {
                SectionHeading(title: "Show it")
                place(.app, "In the Vibe area")
                place(.widgets, "On widgets", "A still picture. Widgets with a style of their own keep it.")
                place(.desktop, "On the desktop", "Moves behind your windows, and clicks go through it.")
                place(.wallpaper, "As wallpaper", "Covers your wallpaper while the app runs. Yours comes back when you switch it off.")
                HStack {
                    Button("Save picture…", action: savePicture)
                    Text("For the lock screen or another Mac").font(.callout).foregroundStyle(.quiet)
                }
                if let saveProblem { Text(saveProblem).font(.callout) }
                Divider()
                LabeledContent("Amount") {
                    Slider(value: Binding(get: { intensity ?? vibe.intensity }, set: { intensity = $0 }),
                           in: VibeSettings.intensityRange) { Text("Amount") }
                        .labelsHidden().frame(width: 200)
                        .task(id: intensity) {
                            try? await Task.sleep(for: .milliseconds(400))
                            if !Task.isCancelled { saveIntensity() }
                        }
                        .onDisappear(perform: saveIntensity)
                }
                Toggle(isOn: Binding(get: { vibe.movesOnBattery },
                                     set: { on in model.update { $0.studio.vibe.movesOnBattery = on } })) {
                    Text("Move on battery too").frame(maxWidth: .infinity, alignment: .leading)
                }
                if vibe.theme != .none, let rest {
                    Label("The \(vibe.theme.name.lowercased()) is resting \(rest).", systemImage: "pause.circle").font(.callout)
                        .accessibilityElement(children: .combine)
                }
                Text("To save power, nothing moves on battery, in Low Power Mode or while the screen is locked. Reduce Motion stops it too.")
                    .font(.callout).foregroundStyle(.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.switch)
            .disabled(vibe.theme == .none)
            .frame(maxWidth: 440, alignment: .leading)
            .vibePanel(vibe)
        }
    }

    private func saveIntensity() {
        guard let value = intensity else { return }
        model.update { $0.studio.vibe.intensity = value }
        intensity = nil
    }

    private func tile(_ scene: SnowScene) -> some View {
        let isChosen = scene == vibe.scene
        return Button { model.update { $0.studio.vibe.scene = scene } } label: {
            VStack(alignment: .leading, spacing: 6) {
                // Drawn as for a whole screen, then made small, so that it shows what the wallpaper will look like.
                ThemeArt(.snow, scene: scene, day: model.today)
                    .frame(width: 1040, height: 650).scaleEffect(0.14).frame(width: 145.6, height: 91)
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(isChosen ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.14)), lineWidth: isChosen ? 2.5 : 1)
                    }
                Text(scene.name).font(.system(size: 13, weight: isChosen ? .semibold : .regular))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(scene.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    /// In the size of the display. People can use it in System Settings, which the app leaves alone.
    private func savePicture() {
        saveProblem = nil
        let screen = NSScreen.main
        let size = screen?.frame.size ?? CGSize(width: 1920, height: 1200)
        let renderer = ImageRenderer(content: ThemeArt(vibe.theme, scene: vibe.scene, day: model.today).frame(width: size.width, height: size.height))
        renderer.scale = screen?.backingScaleFactor ?? 2
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(vibe.theme.name) \(vibe.scene.name).png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            guard let image = renderer.cgImage, let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try data.write(to: url, options: .atomic)
        } catch {
            saveProblem = "The picture could not be saved. \(error.localizedDescription)"
        }
    }

    private func tile(_ theme: VibeTheme) -> some View {
        let isChosen = theme == vibe.theme
        return Button { model.update { $0.studio.vibe.theme = theme } } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    if theme == .none {
                        Color(nsColor: .windowBackgroundColor)
                        Image(systemName: "circle.slash").font(.system(size: 26, weight: .light)).foregroundStyle(.quiet)
                    } else {
                        ThemeArt(theme, scene: vibe.scene, day: model.today)
                    }
                }
                .frame(width: 208, height: 118)
                .clipShape(.rect(cornerRadius: 16))
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(isChosen ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.14)), lineWidth: isChosen ? 2.5 : 1)
                }
                HStack(spacing: 6) {
                    Text(theme.name).font(.system(size: 14, weight: .medium))
                    if isChosen { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.planner) }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func place(_ place: VibeSettings.Place, _ title: String, _ note: String? = nil) -> some View {
        Toggle(isOn: Binding(get: { vibe.shows(place) }, set: { on in model.update { $0.studio.vibe.set(place, shown: on) } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let note { Text(note).font(.callout).foregroundStyle(.quiet) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
