import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import UniformTypeIdentifiers

extension VibeTheme {
    var symbol: String {
        switch self {
        case .none: "circle.slash"
        case .blossoms: "camera.macro"
        case .rain: "cloud.rain"
        case .leaves: "leaf"
        case .snow: "snowflake"
        case .automatic: "calendar"
        case .stars: "sparkles"
        case .aurora: "waveform.path"
        case .sunset: "sunset"
        case .vinyl: "opticaldisc"
        case .cassette: "recordingtape"
        case .pixel: "square.grid.3x3.fill"
        case .christmas: "tree"
        case .newYear: "party.popper"
        case .diwali: "flame"
        case .holi: "paintpalette"
        case .ganeshChaturthi: "sparkle"
        case .navratri: "circle.hexagongrid"
        case .rakshaBandhan: "heart.circle"
        }
    }
}

struct ThemesPage: View {
    let model: AppModel
    let rest: String?
    /// Saved after a short rest, so that the widgets are not redrawn at every step. Mouse, keyboard and
    /// VoiceOver all end up here.
    @State private var intensity: Double?
    @State private var saveProblem: String?
    /// The festival whose picture is open in a Preview.
    @State private var preview: Festival?

    private var vibe: VibeSettings { model.data.studio.vibe }

    private var current: VibeTheme { vibe.theme(on: model.today) }
    /// Sky wording (brightness, sky effects) for the skies only; festivals fall like the seasons.
    private var sky: Bool { current.skyPalette != nil && current.festival == nil && !current.isRetro }
    private var automatic: Bool { vibe.theme == .automatic }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            seasons
            choices("Seasons", themes: [.blossoms, .rain, .leaves, .snow])
            // Side by side, so the page stays short enough to take in at once.
            HStack(alignment: .top, spacing: 18) {
                choices("Sky", themes: [.stars, .aurora, .sunset])
                choices("Retro", themes: [.vinyl, .cassette, .pixel])
            }
            festivals
            if vibe.theme != .none || vibe.festivals {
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

    private func choices(_ title: String, themes: [VibeTheme]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 14) {
                ForEach(themes) { theme in tile(theme) }
            }
        }
    }

    private var seasons: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Toggle("Automatic seasons", isOn: Binding(get: { automatic }, set: { enabled in
                    let today = model.today
                    model.update { $0.studio.vibe.setAutomatic(enabled, on: today) }
                }))
                .toggleStyle(.switch)
                .font(.headline)
                if automatic {
                    Picker("Hemisphere", selection: Binding(get: { vibe.hemisphere }, set: { choice in
                        model.update { $0.studio.vibe.hemisphere = choice }
                    })) {
                        Text("Northern").tag(VibeSettings.Hemisphere.north)
                        Text("Southern").tag(VibeSettings.Hemisphere.south)
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                Spacer(minLength: 0)
                Button(vibe.theme == .none ? "No theme" : "Turn off theme", systemImage: "circle.slash") {
                    model.update { $0.studio.vibe.theme = .none }
                }
                .disabled(vibe.theme == .none)
            }
            Text(automatic
                 ? "Showing \(current.name) this month. Choose a picture to keep that theme all year."
                 : "Pick a picture or let the seasons change with the calendar.")
                .font(.callout).foregroundStyle(.quiet)
        }
    }

    // MARK: Festivals

    private var festivals: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(get: { vibe.festivals }, set: { on in model.update { $0.studio.vibe.festivals = on } })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Festivals").font(.headline)
                    Text("On a festival's days its picture replaces your theme. Yours comes back the day after.")
                        .font(.callout).foregroundStyle(.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            if vibe.festivals {
                ForEach(Festival.allCases) { festival in
                    Toggle(isOn: Binding(get: { vibe.festivalChoices.contains(festival) }, set: { on in
                        model.update { if on { $0.studio.vibe.festivalChoices.insert(festival) } else { $0.studio.vibe.festivalChoices.remove(festival) } }
                    })) {
                        HStack(spacing: 12) {
                            Image(systemName: festival.theme.symbol).font(.system(size: 15)).foregroundStyle(.planner).frame(width: 22)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(festival.name)
                                Text(dates(festival)).font(.callout).foregroundStyle(.quiet)
                            }
                            Spacer(minLength: 8)
                            Button("Preview") { preview = festival }
                                .accessibilityLabel("Preview \(festival.name)")
                        }
                    }
                }
                Text("Diwali, Holi, Ganesh Chaturthi, Navratri and Raksha Bandhan move every year. Their dates are built in to \(String(Festival.lastKnownYear)), for New Delhi.")
                    .font(.callout).foregroundStyle(.quiet).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: 560, alignment: .leading)
        .sheet(item: $preview) { festival in FestivalPreview(festival: festival, scene: vibe.scene, today: model.today, dates: dates(festival)) }
    }

    /// "Next: 27–31 October 2027" (or "Today" while it lasts), with its days in words.
    private func dates(_ festival: Festival) -> String {
        guard let days = Festival.next(festival, from: model.today) else { return "\(festival.days). Dates known to \(String(Festival.lastKnownYear))." }
        func text(_ day: Day) -> String { day.startOfDay().formatted(.dateTime.day().month(.wide)) }
        let span = days.lowerBound == days.upperBound ? text(days.lowerBound) : "\(text(days.lowerBound)) – \(text(days.upperBound))"
        let when = days.contains(model.today) ? "Now" : "Next"
        return "\(when): \(span) \(String(days.lowerBound.year)) · \(festival.days)"
    }

    // MARK: Show it

    private var places: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "Show it")
            row(.app, "macwindow", "In the app’s window")
            Divider()
            row(.widgets, "square.grid.2x2", "On widgets", "A still picture. Widgets with their own style keep it.")
            Divider()
            row(.desktop, current.symbol, sky ? "Sky effects on the desktop" : "Falling on the desktop", "Behind your windows. Clicks go through it.")
            Divider()
            row(.saver, "display", "In the screen saver", "Use this theme in place of the saved scene.")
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
            if current.skyPalette == nil {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(SnowScene.allCases) { scene in tile(scene).frame(maxWidth: .infinity) }
                }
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
                Text(sky ? "Brightness" : "Amount")
                Slider(value: Binding(get: { intensity ?? vibe.intensity }, set: { intensity = $0 }),
                       in: VibeSettings.intensityRange) { Text(sky ? "Brightness" : "Amount") } minimumValueLabel: {
                    Text(sky ? "Soft" : "Few").font(.callout).foregroundStyle(.quiet)
                } maximumValueLabel: {
                    Text(sky ? "Bright" : "Many").font(.callout).foregroundStyle(.quiet)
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
                Label("Motion is paused \(rest).", systemImage: "pause.circle").font(.callout)
                    .accessibilityElement(children: .combine)
            }
            Text("Motion pauses \(vibe.movesOnBattery ? "" : "on battery, ")in Low Power Mode and with Reduce Motion. Locking your Mac pauses the app and desktop.")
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
                thumbnail(current, scene: scene)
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
        let renderer = ImageRenderer(content: ThemeArt(current, scene: vibe.scene, day: model.today).frame(width: size.width, height: size.height))
        renderer.scale = screen?.backingScaleFactor ?? 2
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = sky ? "\(current.name).png" : "\(current.name) \(vibe.scene.name).png"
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

    /// Render the landscape at wallpaper scale so each sample includes the distant scenery.
    private func thumbnail(_ theme: VibeTheme, scene: SnowScene) -> some View {
        Color.clear.aspectRatio(1.6, contentMode: .fit).overlay {
            GeometryReader { box in
                ThemeArt(theme, scene: scene, day: model.today)
                    .frame(width: 960, height: 600)
                    .scaleEffect(box.size.width / 960, anchor: .topLeading)
            }
        }
        .clipped()
    }

    private func tile(_ theme: VibeTheme) -> some View {
        let isChosen = theme == current
        return Button { model.update { $0.studio.vibe.theme = theme } } label: {
            VStack(alignment: .leading, spacing: 8) {
                thumbnail(theme, scene: vibe.scene)
                    .clipShape(.rect(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(isChosen ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.14)), lineWidth: isChosen ? 2.5 : 1)
                    }
                HStack(spacing: 6) {
                    Text(theme.name).font(.body.weight(.medium))
                    if isChosen { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.planner) }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityHint(automatic ? "Turns off automatic seasons and keeps this choice." : "")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// A festival's picture as the desktop shows it, before its days come.
struct FestivalPreview: View {
    let festival: Festival
    let scene: SnowScene
    let today: Day
    let dates: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(festival.name).font(.title2.bold())
            ThemeArt(festival.theme, scene: scene, day: Festival.previewDay(festival, from: today))
                .frame(width: 640, height: 420)
                .clipShape(.rect(cornerRadius: 14))
                .accessibilityLabel("\(festival.name) picture")
            Text(dates).font(.callout).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
    }
}
