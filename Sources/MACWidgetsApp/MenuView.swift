import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The panel of the menu bar: what matters most, and a tile for each thing to do (D-027).
struct MenuView: View {
    let model: AppModel
    let songs: SongWatcher
    let openEditor: () -> Void
    @FocusState private var focused: Int?
    @Environment(FocusController.self) private var focus: FocusController?
    @Environment(\.designAppearance) private var appearance

    private enum Tile: Identifiable {
        case habit(Habit), focus, number(NumberGoal), theme, song(Song)

        var id: String {
            switch self {
            case .habit(let habit): habit.id.uuidString
            case .number(let goal): goal.id.uuidString
            case .focus: "focus"
            case .theme: "theme"
            case .song: "song"
            }
        }
    }

    private var tiles: [Tile] {
        let shown = MenuTiles(model.data)
        return shown.habits.map(Tile.habit) + [.focus] + shown.numberGoals.map(Tile.number) + [.theme] + (songs.song.map { [.song($0)] } ?? [])
    }

    var body: some View {
        let tiles = tiles, textSize = model.data.appearance.textSize
        VStack(alignment: .leading, spacing: 10) {
            // What was there when the panel opened stands on top, and its room stays when it goes: the tiles must not move
            // under the pointer.
            if let first = model.panelIsOpen ? model.noticeAtOpening : model.notice {
                let isOver = model.notice != first
                NoticeLine(notice: first, model: model).opacity(isOver ? 0 : 1).disabled(isOver).accessibilityHidden(isOver)
            }
            Text(MenuTiles.status(model.data, on: model.today)).designType(.headline).foregroundStyle(Color.token(.textPrimary, in: appearance)).lineLimit(1)
                .truncationMode(.middle)   // The days at its end matter most.
                .accessibilityAddTraits(.isHeader)
            // As high as it needs to be, so that the tiles of a row are equally high.
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                let small = songs.song == nil ? tiles.count : tiles.count - 1
                ForEach(0..<(small + 1) / 2, id: \.self) { row in
                    GridRow {
                        // The last one of an odd number takes the whole row.
                        if row * 2 + 1 < small {
                            place(tiles, row * 2)
                            place(tiles, row * 2 + 1)
                        } else { place(tiles, row * 2).gridCellColumns(2) }
                    }
                }
                if small < tiles.count { GridRow { place(tiles, small).gridCellColumns(2) } }
            }
            .fixedSize(horizontal: false, vertical: true)
            if model.panelIsOpen, let notice = model.notice, notice != model.noticeAtOpening {
                NoticeLine(notice: notice, model: model).id(notice.id)
                    // In the bubble and in the window it is said there.
                    .onAppear { if model.noticePlace == .menuBar { AccessibilityNotification.Announcement(notice.text).post() } }
            }
            HStack {
                Button("Open MAC Widgets") {
                    model.show(.today)
                    openEditor()
                }
                .quietButton().fixedSize()
                Spacer(minLength: 4)
                if model.data.pet.roams, let until = model.data.pet.hiddenUntil, until > model.date {
                    Button { model.showPet() } label: { Text("Show \(model.data.pet.name)").lineLimit(1) }.quietButton()
                }
                Button("Quit") { NSApp.terminate(nil) }.quietButton().fixedSize()
            }
            .padding(.horizontal, -4)   // In line with the tiles.
            .padding(.bottom, -4)
        }
        .padding(14)
        .frame(width: 312 * textSize.rawValue)
        .background { WindowGlass() }
        .onAppear {
            model.refreshToday()
            model.menuBarOpened()
            focused = 0
        }
        .onDisappear { model.menuBarClosed() }
    }

    private func place(_ tiles: [Tile], _ index: Int) -> some View {
        tile(tiles[index], isFocused: focused == index)
            .focused($focused, equals: index)
            .onKeyPress(.leftArrow) { move(tiles, by: (-1, 0)) }
            .onKeyPress(.rightArrow) { move(tiles, by: (1, 0)) }
            .onKeyPress(.upArrow) { move(tiles, by: (0, -1)) }
            .onKeyPress(.downArrow) { move(tiles, by: (0, 1)) }
    }

    private func move(_ tiles: [Tile], by step: (column: Int, row: Int)) -> KeyPress.Result {
        guard let focused else { return .ignored }
        self.focused = MenuTiles.move(from: focused, by: step, count: tiles.count, endsWide: songs.song != nil)
        return .handled
    }

    // MARK: Tiles

    @ViewBuilder private func tile(_ tile: Tile, isFocused: Bool) -> some View {
        switch tile {
        case .habit(let habit):
            let today = model.today, isDone = habit.doneDays.contains(today)
            MenuTile(title: habit.title, state: isDone ? "Done" : "Not yet", isOn: isDone, spoken: isDone ? "Done" : "Not done") { model.toggle(habit.id, shownAsToday: today) }
        case .focus: focusTile(isFocused: isFocused)
        case .number(let goal): NumberTile(goal: goal, model: model)
        case .theme:
            let vibe = model.data.studio.vibe, now = vibe.theme(on: model.today)
            if now.festival != nil {
                // Another theme would not show before the festival is over.
                MenuTile(title: "Theme", state: "\(now.name) today", isOn: false, spoken: "\(now.name) today") {
                    model.show(.themes)
                    openEditor()
                }
                .help("Open Themes")
            } else {
                let state = vibe.theme == .automatic ? "Automatic, \(now.name)" : vibe.theme == .none ? "No theme" : vibe.theme.name
                MenuTile(title: "Theme", state: state, isOn: false, spoken: state) { model.update { $0.studio.vibe.theme = ThemeShelf.next(after: vibe.theme) } }
                    .help("Next theme")
            }
        case .song(let song): SongTile(song: song, songs: songs)
        }
    }

    private func focusTile(isFocused: Bool) -> some View {
        let data = model.data
        return TimelineView(CountdownSchedule(end: data.focusTimer.endsAt)) { _ in
            let timer = data.focusTimer.settled(at: model.date, settings: data.focusSettings), runs = timer.phase != .idle && !timer.isPaused
            let time = FocusLines.clock(timer, data.focusSettings, at: model.date)
            let state = timer.phase == .idle ? "\(data.focusSettings.focusMinutes) min" : timer.isPaused ? "Paused, \(time)" : time
            // A break ends with Skip, as on the Focus page.
            let end = timer.phase == .rest ? (name: "Skip break", symbol: "forward.end.fill", action: FocusAction.skip) : (name: "Stop", symbol: "stop.fill", action: .stop)
            MenuTile(title: timer.phase == .rest ? "Break" : "Focus", state: state, isOn: runs, spoken: state, room: timer.phase == .idle ? 0 : 32) { focus?.perform(.toggle) }
                .help(timer.phase == .idle ? "Start focus" : timer.isPaused ? "Resume" : "Pause")
                .accessibilityActions { if timer.phase != .idle { Button(end.name) { focus?.perform(end.action) } } }
                .letter("S", isOn: timer.phase != .idle) { focus?.perform(end.action) }
                .modifier(ShowsUnderThePointer(isFocused: isFocused) {
                    if timer.phase != .idle { TileButton(name: end.name, symbol: end.symbol, letter: "S", isOn: runs) { focus?.perform(end.action) }.padding(.trailing, 8) }
                })
        }
    }
}

