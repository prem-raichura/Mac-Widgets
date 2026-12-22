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
                widgets
                music
                snow
                picture
            }
            .arrives(2)
            Group {
                caption("Screen saver")
                screenSaver
                caption("While your Mac is locked")
                toggle("Show all this", isOn: \.isOn, note: "The app has to be running. Control-Command-Q locks your Mac.")
                LoginToggle().toggleStyle(CrystalToggleStyle()).row()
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
        undo?.setActionName("Lock Screen Change")
    }

    private func caption(_ title: String) -> some View {
        Text(title).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance)).padding(.top, 16).accessibilityAddTraits(.isHeader)
    }

    private func quiet(_ text: String) -> some View {
        Text(text).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).fixedSize(horizontal: false, vertical: true)
    }

    private func toggle(_ title: String, isOn path: WritableKeyPath<LockScreenSettings, Bool>, note text: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Toggle(title, isOn: Binding(get: { settings[keyPath: path] }, set: { on in change { $0[keyPath: path] = on } })).toggleStyle(CrystalToggleStyle())
            if let text { quiet(text) }
        }
        .row()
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
                    quiet(hint)
                }
                Spacer(minLength: 0)
                if settings.layout == .calm, settings.canTidyUp { Button("Tidy up") { change { $0.tidyUp() } }.crystalButton(.secondary, small: true).help("Line up all widgets in the middle") }
            }
            .frame(minHeight: 32)
            if let note { RowNote(line: LiveLine(note, isProblem: true)) { _ in } }
        }
        .padding(.horizontal, 4)
    }

    private var hint: String {
        if settings.items.isEmpty { return "Choose your widgets below." }
        switch settings.layout {
        case .calm: return "Drag a widget where you want it. Click one for its size."
        case .corner: return "Click a widget for its size."
        case .sentence:
            let names = settings.unsaid.map(\.name)
            return names.isEmpty ? "Your widgets are said in one sentence." : "\(names.formatted(.list(type: .and))) cannot be said in a sentence and \(names.count == 1 ? "rests" : "rest")."
        }
    }

    private func arrow(_ symbol: String, _ label: String, _ kind: StudioKind, _ columns: Int, _ rows: Int) -> some View {
        Button { change { $0.nudge(kind, columns: columns, rows: rows) } } label: { Image(systemName: symbol) }
            .crystalButton(.icon).help(label).accessibilityLabel(label)
    }

    private func resize(_ kind: StudioKind, to size: CardSize) {
        var fits = true
        change { fits = $0.resize(kind, to: size) }
        if !fits { note = "There is no room for this size. Make another widget smaller or remove one." }
    }

    // MARK: Rows

    private var layout: some View {
        SettingRow("Layout") {
            CrystalSegmented("Layout", selection: Binding(get: { settings.layout }, set: { new in change { $0.layout = new } }),
                             options: LockScreenSettings.Layout.allCases.map { ($0, $0.name) }).fixedSize()
        }
    }

    private var widgets: some View {
        let count = settings.widgets.count
        return SettingRow("Widgets", note: count == 0 ? nil : "Everybody near your Mac can read them while it is locked.") {
            Button(count == 0 ? "Choose" : "\(count) chosen") { model.ask(.lockWidgets, from: .lockWidgets) }
                .crystalButton(.secondary, small: true)
                .takesFocusBack(model, as: .lockWidgets)
                .accessibilityLabel("Widgets, \(count) chosen, choose")
        }
    }

    @ViewBuilder private var music: some View {
        VStack(alignment: .leading, spacing: 2) {
            Toggle("Music", isOn: Binding(get: { settings.widgets.contains(.song) }, set: { on in
                var fits = true
                change { if on { fits = $0.add(.song) } else { $0.remove(.song) } }
                if !fits { note = "Your lock screen is full. Make a widget smaller or remove one." }
            }))
            .toggleStyle(CrystalToggleStyle())
        }
        .row()
        if settings.widgets.contains(.song) { toggle("Music buttons", isOn: \.hasMusicButtons, note: "Anybody near your Mac can use them.") }
    }

    @ViewBuilder private var snow: some View {
        toggle("Snow", isOn: \.hasSnow, note: settings.hasSnow ? rest.map { "The snow is resting \($0)." } : nil)
        if settings.hasSnow {
            // The same setting as in the theme options.
            Toggle("Move on battery too", isOn: Binding(get: { vibe.movesOnBattery }, set: { on in model.update { $0.studio.vibe.movesOnBattery = on } }))
                .toggleStyle(CrystalToggleStyle()).row()
        }
    }

    private var picture: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Picture").designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance))
            HStack(alignment: .top, spacing: 10) {
                PictureTile(name: "Your wallpaper", isChosen: !settings.hasPicture) { change { $0.hasPicture = false } } art: { Wallpaper(file: wallpaper) }
                ForEach(SnowScene.allCases) { scene in
                    PictureTile(name: scene.name, isChosen: settings.hasPicture && settings.scene == scene) {
                        change { $0.scene = scene; $0.hasPicture = true }
                    } art: { ThemeArt(.snow, scene: scene, day: model.today) }
                }
            }
            if settings.hasPicture { quiet("It becomes the wallpaper of every desktop too, as long as all this is shown.") }
            if let problem = keeper?.problem { RowNote(line: LiveLine(problem, isProblem: true)) { _ in } }
            if !settings.hasPicture, MacWallpaper().scene(of: wallpaper) != nil {
                quiet("To get your old wallpaper back, choose it in System Settings > Wallpaper.")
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
        if vibe.shows(.saver, on: day) {
            return "The screen saver follows your \(vibe.theme(on: day).name) theme. To change it, open Themes."
        }
        return "The screen saver uses \(settings.scene.name) and the Snow setting. To use a seasonal scene, open Themes."
    }

    @ViewBuilder private var screenSaver: some View {
        SettingRow(saver == .installed ? "Installed" : "Not installed", note: Self.saverDescription(settings, vibe: vibe, on: model.today)) {
            if saver == .installed {
                Button("Remove") { attempt { try SaverInstaller().remove() } }.crystalButton(.secondary, small: true).accessibilityLabel("Remove the screen saver")
            } else {
                Button("Install") { attempt { try SaverInstaller().install() } }.crystalButton(.primary, small: true).accessibilityLabel("Install the screen saver")
            }
        }
        if let saverProblem { RowNote(line: LiveLine(saverProblem, isProblem: true)) { _ in }.row() }
        if saver == .installed, isSaverChosen != true {
            SettingRow("Choose it", note: "In System Settings, click Screen Saver… at the top of the page, then MAC Widgets.") {
                Button("Open…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!) }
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
            if isFull { RowNote(line: LiveLine("Your lock screen is full. Make a widget smaller or remove one.", isProblem: true)) { _ in } }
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
