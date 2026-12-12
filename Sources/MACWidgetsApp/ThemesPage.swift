import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

struct ThemesPage: View {
    let model: AppModel
    let rest: String?
    /// Saved after a short rest, so that the widgets are not redrawn at every step. Mouse, keyboard and
    /// VoiceOver all end up here.
    @State private var intensity: Double?

    private var vibe: VibeSettings { model.data.studio.vibe }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            FlowLayout(spacing: 16) {
                ForEach(VibeTheme.allCases) { theme in tile(theme) }
            }
            VStack(alignment: .leading, spacing: 14) {
                SectionHeading(title: "Show it")
                place(.app, "In the Vibe area")
                place(.widgets, "On widgets", "A still picture. Widgets with a style of their own keep it.")
                place(.desktop, "On the desktop", "Moves behind your windows, and clicks go through it.")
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

    private func tile(_ theme: VibeTheme) -> some View {
        let isChosen = theme == vibe.theme
        return Button { model.update { $0.studio.vibe.theme = theme } } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    if theme == .none {
                        Color(nsColor: .windowBackgroundColor)
                        Image(systemName: "circle.slash").font(.system(size: 26, weight: .light)).foregroundStyle(.quiet)
                    } else {
                        ThemeArt(theme, day: model.today)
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
