import AppKit
import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI

/// Chooses what the screen saver shows, and helps to switch it on.
struct LockScreenPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher

    @State private var state = SaverInstaller.State.missing
    /// Nil when macOS does not say it.
    @State private var isChosen: Bool?
    /// Minutes until macOS starts a saver. Zero is never, nil is macOS's own standard.
    @State private var idleMinutes: Int?
    @State private var problem: String?
    @State private var cover: CGImage?
    @State private var photos: [UUID: CGImage] = [:]

    private var settings: LockScreenSettings { model.data.lockScreen }
    private var vibe: VibeSettings { model.data.studio.vibe }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 18) {
                    preview(width: 440)
                    steps.frame(width: 360)
                }
                VStack(alignment: .leading, spacing: 18) {
                    preview(width: 560)
                    steps.frame(width: 560)
                }
            }
            content.frame(maxWidth: 818)
        }
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
        .task(id: songs.song?.cover) { cover = model.cover(songs.song) }
        .task(id: model.data.studio.photos) {
            let found = model.data.studio.photos.compactMap { id in model.photo(id).map { (id, $0) } }
            photos = Dictionary(found) { first, _ in first }
        }
    }

    private func change(_ change: (inout LockScreenSettings) -> Void) { model.update { change(&$0.lockScreen) } }

    // MARK: Preview

    /// Drawn in the size of the display and then made small, so that it shows exactly what will be there.
    private func preview(width: Double) -> some View {
        let screen = NSScreen.main?.frame.size ?? CGSize(width: 1470, height: 956), scale = width / screen.width
        var still = MotionRules()
        still.isHidden = true
        return LockScreenView(content: LockScreenContent(data: model.data, github: gitHub.activity, song: songs.song, cover: cover,
                                                         photos: photos), rules: still)
            .frame(width: screen.width, height: screen.height)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: width, height: screen.height * scale, alignment: .topLeading)
            .clipShape(.rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.16)) }
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Preview of the lock screen")
    }

    // MARK: Switch it on

    private var steps: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeading(title: "Put it on your lock screen")
            step(1, state == .installed ? "Installed" : "Install the screen saver", isDone: state == .installed) {
                if state == .installed {
                    Button("Remove") { attempt { try SaverInstaller().remove() } }
                } else {
                    Button("Install") { attempt { try SaverInstaller().install() } }.buttonStyle(.borderedProminent)
                }
            }
            if let problem { Text(problem).font(.callout) }
            Divider()
            step(2, isChosen == true ? "Chosen as your screen saver" : "Click Screen Saver… at the top of the page, then MAC Widgets",
                 isDone: isChosen == true) {
                Button("Open…") { open("com.apple.Wallpaper-Settings.extension") }
            }
            Divider()
            step(3, start, isDone: (idleMinutes ?? 0) > 0) {
                Button("Open…") { open("com.apple.Lock-Screen-Settings.extension") }
            }
            if state == .installed {
                Divider()
                Button("Start the screen saver now", systemImage: "play.fill") {
                    NSWorkspace.shared.open(URL(filePath: "/System/Library/CoreServices/ScreenSaverEngine.app"))
                }
                .buttonStyle(AddLinkStyle())
                if isChosen == false {
                    Text("Your Mac still uses another screen saver. Do step 2 first.").font(.callout).foregroundStyle(.quiet)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .vibePanel(vibe)
    }

    private var start: String {
        switch idleMinutes {
        case nil: "Choose when it starts"
        case 0: "Your Mac never starts a screen saver. Choose a time"
        case let minutes?: minutes == 1 ? "Starts after 1 minute" : "Starts after \(minutes) minutes"
        }
    }

    private func step(_ number: Int, _ text: String, isDone: Bool = false, @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "\(number).circle").font(.system(size: 18))
                .foregroundStyle(isDone ? AnyShapeStyle(.planner) : AnyShapeStyle(.quiet)).accessibilityHidden(true)
            Text(text).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            action()
        }
    }

    private func open(_ page: String) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:\(page)")!) }

    private func attempt(_ action: () throws -> Void) {
        problem = nil
        do { try action() } catch { problem = error.localizedDescription }
        refresh()
    }

    private func refresh() {
        state = SaverInstaller().state
        isChosen = SaverInstaller.isChosen()
        CFPreferencesSynchronize("com.apple.screensaver" as CFString, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
        let seconds = CFPreferencesCopyValue("idleTime" as CFString, "com.apple.screensaver" as CFString,
                                             kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) as? Int
        idleMinutes = seconds.map { $0 / 60 }
    }

    // MARK: What it shows

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeading(title: "Picture")
            HStack(alignment: .top, spacing: 12) {
                ForEach(SnowScene.allCases) { scene in
                    tile(scene.name, isChosen: settings.theme == .snow && settings.scene == scene) {
                        ThemeArt(.snow, scene: scene, day: model.today).frame(width: 1040, height: 650).scaleEffect(0.1)
                    } action: {
                        change { $0.theme = .snow; $0.scene = scene }
                    }
                }
                tile("Black", isChosen: settings.theme == .none) { Color.black } action: { change { $0.theme = .none } }
            }
            Divider()
            Toggle(isOn: Binding(get: { settings.showsClock }, set: { on in change { $0.showsClock = on } })) {
                Text("Clock and date").frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            if settings.theme != .none {
                Divider()
                // The same setting as in Themes, which hides it while the app has no theme.
                Toggle(isOn: Binding(get: { vibe.movesOnBattery }, set: { on in model.update { $0.studio.vibe.movesOnBattery = on } })) {
                    Text("Move on battery too").frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
            }
            Divider()
            HStack(alignment: .firstTextBaseline) {
                SectionHeading(title: "Widgets")
                Spacer()
                Text("\(settings.widgets.count) of \(LockScreenSettings.limit)").font(.callout).foregroundStyle(.quiet).monospacedDigit()
            }
            Text("Everybody near your Mac can read them while it is locked.").font(.callout).foregroundStyle(.quiet)
            FlowLayout(spacing: 8) { ForEach(StudioKind.allCases) { chip($0) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .vibePanel(vibe)
    }

    private func chip(_ kind: StudioKind) -> some View {
        let isOn = settings.widgets.contains(kind)
        return Button { change { $0.set(kind, shown: !isOn) } } label: {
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
        .disabled(!isOn && settings.isFull)
        .opacity(!isOn && settings.isFull ? 0.45 : 1)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func tile(_ name: String, isChosen: Bool, @ViewBuilder picture: () -> some View, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                picture().frame(width: 104, height: 65).clipShape(.rect(cornerRadius: 10))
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
}