/// The text size and contrast that somebody chose in Settings. It goes around a view, whose own colours follow it too.
struct AppLook: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        let settings = model.data.appearance
        content.environment(\.designTextSize, settings.textSize).environment(\.highContrastGlass, settings.highContrastGlass)
    }
}

/// A notice at the top of the panel, for when nobody could tell it, and for the keyboard.
private struct NoticeLine: View {
    let notice: Notice
    let model: AppModel
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        HStack(spacing: 8) {
            Text(notice.text).designType(.callout).foregroundStyle(Color.token(.textPrimary, in: appearance)).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            NoticeButtons(notice: notice, model: model)
        }
        .padding(.vertical, 8).padding(.leading, 12).padding(.trailing, notice.stays ? 4 : 8)
        .glass(.reading, cornerRadius: RadiusToken.row.rawValue)
    }
}

/// The glass of a tile, dusk blue while it is on.
private struct TileGlass: ViewModifier {
    let isOn: Bool
    let isFocused: Bool
    @Environment(\.designAppearance) private var appearance

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: RadiusToken.tile.rawValue, style: .continuous), look = ButtonLook.button(.primary, .normal, in: appearance)
        content
            .padding(.vertical, 9).padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 54, maxHeight: .infinity, alignment: .leading)
            .modifier(TileFill(look: isOn ? look : nil))
            .focusRing(shape, isShown: isFocused, dark: appearance.dark)
            .contentShape(shape)
    }
}

