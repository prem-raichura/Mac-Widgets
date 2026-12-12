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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top, spacing: 16) {
                ForEach(VibeTheme.allCases) { theme in tile(theme) }
            }
            if vibe.theme != .none {
                // Side by side when there is room, one below the other in a narrow window.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 18) {
                        places.frame(width: 520)
                        movement.frame(width: 280)
                    }
                    VStack(alignment: .leading, spacing: 18) {
                        places.frame(maxWidth: 560)
                        movement.frame(maxWidth: 560)
                    }
                }
                .toggleStyle(.switch)
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: vibe)
    }

    // MARK: Show it

    private var places: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "Show it")
            row(.app, "macwindow", "In the Vibe area")
            Divider()
            row(.widgets, "square.grid.2x2", "On widgets", "A still picture. Widgets with their own style keep it.")
            Divider()
            row(.desktop, "snowflake", "Falling on the desktop", "Behind your windows. Clicks go through it.")
            Divider()
            row(.wallpaper, "photo", "As wallpaper", "Covers yours while the app runs.")
            if vibe.shows(.wallpaper) { pictures }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .vibePanel(vibe)
    }

    private func row(_ place: VibeSettings.Place, _ symbol: String, _ title: String, _ note: String? = nil) -> some View {
        Toggle(isOn: Binding(get: { vibe.shows(place) }, set: { on in model.update { $0.studio.vibe.set(place, shown: on) } })) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(.planner).frame(width: 22)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    if let note { Text(note).font(.callout).foregroundStyle(.quiet) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The choices for the wallpaper, right below its switch.
    private var pictures: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(SnowScene.allCases) { scene in tile(scene).frame(maxWidth: .infinity) }
            }
            HStack(spacing: 10) {
                Button("Save picture…", action: savePicture)
                Text("For the lock screen or another Mac").font(.callout).foregroundStyle(.quiet)
            }
            if let saveProblem { Text(saveProblem).font(.callout) }
        }
        .transition(.opacity)
    }

    // MARK: Movement

    private var movement: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "Movement")
            VStack(alignment: .leading, spacing: 5) {
                Text("Amount")
                Slider(value: Binding(get: { intensity ?? vibe.intensity }, set: { intensity = $0 }),
                       in: VibeSettings.intensityRange) { Text("Amount") } minimumValueLabel: {
                    Text("Few").font(.callout).foregroundStyle(.quiet)
                } maximumValueLabel: {
                    Text("Many").font(.callout).foregroundStyle(.quiet)
                }
                .labelsHidden()
                .task(id: intensity) {
                    try? await Task.sleep(for: .milliseconds(400))
                    if !Task.isCancelled { saveIntensity() }
                }
                .onDisappear(perform: saveIntensity)
            }
            Divider()
            Toggle(isOn: Binding(get: { vibe.movesOnBattery },
                                 set: { on in model.update { $0.studio.vibe.movesOnBattery = on } })) {
                Text("Move on battery too").frame(maxWidth: .infinity, alignment: .leading)
            }
            if let rest {
                Label("The \(vibe.theme.name.lowercased()) is resting \(rest).", systemImage: "pause.circle").font(.callout)
                    .accessibilityElement(children: .combine)
            }
            Text("Rests \(vibe.movesOnBattery ? "" : "on battery, ")in Low Power Mode, with Reduce Motion and while the screen is locked.")
                .font(.callout).foregroundStyle(.quiet)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .vibePanel(vibe)
    }

    private func saveIntensity() {
        guard let value = intensity else { return }
        model.update { $0.studio.vibe.intensity = value }
        intensity = nil
    }

    private func tile(_ scene: SnowScene) -> some View {
        let isChosen = scene == vibe.scene
        return Button { model.update { $0.studio.vibe.scene = scene } } label: {
            VStack(spacing: 5) {
                // Drawn as for a whole screen, then made small, so that it shows what the wallpaper will look like.
                ThemeArt(.snow, scene: scene, day: model.today)
                    .frame(width: 1040, height: 650).scaleEffect(0.084).frame(width: 87.4, height: 54.6)
                    .clipShape(.rect(cornerRadius: 9))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9)
                            .strokeBorder(isChosen ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.16)), lineWidth: isChosen ? 2.5 : 1)
                    }
                Text(scene.name).font(.system(size: 11.5, weight: isChosen ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.85)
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
                .frame(width: 168, height: 100)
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
}
