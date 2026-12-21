import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Chooses what the lock screen shows, and where.
struct LockScreenPage: View {
    /// The widgets the lock screen can show. The Greeting says the name and the time, so it is not one of them.
    static let choices = StudioKind.allCases.filter(\.offersLockScreen)

    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher

    /// Why snow stands still, or nil.
    let rest: String?

    private static let isAvailable = LockScreenLayer() != nil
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

    private var settings: LockScreenSettings { model.data.lockScreen }
    private var vibe: VibeSettings { model.data.studio.vibe }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                LockScreenEditor(model: model, gitHub: gitHub, songs: songs, isResting: rest != nil, scene: settings.hasPicture ? settings.scene : nil, wallpaper: wallpaper, display: NSScreen.main?.frame.size ?? CGSize(width: 1470, height: 956),
                                 selection: $selection, change: change)
                controls
            }
            pictures
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 18) {
                    widgets.frame(width: 440)
                    options.frame(width: 360)
                }
                VStack(alignment: .leading, spacing: 18) {
                    widgets
                    options
                }
            }
            screenSaver
        }
        .frame(maxWidth: 818)
        .onAppear(perform: refresh)
        .onChange(of: keeper?.changes) { refresh() }
        // Somebody may come back from System Settings with another wallpaper.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
    }

    private func change(_ change: (inout LockScreenSettings) -> Void) {
        note = nil
        var next = settings
        change(&next)
        if next != settings { Self.save(next, in: model, undo: undoManager) }
        if let selection, !next.widgets.contains(selection) { self.selection = nil }
    }

    /// Every change can be taken back with Command-Z, and that again.
    private static func save(_ next: LockScreenSettings, in model: AppModel, undo: UndoManager?) {
        let before = model.data.lockScreen
        guard model.update({ $0.lockScreen = next }) else { return }
        undo?.registerUndo(withTarget: model) { model in save(before, in: model, undo: undo) }
        undo?.setActionName("Lock Screen Change")
    }

    // MARK: Arrange

    /// For the chosen widget. Nothing here needs dragging.
    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                if let item = settings.items.first(where: { $0.kind == selection }) {
                    Text(item.kind.name).fontWeight(.semibold)
                    if item.kind.cardSizes.count > 1 {
                        Picker("Size", selection: Binding(get: { item.size }, set: { resize(item.kind, to: $0) })) {
                            ForEach(item.kind.cardSizes, id: \.self) { Text($0.name).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().fixedSize()
                    }
                    HStack(spacing: 2) {
                        arrow("arrow.left", "Move left", item.kind, -1, 0)
                        arrow("arrow.right", "Move right", item.kind, 1, 0)
                        arrow("arrow.up", "Move up", item.kind, 0, -1)
                        arrow("arrow.down", "Move down", item.kind, 0, 1)
                    }
                    Button("Remove", systemImage: "trash") { change { $0.remove(item.kind) } }
                } else {
                    Text(settings.items.isEmpty ? "Choose your widgets below. Then drag them where you want them."
                        : "Drag a widget where you want it. Click one for its size.").foregroundStyle(.quiet)
                }
                Spacer(minLength: 0)
                if settings.canTidyUp { Button("Tidy up") { change { $0.tidyUp() } }.help("Line up all widgets in the middle") }
            }
            .frame(minHeight: 28)
            if let note { Label(note, systemImage: "exclamationmark.circle").font(.callout) }
        }
        .padding(.horizontal, 4)
    }

    private func arrow(_ symbol: String, _ label: String, _ kind: StudioKind, _ columns: Int, _ rows: Int) -> some View {
        Button { change { $0.nudge(kind, columns: columns, rows: rows) } } label: {
            Image(systemName: symbol).font(.system(size: 13, weight: .medium)).frame(width: 30, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }

    private func resize(_ kind: StudioKind, to size: CardSize) {
        var fits = true
        change { fits = $0.resize(kind, to: size) }
        if !fits { note = "There is no room for this size. Make another widget smaller or remove one." }
    }

    private func toggle(_ kind: StudioKind) {
        if settings.widgets.contains(kind) { return change { $0.remove(kind) } }
        var fits = true
        change { fits = $0.add(kind) }
        if fits { selection = kind } else { note = "Your lock screen is full. Make a widget smaller or remove one." }
    }

    // MARK: Options

    private var options: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "On your lock screen")
            if !Self.isAvailable {
                Label("This version of macOS does not let the app show anything on the lock screen.", systemImage: "exclamationmark.circle")
                    .font(.callout)
            }
            option("Show all this while my Mac is locked", isOn: \.isOn)
            Divider()
            option("Falling snow", isOn: \.hasSnow)
            if settings.hasSnow {
                // The same setting as in Themes, which hides it while the app has no theme.
                Toggle(isOn: Binding(get: { vibe.movesOnBattery }, set: { on in model.update { $0.studio.vibe.movesOnBattery = on } })) {
                    Text("Move on battery too").frame(maxWidth: .infinity, alignment: .leading)
                }
                if let rest { Text("The snow is resting \(rest).").font(.callout).foregroundStyle(.quiet) }
            }
            if settings.widgets.contains(.song) {
                Divider()
                option("Music buttons", note: "Anybody near your Mac can use them.", isOn: \.hasMusicButtons)
            }
            Divider()
            LoginToggle(fillsWidth: true)
            Text("The app has to be running. Control-Command-Q locks your Mac.").font(.callout).foregroundStyle(.quiet)
                .fixedSize(horizontal: false, vertical: true)
        }
        .toggleStyle(.switch)
        .frame(maxWidth: .infinity, alignment: .leading)
        .vibePanel(vibe)
    }

    private func option(_ title: String, note: String? = nil, isOn: WritableKeyPath<LockScreenSettings, Bool>) -> some View {
        Toggle(isOn: Binding(get: { settings[keyPath: isOn] }, set: { on in change { $0[keyPath: isOn] = on } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let note { Text(note).font(.callout).foregroundStyle(.quiet) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: What it shows

    private var widgets: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "Widgets")
            Text("Everybody near your Mac can read them while it is locked.").font(.callout).foregroundStyle(.quiet)
            FlowLayout(spacing: 8) { ForEach(Self.choices) { chip($0) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .vibePanel(vibe)
    }

    private var pictures: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "Picture")
            Text("When “Show all this while my Mac is locked” is on, choosing a built-in picture sets it as the wallpaper on every desktop and the lock screen.")
                .font(.callout).foregroundStyle(.quiet).fixedSize(horizontal: false, vertical: true)
            FlowLayout(spacing: 12) {
                tile("Your wallpaper", isChosen: !settings.hasPicture) { change { $0.hasPicture = false } } art: { Wallpaper(file: wallpaper) }
                ForEach(SnowScene.allCases) { scene in
                    tile(scene.name, isChosen: settings.hasPicture && settings.scene == scene) {
                        change { $0.scene = scene; $0.hasPicture = true }
                    } art: {
                        ThemeArt(.snow, scene: scene, day: model.today).frame(width: 1000, height: 625).scaleEffect(0.1)
                    }
                }
            }
            if settings.hasPicture, !vibe.shows(.saver, on: model.today), saver != .installed || isSaverChosen != true {
                Label("For the screen saver, do the two steps under Screen saver below.", systemImage: "arrow.down.circle").font(.callout)
            }
            if let problem = keeper?.problem { Label(problem, systemImage: "exclamationmark.circle").font(.callout) }
            if !settings.hasPicture, MacWallpaper().scene(of: wallpaper) != nil {
                Text("To get your old wallpaper back, choose it in System Settings > Wallpaper.").font(.callout).foregroundStyle(.quiet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .vibePanel(vibe)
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
        return "The screen saver uses \(settings.scene.name) and the Falling snow setting. To use a seasonal scene, open Themes."
    }

    private var screenSaver: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "Screen saver")
            Text(Self.saverDescription(settings, vibe: vibe, on: model.today))
                .font(.callout).foregroundStyle(.quiet)
            step(1, saver == .installed ? "Installed" : "Install the screen saver", isDone: saver == .installed) {
                if saver == .installed {
                    Button("Remove") { attempt { try SaverInstaller().remove() } }
                } else {
                    Button("Install") { attempt { try SaverInstaller().install() } }.buttonStyle(.borderedProminent)
                }
            }
            if let saverProblem { Label(saverProblem, systemImage: "exclamationmark.circle").font(.callout) }
            Divider()
            step(2, isSaverChosen == true ? "Chosen as your screen saver" : "Click Screen Saver… at the top of the page, then MAC Widgets",
                 isDone: isSaverChosen == true) {
                Button("Open…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .vibePanel(vibe)
    }

    private func step(_ number: Int, _ text: String, isDone: Bool, @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "\(number).circle").font(.system(size: 18))
                .foregroundStyle(isDone ? AnyShapeStyle(.planner) : AnyShapeStyle(.quiet)).accessibilityHidden(true)
            Text(text).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            action()
        }
    }

    private func attempt(_ action: () throws -> Void) {
        saverProblem = nil
        do { try action() } catch { saverProblem = error.localizedDescription }
        refresh()
    }

    private func tile(_ name: String, isChosen: Bool, action: @escaping () -> Void, @ViewBuilder art: () -> some View) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                art().frame(width: 100, height: 62.5).clipShape(.rect(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(isChosen ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.16)), lineWidth: isChosen ? 2.5 : 1)
                    }
                Text(name).font(.system(size: 12, weight: isChosen ? .semibold : .regular)).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func chip(_ kind: StudioKind) -> some View {
        let isOn = settings.widgets.contains(kind)
        return Button { toggle(kind) } label: {
            HStack(spacing: 6) {
                Image(systemName: isOn ? "checkmark" : "plus").font(.system(size: 10, weight: .bold)).accessibilityHidden(true)
                Text(kind.name).font(.system(size: 13, weight: isOn ? .semibold : .regular))
            }
            .padding(.horizontal, 12).frame(height: 30)
            .background(isOn ? AnyShapeStyle(.planner.opacity(0.22)) : AnyShapeStyle(.primary.opacity(0.06)), in: .capsule)
            .overlay { Capsule().strokeBorder(isOn ? AnyShapeStyle(.planner) : AnyShapeStyle(.primary.opacity(0.1))) }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
