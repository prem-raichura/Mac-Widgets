import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The lock screen in a big preview, and what is on it in rows below (D-026, D-031).
struct LockScreenPage: View {
    /// The widgets the lock screen can show. The Greeting says the name and the time, so it is not one of them.
    static let choices = StudioKind.allCases.filter(\.offersLockScreen)

    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher

    /// Why snow stands still, or nil.
    let rest: String?

    static let isAvailable = LockScreenLayer() != nil
    @State private var selection: StudioKind?
    @State private var wallpaper: URL?
    @Environment(WallpaperKeeper.self) private var keeper: WallpaperKeeper?
    @Environment(WeatherService.self) private var weather: WeatherService?
    @State private var saver = SaverInstaller.State.missing
    /// Nil when macOS does not say it.
    @State private var isSaverChosen: Bool?
    @State private var saverProblem: String?
    /// Why the last change was not possible.
    @State private var note: String?
    @Environment(\.undoManager) private var undoManager
    @Environment(\.designAppearance) private var appearance

    private var settings: LockScreenSettings { model.data.lockScreen }
    private var vibe: VibeSettings { model.data.studio.vibe }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LockScreenEditor(model: model, gitHub: gitHub, songs: songs, isResting: rest != nil, scene: settings.hasPicture ? settings.scene : nil, wallpaper: wallpaper,
                             display: NSScreen.main?.frame.size ?? CGSize(width: 1470, height: 956), selection: $selection, change: change)
                .arrives(0)
            controls.padding(.bottom, 8).arrives(1)
            if !Self.isAvailable {
                LiveLineView(LiveLine("This version of macOS does not let the app show anything on the lock screen.", isProblem: true), inHero: false) { _ in }
            }
            Group {
                layout
                if settings.layout == .sentence { name } else { style }
                widgets
                music
                snow
                picture
            }
            .arrives(2)
            Group {
                RowCaption("Screen saver")
                screenSaver
                RowCaption("While your Mac is locked")
                toggle("Show this lock screen", isOn: \.isOn, note: "The app has to be running. Control-Command-Q locks your Mac.")
                LoginToggle()
            }
            .arrives(3)
        }
        .onAppear(perform: refresh)
        .onChange(of: keeper?.changes) { refresh() }
        .onChange(of: settings.widgets) { if let selection, !settings.widgets.contains(selection) { self.selection = nil } }
        // Somebody may come back from System Settings with another wallpaper.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
    }

    private func change(_ change: (inout LockScreenSettings) -> Void) {
        note = nil
        var next = settings
        change(&next)
        if next != settings { Self.save(next, in: model, undo: undoManager) }
    }

    /// Every change can be taken back with Command-Z, and that again.
    static func save(_ next: LockScreenSettings, in model: AppModel, undo: UndoManager?) {
        let before = model.data.lockScreen
        guard model.update({ $0.lockScreen = next }) else { return }
        undo?.registerUndo(withTarget: model) { model in save(before, in: model, undo: undo) }
        undo?.setActionName("lock screen change")
    }

    private func toggle(_ title: String, isOn path: WritableKeyPath<LockScreenSettings, Bool>, note: String? = nil) -> some View {
        SettingToggle(title, isOn: Binding(get: { settings[keyPath: path] }, set: { on in change { $0[keyPath: path] = on } }), note: note)
    }

    // MARK: The chosen widget

    /// Nothing here needs dragging.
    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if let item = settings.shown.first(where: { $0.kind == selection }) {
                    Text(item.kind.name).designType(.button).foregroundStyle(Color.token(.textPrimary, in: appearance)).lineLimit(1)
                    if item.kind.cardSizes.count > 1 {
                        CrystalSegmented("Size", selection: Binding(get: { item.size }, set: { resize(item.kind, to: $0) }), options: item.kind.cardSizes.map { ($0, $0.name) }).fixedSize()
                    }
                    if settings.layout == .calm {
                        arrow("arrow.left", "Move left", item.kind, -1, 0)
                        arrow("arrow.right", "Move right", item.kind, 1, 0)
                        arrow("arrow.up", "Move up", item.kind, 0, -1)
                        arrow("arrow.down", "Move down", item.kind, 0, 1)
                    }
                    Button("Remove") { change { $0.remove(item.kind) } }.crystalButton(.secondary, small: true)
                } else {
                    QuietText(hint)
                }
                Spacer(minLength: 0)
                if settings.layout == .calm, settings.style == .cards, settings.canTidyUp { Button("Tidy up") { change { $0.tidyUp() } }.crystalButton(.secondary, small: true).help("Line up all widgets in the middle") }
            }
            .frame(minHeight: 32)
            if let note { RowNote(line: LiveLine(note, isProblem: true)) { _ in } }
        }
        .padding(.horizontal, 4)
    }

    private var hint: String {
        if settings.items.isEmpty { return "Choose your widgets below." }
        switch (settings.layout, settings.style) {
        case (.sentence, _): return settings.hasPill ? "Change the sentence in the rows below. Click the music to choose its buttons." : "Change the sentence in the rows below."
        case (_, .tiles): return settings.hasPill ? "Click a tile or the music to change it." : "Click a tile to change, move or remove it."
        case (.calm, .cards): return "Drag a widget where you want it. Click one to resize or remove it."
        case (.corner, .cards): return "Click a widget to resize or remove it."
        }
    }

    private func arrow(_ symbol: String, _ label: String, _ kind: StudioKind, _ columns: Int, _ rows: Int) -> some View {
        Button { change { $0.nudge(kind, columns: columns, rows: rows) } } label: { Image(systemName: symbol) }
            .crystalButton(.icon).help(label).accessibilityLabel(label)
    }

    private func resize(_ kind: StudioKind, to size: CardSize) {
        var fits = true
        change { fits = $0.resize(kind, to: size) }
        if !fits {
            note = settings.layout == .corner ? "There is no room for this size in Calm clock. Move or remove a widget there first."
                                              : "There is no room for this size. Make another widget smaller or remove one."
        }
    }

    // MARK: Rows

    private var layout: some View {
        SettingRow("Layout") {
            CrystalSegmented("Layout", selection: Binding(get: { settings.layout }, set: { new in change { $0.layout = new } }),
                             options: LockScreenSettings.Layout.allCases.map { ($0, $0.name) }).fixedSize()
        }
    }

    @ViewBuilder private var widgets: some View {
        let count = settings.widgets.count
        SettingRow("Widgets", note: count == 0 ? nil : "Anybody near your Mac can read them on the lock screen and the screen saver.") {
            Button(count == 0 ? "Choose" : "\(count) chosen") { model.ask(.lockWidgets, from: .lockWidgets) }
                .crystalButton(.secondary, small: true)
                .takesFocusBack(model, as: .lockWidgets)
                .accessibilityLabel("Widgets, \(count) chosen, choose")
        }
        let order = settings.tiles + settings.said, lines = lines
        ForEach(order) { kind in
            SettingRow(kind.name, note: lines[kind], isSpoken: true) {
                HStack(spacing: 6) {
                    step("arrow.up", "Move \(kind.name) up", kind, -1).disabled(order.first == kind)
                    step("arrow.down", "Move \(kind.name) down", kind, 1).disabled(order.last == kind)
                    Button("Remove") { change { $0.remove(kind) } }.crystalButton(.secondary, small: true).accessibilityLabel("Remove \(kind.name)")
                }
            }
        }
    }

    private func step(_ symbol: String, _ label: String, _ kind: StudioKind, _ by: Int) -> some View {
        Button { change { $0.reorder(kind, by: by) } } label: { Image(systemName: symbol) }.crystalButton(.icon).help(label).accessibilityLabel(label)
    }

    /// What each widget says on the lock screen, or why it says nothing.
    private var lines: [StudioKind: String] {
        let data = model.data, activity = gitHub.activity, forecast = weather?.weather
        let said = LockSentence.make(settings.said, name: nil, data: data, at: model.date, today: model.today, github: activity, weather: forecast)
        func line(_ kind: StudioKind) -> String {
            if said.crowded.contains(kind) { return "Not said: the sentence has room for \(LockSentence.most) widgets." }
            if said.twice.contains(kind) { return "Not said: another widget says the same." }
            let text = settings.layout == .sentence ? LockSentence.line(kind, data: data, at: model.date, today: model.today, github: activity, weather: forecast)
                : LockTile.make(kind, data: data, at: model.date, today: model.today, github: activity, weather: forecast).map { "\($0.label): \($0.value)" }
            if let text { return text }
            if kind.usesWeather { return data.weather.place == nil ? "Choose a city on the Weather page." : "The weather is on its way." }
            if kind.usesGitHub, activity == nil { return "Connect GitHub on the GitHub page." }
            return "Nothing to show yet."
        }
        return Dictionary(uniqueKeysWithValues: (settings.tiles + settings.said).map { ($0, line($0)) })
    }

    private var style: some View {
        SettingRow("Show widgets as", note: settings.style == .cards ? "As on your desktop. You change their look on the Widgets page." : nil) {
            CrystalSegmented("Show widgets as", selection: Binding(get: { settings.style }, set: { new in change { $0.style = new } }),
                             options: LockScreenSettings.Style.allCases.map { ($0, $0.name) }).fixedSize()
        }
    }

    private var name: some View {
        let name = model.data.studio.greetingName ?? ""
        return toggle("Your name in the greeting", isOn: \.saysName, note: name.isEmpty ? "Type your name on the Widgets page, in Greeting." : "You change the name \(name) on the Widgets page, in Greeting.")
    }

    @ViewBuilder private var music: some View {
        SettingToggle("Music", isOn: Binding(get: { settings.widgets.contains(.song) }, set: { on in
            var fits = true
            change { if on { fits = $0.add(.song) } else { $0.remove(.song) } }
            if !fits { note = settings.fullNote }
        }), note: settings.hasPill ? "The song shows here while something plays." : nil)
        if settings.hasPill {
            SettingRow("Music buttons", note: "Anybody near your Mac can use them.") {
                CrystalSegmented("Music buttons", selection: Binding(get: { settings.musicButtons }, set: { new in change { $0.musicButtons = new } }),
                                 options: LockScreenSettings.MusicButtons.allCases.map { ($0, $0.name) }).fixedSize()
            }
        } else if settings.widgets.contains(.song) {
            toggle("Music buttons", isOn: \.hasMusicButtons, note: "Anybody near your Mac can use them.")
        }
    }

    @ViewBuilder private var snow: some View {
        toggle("Snow", isOn: \.hasSnow, note: settings.hasSnow ? rest.map { "The snow is paused \($0)." } : nil)
        if settings.hasSnow {
            // The same setting as in the theme options.
            SettingToggle("Move on battery too", isOn: Binding(get: { vibe.movesOnBattery }, set: { on in model.update { $0.studio.vibe.movesOnBattery = on } }))
        }
    }

    private var picture: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Picture").designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance))
            // Before the choice: the app cannot bring every old wallpaper back.
            QuietText("A picture also replaces the wallpaper of every desktop while “Show this lock screen” is on. The app cannot bring your old one back.")
            HStack(alignment: .top, spacing: 10) {
                PictureTile(name: "Your wallpaper", isChosen: !settings.hasPicture) { change { $0.hasPicture = false } } art: { Wallpaper(file: wallpaper) }
                ForEach(SnowScene.allCases) { scene in
                    PictureTile(name: scene.name, isChosen: settings.hasPicture && settings.scene == scene) {
                        change { $0.scene = scene; $0.hasPicture = true }
                    } art: { ThemeArt(.snow, scene: scene, day: model.today) }
                }
            }
            if let problem = keeper?.problem { RowNote(line: LiveLine(problem, isProblem: true)) { _ in } }
            if !settings.hasPicture, MacWallpaper().scene(of: wallpaper) != nil {
                QuietText("To get your old wallpaper back, choose it in System Settings > Wallpaper.")
            }
        }
        .row()
    }

    private func refresh() {
        wallpaper = Wallpaper.current
        saver = SaverInstaller().state
        isSaverChosen = SaverInstaller.isChosen()
    }

    // MARK: Screen saver

    static func saverDescription(_ settings: LockScreenSettings, vibe: VibeSettings, on day: Day) -> String {
        let widgets = settings.isOn && !settings.items.isEmpty ? " Your widgets show on it in this layout." : ""
        if vibe.shows(.saver, on: day) {
            return "The screen saver follows your \(vibe.theme(on: day).name) theme. To change it, open Themes." + widgets
        }
        return "The screen saver shows the picture \(settings.scene.name)\(settings.hasSnow ? " with snow" : ""). To show a theme, open Themes > Options." + widgets
    }

    @ViewBuilder private var screenSaver: some View {
        SettingRow(saver == .installed ? "Installed" : "Not installed", note: Self.saverDescription(settings, vibe: vibe, on: model.today), isSpoken: true) {
            if saver == .installed {
                Button("Remove") { attempt { try SaverInstaller().remove() } }.crystalButton(.secondary, small: true).accessibilityLabel("Remove the screen saver")
            } else {
                Button("Install") { attempt { try SaverInstaller().install() } }.crystalButton(.primary, small: true).accessibilityLabel("Install the screen saver")
            }
        }
        if let saverProblem { RowNote(line: LiveLine(saverProblem, isProblem: true)) { _ in }.row() }
        if saver == .installed, isSaverChosen != true {
            SettingRow("Choose it", note: "In System Settings, click Screen Saver… at the top of the page, then MAC Widgets.") {
                Button("Open System Settings") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!) }
                    .crystalButton(.secondary, small: true).accessibilityLabel("Open System Settings")
            }
        }
    }

    private func attempt(_ action: () throws -> Void) {
        saverProblem = nil
        do { try action() } catch { saverProblem = error.localizedDescription }
        refresh()
    }
}

