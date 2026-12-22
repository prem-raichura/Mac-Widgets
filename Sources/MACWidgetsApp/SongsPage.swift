import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Music: the song of the moment with its buttons, and where it shows (D-021).
struct SongsPage: View {
    let model: AppModel
    let songs: SongWatcher
    @State private var cover: CGImage?
    @Environment(\.undoManager) private var undo
    /// The last try to put the song on the lock screen found no room.
    @State private var isLockScreenFull = false
    /// What has the keyboard, and what gets it when that goes away.
    @FocusState private var heroHasFocus: Bool
    @FocusState private var switchHasFocus: Bool

    var body: some View {
        let isOn = model.data.showsSongs
        VStack(alignment: .leading, spacing: 8) {
            // A song whose player says nothing more is over a moment after its end, and then the button says Play.
            TimelineView(.explicit([.distantPast] + (songs.song?.span.map { [$0.upperBound.addingTimeInterval(2)] } ?? []) + [.distantFuture])) { _ in now }
                .padding(.bottom, 8)
            if isOn {
                Toggle("Show what is playing", isOn: Binding(get: { model.data.showsSongs }, set: { turn($0) }))
                    .toggleStyle(CrystalToggleStyle()).focused($switchHasFocus).row().arrives(1)
            }
            if LockScreenPage.isAvailable { lockScreen.arrives(2) }
            if isOn, let shows = model.data.studio.showsCoverBehindSentence {
                Toggle("Cover behind the sentence", isOn: Binding(get: { shows }, set: { Self.setCover($0, in: model) }))
                    .toggleStyle(CrystalToggleStyle()).row().help("In the Now Playing widget").arrives(3)
            }
            if isOn, let player = songs.song?.player { ValueRow("Player", value: player, help: "macOS chooses which player counts").arrives(4) }
        }
        .task(id: songs.song?.cover) { cover = model.cover(songs.song) }
        .onChange(of: model.data.lockScreen) { isLockScreenFull = false }
    }

    private var now: some View {
        let lines = MusicLines.make(isOn: model.data.showsSongs, isUnavailable: songs.isUnavailable, isPlayerGone: songs.isPlayerGone, song: songs.song, at: .now)
        return VStack(spacing: 8) {
            HeroBlock {
                if let line = lines.hero {
                    LiveLineView(line, inHero: true, perform: perform).focused($heroHasFocus)
                } else {
                    SongCover(picture: cover, side: 104, style: SongCover.Style(model.data.studio.vibe, in: .app, on: model.today))
                    SongNow(lines: lines, song: songs.song, perform: songs.perform)
                }
            }
            if let note = lines.note { LiveLineView(note, inHero: false, perform: perform) }
        }
        .arrives(0)
    }

    private var lockScreen: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Show on lock screen", isOn: Binding(get: { model.data.lockScreen.widgets.contains(.song) }, set: { on in
                let fits = Self.setOnLockScreen(on, in: model, undo: undo)
                // After the change itself, which clears it.
                Task { isLockScreenFull = !fits }
            }))
            .toggleStyle(CrystalToggleStyle())
            if let line = MusicLines.lockScreen(model.data.lockScreen, isFull: isLockScreenFull) { RowNote(line: line, perform: perform) }
        }
        .row()
    }

    /// The control that was pressed goes away with what it changed, so the keyboard moves on to the one that is there now.
    private func turn(_ on: Bool) {
        let hadFocus = heroHasFocus || switchHasFocus
        songs.setOn(on)
        if hadFocus { Task { if on { switchHasFocus = true } else { heroHasFocus = true } } }
    }

    private func perform(_ action: LiveAction) {
        switch action {
        case .turnOnMusic: turn(true)
        case .tryMusic:
            let hadFocus = heroHasFocus
            songs.tryAgain()
            if hadFocus { Task { switchHasFocus = true } }
        case .openLockScreen: model.show(.lockScreen)
        default: break
        }
    }

    /// False when there is no room for the song. Then nothing changes.
    static func setOnLockScreen(_ on: Bool, in model: AppModel, undo: UndoManager? = nil) -> Bool {
        var settings = model.data.lockScreen
        if on {
            guard settings.widgets.contains(.song) || settings.add(.song) else { return false }
        } else {
            settings.remove(.song)
        }
        // Like every change of the lock screen, so that Command-Z takes back this one and not an older one.
        LockScreenPage.save(settings, in: model, undo: undo)
        return true
    }

    static func setCover(_ shows: Bool, in model: AppModel) {
        var studio = model.data.studio
        studio.setCoverBehindSentence(shows)
        model.saveStudio(studio, imports: [:])
    }
}