private struct TileFill: ViewModifier {
    /// The colours of a tile that is on.
    let look: ButtonLook?

    func body(content: Content) -> some View {
        if let look {
            let shape = RoundedRectangle(cornerRadius: RadiusToken.tile.rawValue, style: .continuous)
            content.background { shape.fill(LinearGradient(colors: [Color(look.top), Color(look.bottom)], startPoint: .top, endPoint: .bottom)) }
                .overlay { shape.strokeBorder(.white.opacity(0.4)) }
        } else {
            content.glass(.reading, cornerRadius: RadiusToken.tile.rawValue)
        }
    }
}

private struct MenuTile: View {
    let title: String
    let state: String
    let isOn: Bool
    let spoken: String
    /// Kept free on the right for a button over the tile.
    var room = 0.0
    let press: () -> Void
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let text = isOn ? Color(ButtonLook.button(.primary, .normal, in: appearance).text) : Color.token(.textPrimary, in: appearance)
        Button(action: press) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).designType(.button).lineLimit(1)
                Text(state).designType(.callout).monospacedDigit().lineLimit(1).opacity(isOn ? 1 : 0.8)
            }
            .foregroundStyle(text)
            .padding(.trailing, room)
            .modifier(TileGlass(isOn: isOn, isFocused: focused))
        }
        .buttonStyle(PressedTile())
        .focused($focused)
        .focusEffectDisabled()
        .accessibilityLabel(title)
        .accessibilityValue(spoken)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private extension View {
    /// A letter for a small button of the tile that has the keyboard.
    func letter(_ letter: String, isOn: Bool, perform action: @escaping () -> Void) -> some View {
        onKeyPress(characters: CharacterSet(charactersIn: letter + letter.lowercased())) { press in
            guard isOn, press.modifiers.isDisjoint(with: [.command, .control, .option]) else { return .ignored }
            action()
            return .handled
        }
    }
}

/// Buttons of a tile, under the pointer or while the tile has the keyboard. VoiceOver has them as actions of the tile.
private struct ShowsUnderThePointer<Extra: View>: ViewModifier {
    let isFocused: Bool
    let extra: Extra
    @State private var isHovered = false

    init(isFocused: Bool, @ViewBuilder _ extra: () -> Extra) {
        self.isFocused = isFocused
        self.extra = extra()
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .trailing) { extra.opacity(isHovered || isFocused ? 1 : 0).allowsHitTesting(isHovered || isFocused) }
            .onHover { isHovered = $0 }
    }
}

/// A small crystal button on a tile, for the mouse. VoiceOver has it as an action of the tile.
private struct TileButton: View {
    let name: String
    let symbol: String
    /// Does the same while the tile has the keyboard.
    var letter: String?
    /// On a dusk blue tile.
    var isOn = false
    let action: () -> Void
    @Environment(\.designAppearance) private var appearance
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let look = ButtonLook.button(.icon, .normal, in: appearance)
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 10, weight: .bold)).frame(width: 22, height: 22)
                .foregroundStyle(isOn ? .white : Color(look.text))
                .background {
                    if isOn { Circle().fill(.white.opacity(0.2)) } else {
                        Circle().fill(LinearGradient(colors: [.fill(look.top, dark: appearance.dark), .fill(look.bottom, dark: appearance.dark)], startPoint: .top, endPoint: .bottom))
                            .overlay { Circle().strokeBorder(Color(look.rim), lineWidth: look.rimWidth) }
                            .shadow(color: Color(look.glow?.color ?? RGBA(red: 0, green: 0, blue: 0, alpha: 0)), radius: (look.glow?.blur ?? 0) / 4, y: 1)
                    }
                }
                .opacity(isEnabled ? 1 : 0.4)
                .padding(3).contentShape(Rectangle())   // 28 pt to click.
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(letter.map { "\(name) (key \($0))" } ?? name)
        .accessibilityHidden(true)
    }
}

