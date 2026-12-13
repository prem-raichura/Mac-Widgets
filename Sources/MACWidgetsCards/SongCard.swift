import MACWidgetsCore
import SwiftUI
import WidgetKit

public extension SongAction {
    func symbol(isPlaying: Bool) -> String {
        switch self {
        case .playPause: isPlaying ? "pause.fill" : "play.fill"
        case .next: "forward.fill"
        case .previous: "backward.fill"
        }
    }

    func label(isPlaying: Bool) -> String {
        switch self {
        case .playPause: isPlaying ? "Pause" : "Play"
        case .next: "Next"
        case .previous: "Previous"
        }
    }
}

/// The song, video or podcast of the moment, whatever app plays it.
struct SongCard: View {
    let entry: GoalEntry
    let family: WidgetFamily
    let isInApp: Bool
    /// On the lock screen, the person can do without them.
    let hasButtons: Bool

    var body: some View {
        if let data = entry.data {
            if !data.showsSongs {
                Notice(title: "Now Playing", action: "Switch it on in Vibe.", link: .vibe(.songs))
            } else if let song = entry.song {
                content(song, isPlaying: song.isPlaying(at: entry.date))
            } else {
                Notice(title: "Now Playing", action: "Play something, and it shows here.", link: .vibe(.songs))
            }
        } else { Notice.broken }
    }

    @ViewBuilder private func content(_ song: Song, isPlaying: Bool) -> some View {
        switch family {
        case .systemSmall:
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    SongCover(picture: entry.cover, side: 62)
                    Spacer(minLength: 0)
                    Image(systemName: SongAction.playPause.symbol(isPlaying: isPlaying)).font(.system(size: 15))
                }
                Spacer(minLength: 4)
                names(song, lines: 2, size: 14)
                SongBar(song: song, isPlaying: isPlaying, isInApp: isInApp).padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label(song)). \(isPlaying ? "Click to pause" : "Click to play")")
            .widgetURL(DeepLink.song(.playPause).url)
        case .systemMedium:
            HStack(spacing: 16) {
                SongCover(picture: entry.cover, side: 132)
                VStack(alignment: .leading, spacing: 0) {
                    if let player = song.player { Caption(player) }
                    Spacer(minLength: 2)
                    names(song, lines: 2, size: 16)
                    SongBar(song: song, isPlaying: isPlaying, isInApp: isInApp).padding(.vertical, 9)
                    if hasButtons { buttons(isPlaying, size: 17) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .widgetURL(DeepLink.vibe(.songs).url)
        default:
            VStack(spacing: 0) {
                SongCover(picture: entry.cover, side: 176)
                Spacer(minLength: 8)
                VStack(spacing: 3) { names(song, lines: 1, size: 18) }.multilineTextAlignment(.center)
                SongBar(song: song, isPlaying: isPlaying, isInApp: isInApp).padding(.vertical, 12)
                if hasButtons { buttons(isPlaying, size: 22) }
                if let player = song.player { Caption(player).padding(.top, 8) }
            }
            .frame(maxWidth: .infinity)
            .widgetURL(DeepLink.vibe(.songs).url)
        }
    }

    @ViewBuilder private func names(_ song: Song, lines: Int, size: CGFloat) -> some View {
        Text(song.title).cardFont(size, emphasis: true).lineLimit(lines).minimumScaleFactor(0.85)
        if let artist = song.artist { Caption(artist).padding(.top, 2) }
    }

    private func label(_ song: Song) -> String { [song.title, song.artist].compactMap(\.self).joined(separator: ", ") }

    private func buttons(_ isPlaying: Bool, size: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach([SongAction.previous, .playPause, .next], id: \.self) { action in
                Link(destination: DeepLink.song(action).url) {
                    Image(systemName: action.symbol(isPlaying: isPlaying)).font(.system(size: size))
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(action.label(isPlaying: isPlaying))
            }
        }
    }
}

public struct SongCover: View {
    private let picture: CGImage?
    private let side: CGFloat

    public init(picture: CGImage?, side: CGFloat) {
        self.picture = picture
        self.side = side
    }

    public var body: some View {
        ZStack {
            if let picture {
                // In tinted and clear widgets, macOS would fill the picture with one colour.
                Image(decorative: picture, scale: 1).resizable().interpolation(.high).widgetAccentedRenderingMode(.desaturated).scaledToFill()
            } else {
                Color.primary.opacity(0.1)
                Image(systemName: "music.note").font(.system(size: side * 0.36)).foregroundStyle(.quiet)
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: min(14, side * 0.13)))
        .accessibilityHidden(true)
    }
}

/// Moves by itself while the song plays. In a widget, macOS does that without a new picture. In the app, the same view
/// would lay out the whole card many times a second, even in a hidden window, so there it moves once a second.
private struct SongBar: View {
    let song: Song
    let isPlaying: Bool
    let isInApp: Bool

    var body: some View {
        if isPlaying, isInApp, let duration = song.duration {
            TimelineView(.periodic(from: .now, by: 1)) { Meter(song.position(at: $0.date) / duration) }
                .accessibilityHidden(true)
        } else if isPlaying, let span = song.span {
            ProgressView(timerInterval: span, countsDown: false, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                .progressViewStyle(.linear).tint(PlannerStyle.planner).controlSize(.mini).frame(height: 4)
                .accessibilityHidden(true)
        } else if let fraction = song.fraction {
            Meter(isPlaying ? 1 : fraction).accessibilityHidden(true)
        }
    }
}
