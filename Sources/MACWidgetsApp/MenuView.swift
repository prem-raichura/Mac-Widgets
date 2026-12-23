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
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                let small = songs.song == nil ? tiles.count : tiles.count - 1
                ForEach(0..<(small + 1) / 2, id: \.self) { row in
                    GridRow {
                        place(tiles, row * 2, in: small)
                        place(tiles, row * 2 + 1, in: small)
                    }
                }
                if small < tiles.count { GridRow { place(tiles, small, in: tiles.count).gridCellColumns(2) } }
            }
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
                .crystalButton(.secondary, small: true).fixedSize()
                Spacer(minLength: 4)
                if model.data.pet.roams, let until = model.data.pet.hiddenUntil, until > model.date {
                    Button { model.showPet() } label: { Text("Show \(model.data.pet.name)").lineLimit(1) }.crystalButton(.secondary, small: true)
                }
                Button("Quit") { NSApp.terminate(nil) }.crystalButton(.secondary, small: true).fixedSize()
            }
            .padding(.top, 2)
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

    @ViewBuilder private func place(_ tiles: [Tile], _ index: Int, in count: Int) -> some View {
        if index < count {
            tile(tiles[index])
                .focused($focused, equals: index)
                .onKeyPress(.leftArrow) { move(tiles, by: (-1, 0)) }
                .onKeyPress(.rightArrow) { move(tiles, by: (1, 0)) }
                .onKeyPress(.upArrow) { move(tiles, by: (0, -1)) }
                .onKeyPress(.downArrow) { move(tiles, by: (0, 1)) }
        } else {
            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
        }
    }

    private func move(_ tiles: [Tile], by step: (column: Int, row: Int)) -> KeyPress.Result {
        guard let focused else { return .ignored }
        self.focused = MenuTiles.move(from: focused, by: step, count: tiles.count, endsWide: songs.song != nil)
        return .handled
    }

    // MARK: Tiles

    @ViewBuilder private func tile(_ tile: Tile) -> some View {
        switch tile {
        case .habit(let habit):
            let today = model.today, isDone = habit.doneDays.contains(today)
            MenuTile(title: habit.title, state: isDone ? "Done" : "Not yet", isOn: isDone, spoken: isDone ? "Done" : "Not done") { model.toggle(habit.id, shownAsToday: today) }
        case .focus: focusTile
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
                let state = vibe.theme == .automatic ? "Automatic, \(now.name)" : vibe.theme == .none ? "None" : vibe.theme.name
                MenuTile(title: "Theme", state: state, isOn: false, spoken: state) { model.update { $0.studio.vibe.theme = ThemeShelf.next(after: vibe.theme) } }
                    .help("Next theme")
            }
        case .song(let song): SongTile(song: song, songs: songs)
        }
    }

    private var focusTile: some View {
        let data = model.data
        return TimelineView(CountdownSchedule(end: data.focusTimer.endsAt)) { _ in
            let timer = data.focusTimer.settled(at: model.date, settings: data.focusSettings), runs = timer.phase != .idle && !timer.isPaused
            let time = FocusLines.clock(timer, data.focusSettings, at: model.date)
            let state = timer.phase == .idle ? "\(data.focusSettings.focusMinutes) min" : timer.isPaused ? "Paused, \(time)" : time
            // A break ends with Skip, as on the Focus page.
            let end = timer.phase == .rest ? (name: "Skip break", symbol: "forward.end.fill", action: FocusAction.skip) : (name: "Stop", symbol: "stop.fill", action: .stop)
            MenuTile(title: timer.phase == .rest ? "Break" : "Focus", state: state, isOn: runs, spoken: state, room: timer.phase == .idle ? 0 : 32) { focus?.perform(.toggle) }
                .help(timer.phase == .idle ? "Start focus" : timer.isPaused ? "Go on" : "Pause")
                .accessibilityActions { if timer.phase != .idle { Button(end.name) { focus?.perform(end.action) } } }
                .overlay(alignment: .trailing) {
                    if timer.phase != .idle { TileButton(name: end.name, symbol: end.symbol, isOn: runs) { focus?.perform(end.action) }.padding(.trailing, 8) }
                }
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
        // Beside its buttons when it is short, above them when it is not.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                words.fixedSize()
                Spacer(minLength: 0)
                NoticeButtons(notice: notice, model: model)
            }
            VStack(alignment: .leading, spacing: 8) {
                words
                NoticeButtons(notice: notice, model: model).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .glass(.reading, cornerRadius: RadiusToken.row.rawValue)
    }

    private var words: some View {
        HStack(spacing: 8) {
            Circle().fill(Color.token(.brandPeach, in: appearance)).frame(width: 8, height: 8).accessibilityHidden(true)
            Text(notice.text).designType(.callout).foregroundStyle(Color.token(.textPrimary, in: appearance)).fixedSize(horizontal: false, vertical: true)
        }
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
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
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

/// A small button on a tile, for the mouse. VoiceOver has it as an action of the tile.
private struct TileButton: View {
    let name: String
    let symbol: String
    var isOn = false
    let action: () -> Void
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 10, weight: .bold)).frame(width: 22, height: 22)
                .foregroundStyle(isOn ? .white : Color.token(.textPrimary, in: appearance))
                .background((isOn ? Color.white.opacity(0.2) : Color.token(.brandBlue, in: appearance).opacity(0.14)), in: Circle())
                .padding(3).contentShape(Rectangle())   // 28 pt to click.
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(name)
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

/// A number with − and +. Space adds one; − takes one away.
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
                    Text("\(goal.current.short) of \(goal.target.short)")
                    Text(goal.current.short).minimumScaleFactor(0.7)
                }
                .designType(.callout).monospacedDigit().lineLimit(1)
                .frame(maxWidth: .infinity)
                step(1, "plus")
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
        .accessibilityValue("\(goal.current.short) of \(goal.target.short)")
        .accessibilityAction { _ = add(1) }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: _ = add(1)
            case .decrement: _ = add(-1)
            @unknown default: break
            }
        }
    }

    private func step(_ amount: Double, _ symbol: String) -> some View {
        TileButton(name: amount < 0 ? "One less" : "One more", symbol: symbol) { _ = add(amount) }
            .padding(-3)   // Without a taller tile.
    }

    private func add(_ amount: Double) -> KeyPress.Result {
        model.setCurrent(goal.current + amount, for: goal.id)
        return .handled
    }
}