private struct PressedTile: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1).opacity(configuration.isPressed ? 0.9 : 1)
            .animation(reduceMotion ? nil : .token(.press), value: configuration.isPressed)
    }
}

/// A number with − and +. Space adds; − takes away.
private struct NumberTile: View {
    let goal: NumberGoal
    let model: AppModel
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(goal.title).designType(.button).lineLimit(1)
            HStack(spacing: 6) {
                step(-1, "minus").disabled(goal.current <= 0)
                // A long number without its target rather than cut off.
                ViewThatFits(in: .horizontal) {
                    Text("\(goal.progressText)")
                    Text(goal.text(goal.current)).minimumScaleFactor(0.7)
                }
                .designType(.callout).monospacedDigit().lineLimit(1)
                step(1, "plus")
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(Color.token(.textPrimary, in: appearance))
        .modifier(TileGlass(isOn: false, isFocused: focused))
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.space, .return, "+", "="]) { _ in add(1) }
        .onKeyPress(keys: ["-", .delete]) { _ in add(-1) }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)   // macOS gives the value of an element without a role to nobody.
        .accessibilityLabel(goal.title)
        .accessibilityValue("\(goal.progressText)")
        .accessibilityAction { _ = add(1) }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: _ = add(1)
            case .decrement: _ = add(-1)
            @unknown default: break
            }
        }
    }

    private func step(_ times: Double, _ symbol: String) -> some View {
        TileButton(name: "\(times < 0 ? "Subtract" : "Add") \(goal.text(goal.countsBy))", symbol: symbol) { _ = add(times) }
            .padding(-3)   // Without a taller tile.
    }

    private func add(_ times: Double) -> KeyPress.Result {
        model.setCurrent(goal.counted(times), for: goal.id)
        return .handled
    }
}

/// The song that plays. A click pauses it and goes on.
private struct SongTile: View {
    let song: Song
    let songs: SongWatcher
    @State private var cover: CGImage?
    @State private var isHovered = false
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let isGone = songs.isPlayerGone, artist = song.artist ?? "", showsAll = isHovered || focused
        // Buttons that do nothing need a reason.
        let state = isGone ? "Playback ended." : artist.isEmpty ? (song.isPlaying ? "Playing" : "Paused") : artist
        Button { songs.perform(.playPause) } label: {
            HStack(spacing: 10) {
                SongCover(picture: cover, side: 36, style: SongCover.Style(songs.model.data.studio.vibe, in: .app, on: songs.model.today))
                VStack(alignment: .leading, spacing: 1) {
                    Text(song.title).designType(.button).lineLimit(1)
                    Text(state).designType(.callout).lineLimit(1).opacity(0.8)
                }
                Spacer(minLength: 0)
                // Only a paused song says at rest what a click does.
                if !isGone, showsAll || !song.isPlaying {
                    Image(systemName: song.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 14)).frame(width: 28).padding(.leading, showsAll ? 28 : 0).padding(.trailing, showsAll ? 28 : 0)
                }
            }
            .foregroundStyle(Color.token(.textPrimary, in: appearance))
            .modifier(TileGlass(isOn: false, isFocused: focused))
        }
        .buttonStyle(PressedTile())
        .focused($focused)
        .focusEffectDisabled()
        .accessibilityLabel("\(song.title)\(artist.isEmpty ? "" : ", \(artist)")")
        .accessibilityValue(isGone ? "Playback ended" : song.isPlaying ? "Playing" : "Paused")
        .accessibilityActions {
            if !isGone {
                Button("Next song") { songs.perform(.next) }
                Button("Previous song") { songs.perform(.previous) }
            }
        }
        .letter("N", isOn: !isGone) { songs.perform(.next) }
        .letter("P", isOn: !isGone) { songs.perform(.previous) }
        // On both sides of play and pause.
        .overlay(alignment: .trailing) {
            if !isGone, showsAll {
                HStack(spacing: 28) {
                    TileButton(name: "Previous song", symbol: "backward.fill", letter: "P") { songs.perform(.previous) }
                    TileButton(name: "Next song", symbol: "forward.fill", letter: "N") { songs.perform(.next) }
                }
                .padding(.trailing, 12)
            }
        }
        .onHover { isHovered = $0 }
        .task(id: song.cover) { cover = songs.model.cover(song) }
    }
}