private extension LockScreenSettings {
    var fullNote: String { style == .cards && layout != .sentence ? "Your lock screen is full. Make a widget smaller or remove one." : "Your lock screen is full. Remove a widget first." }
}

/// All widgets that the lock screen can show, in the sheet over its page. A click puts one on it or takes it off.
struct LockWidgets: View {
    let model: AppModel
    @State private var isFull = false
    @FocusState private var focus: StudioKind?
    @FocusState private var onDone: Bool
    @Environment(\.undoManager) private var undo

    var body: some View {
        let settings = model.data.lockScreen
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(spacing: 6), GridItem(spacing: 6)], spacing: 6) {
                ForEach(LockScreenPage.choices) { kind in
                    ChoiceRow(title: kind.name, isChosen: settings.widgets.contains(kind), isMarked: focus == kind) { toggle(kind) }.focused($focus, equals: kind)
                }
            }
            if isFull { RowNote(line: LiveLine(settings.fullNote, isProblem: true)) { _ in } }
            HStack {
                Spacer(minLength: 0)
                Button("Done") { model.closeEditor() }.crystalButton(.primary).keyboardShortcut(.defaultAction).focused($onDone)
            }
        }
        .onAppear { onDone = true }
        .background { Button("Close") { model.closeEditor() }.keyboardShortcut(.cancelAction).focusable(false).opacity(0).accessibilityHidden(true) }
    }

    private func toggle(_ kind: StudioKind) {
        var next = model.data.lockScreen
        isFull = false
        if next.widgets.contains(kind) { next.remove(kind) } else { isFull = !next.add(kind) }
        if next != model.data.lockScreen { LockScreenPage.save(next, in: model, undo: undo) }
    }
}