/// The song that plays. A click pauses it and goes on.
private struct SongTile: View {
    let song: Song
    let songs: SongWatcher
    @State private var cover: CGImage?
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let isGone = songs.isPlayerGone, artist = song.artist ?? ""
        // Buttons that do nothing need a reason.
        let state = isGone ? "The player is closed." : artist.isEmpty ? (song.isPlaying ? "Playing" : "Paused") : artist
        Button { songs.perform(.playPause) } label: {
            HStack(spacing: 10) {
                SongCover(picture: cover, side: 36, style: SongCover.Style(songs.model.data.studio.vibe, in: .app, on: songs.model.today))
                VStack(alignment: .leading, spacing: 1) {
                    Text(song.title).designType(.button).lineLimit(1)
                    Text(state).designType(.callout).lineLimit(1).opacity(0.8)
                }
                Spacer(minLength: isGone ? 0 : 28)
                if !isGone { Image(systemName: song.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 14)).frame(width: 28).padding(.trailing, 28) }
            }
            .foregroundStyle(Color.token(.textPrimary, in: appearance))
            .modifier(TileGlass(isOn: false, isFocused: focused))
        }
        .buttonStyle(PressedTile())
        .focused($focused)
        .focusEffectDisabled()
        .accessibilityLabel("\(song.title)\(artist.isEmpty ? "" : ", \(artist)")")
        .accessibilityValue(isGone ? "The player is closed" : song.isPlaying ? "Playing" : "Paused")
        .accessibilityActions {
            if !isGone {
                Button("Next song") { songs.perform(.next) }
                Button("Previous song") { songs.perform(.previous) }
            }
        }
        // On both sides of play and pause.
        .overlay(alignment: .trailing) {
            if !isGone {
                HStack(spacing: 28) {
                    TileButton(name: "Previous song", symbol: "backward.fill") { songs.perform(.previous) }
                    TileButton(name: "Next song", symbol: "forward.fill") { songs.perform(.next) }
                }
                .padding(.trailing, 12)
            }
        }
        .task(id: song.cover) { cover = songs.model.cover(song) }
    }
}