/// The song next to its cover: title, artist, buttons, and how far it is.
private struct SongNow: View {
    let lines: MusicLines
    let song: Song?
    let perform: (SongAction) -> Void
    @Environment(\.designAppearance) private var appearance
    @Environment(\.designIsSeen) private var isSeen

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(lines.title ?? "").designType(.headline).foregroundStyle(Color.token(.textPrimary, in: appearance)).lineLimit(2).help(lines.title ?? "")
                if let artist = lines.artist {
                    Text(artist).designType(.body).foregroundStyle(Color.token(.textSecondary, in: appearance)).lineLimit(1).help(artist)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                button(.previous)
                Button { perform(.playPause) } label: {
                    // As wide as the longer word, so that Next stays where it is.
                    ZStack(alignment: .leading) {
                        label(isPlaying: true).hidden()
                        label(isPlaying: lines.isPlaying)
                    }
                }
                .crystalButton(.primary)
                button(.next)
            }
            .disabled(!lines.canPlay)
            .padding(.top, 10)
            // Only this ticks, and only while a song with an end plays: laying out the cover each second costs a processor.
            TimelineView(CountdownSchedule(end: song?.span?.upperBound, isSeen: isSeen)) { _ in SongTime(song: song) }.padding(.top, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func label(isPlaying: Bool) -> some View {
        Label(SongAction.playPause.label(isPlaying: isPlaying), systemImage: SongAction.playPause.symbol(isPlaying: isPlaying))
    }

    private func button(_ action: SongAction) -> some View {
        let label = action.label(isPlaying: lines.isPlaying)
        return Button { perform(action) } label: { Image(systemName: action.symbol(isPlaying: lines.isPlaying)) }
            .crystalButton(.icon).help(label).accessibilityLabel(label)
    }
}

/// The bar and the times. No animation: moving half a point a second costs 6% of a processor.
private struct SongTime: View {
    let song: Song?
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let lines = MusicLines.make(isOn: true, isUnavailable: false, isPlayerGone: false, song: song, at: .now)
        VStack(spacing: 5) {
            if let fraction = lines.fraction { ProgressLine(fraction: fraction, isBreak: false) }
            HStack {
                if let position = lines.position { Text(position); Spacer(minLength: 8) }
                Text(lines.length ?? "")
            }
            .designType(.callout).monospacedDigit().foregroundStyle(Color.token(.textSecondary, in: appearance))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel("Time")
        .accessibilityValue(lines.spokenTime ?? "")
    }
}

struct SongButtons: View {
    let songs: SongWatcher
    let size: CGFloat

    var body: some View {
        let isPlaying = songs.song?.isPlaying ?? false
        HStack(spacing: 4) {
            ForEach([SongAction.previous, .playPause, .next], id: \.self) { action in
                Button { songs.perform(action) } label: {
                    Image(systemName: action.symbol(isPlaying: isPlaying)).font(.system(size: size))
                        .frame(width: size * 2.2, height: max(28, size * 1.7)).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(action.label(isPlaying: isPlaying))
                .accessibilityLabel(action.label(isPlaying: isPlaying))
            }
        }
        .disabled(songs.isPlayerGone)   // Nobody would play, or another player with another song.
    }
}

/// One line for the menu bar panel.
struct SongLine: View {
    let songs: SongWatcher
    @State private var cover: CGImage?

    var body: some View {
        if let song = songs.song {
            HStack(spacing: 10) {
                SongCover(picture: cover, side: 36, style: SongCover.Style(songs.model.data.studio.vibe, in: .app, on: songs.model.today))
                VStack(alignment: .leading, spacing: 1) {
                    Text(song.title).fontWeight(.medium).lineLimit(1)
                    if let artist = song.artist { Text(artist).font(.callout).foregroundStyle(.quiet).lineLimit(1) }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                SongButtons(songs: songs, size: 13)
            }
            .task(id: song.cover) { cover = songs.model.cover(song) }
        }
    }
}
