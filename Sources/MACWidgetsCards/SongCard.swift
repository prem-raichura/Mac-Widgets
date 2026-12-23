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
        case .next: "Next song"
        case .previous: "Previous song"
        }
    }
}

/// The song, video or podcast of the moment, whatever app plays it.
struct SongCard: View {
    let entry: GoalEntry
    /// The cover matches a retro theme shown today.
    private var coverStyle: SongCover.Style { SongCover.Style(entry.data?.studio.vibe ?? VibeSettings(), in: .widgets, on: entry.today) }
    let family: WidgetFamily
    let isInApp: Bool
    /// On the lock screen, the person can do without them.
    let hasButtons: Bool

    var body: some View {
        if let data = entry.data {
            if !data.showsSongs {
                Notice(title: "Music is off", action: "Click to turn it on.", link: .vibe(.songs))
            } else if let song = entry.song {
                content(song, isPlaying: song.isPlaying(at: entry.date))
            } else {
                Notice(title: "Nothing is playing", action: "Play something, and it shows here.", link: .vibe(.songs))
            }
        } else { Notice.broken }
    }

    @ViewBuilder private func content(_ song: Song, isPlaying: Bool) -> some View {
        switch family {
        case .systemSmall:
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    SongCover(picture: entry.cover, side: 62, style: coverStyle)
                    Spacer(minLength: 0)
                    Image(systemName: SongAction.playPause.symbol(isPlaying: isPlaying)).font(.system(size: 15))
                }
                Spacer(minLength: 4)
                names(song, lines: 2, size: 14)
                SongBar(song: song, isPlaying: isPlaying, isInApp: isInApp, date: entry.date).padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label(song)). \(isPlaying ? "Click to pause" : "Click to play")")
            .widgetURL(DeepLink.song(.playPause).url)
        case .systemMedium:
            HStack(spacing: 16) {
                SongCover(picture: entry.cover, side: 132, style: coverStyle)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        state(isPlaying, size: 13)
                        Spacer(minLength: 0)
                        if let player = song.player { Caption(player) }
                    }
                    Spacer(minLength: 2)
                    names(song, lines: 2, size: 15)
                    SongBar(song: song, isPlaying: isPlaying, isInApp: isInApp, date: entry.date).padding(.vertical, 9)
                    if hasButtons { buttons(isPlaying, size: 17) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .widgetURL(DeepLink.vibe(.songs).url)
        default:
            VStack(spacing: 0) {
                SongCover(picture: entry.cover, side: 160, style: coverStyle)
                Spacer(minLength: 8)
                state(isPlaying, size: 15)
                VStack(spacing: 3) { names(song, lines: 1, size: 18) }.multilineTextAlignment(.center)
                SongBar(song: song, isPlaying: isPlaying, isInApp: isInApp, date: entry.date).padding(.vertical, 12)
                if hasButtons { buttons(isPlaying, size: 22) }
                if let player = song.player { Caption(player).padding(.top, 8) }
            }
            .frame(maxWidth: .infinity)
            .widgetURL(DeepLink.vibe(.songs).url)
        }
    }

    private func state(_ isPlaying: Bool, size: CGFloat) -> some View {
        Text(isPlaying ? "Playing" : "Paused").cardFont(size, emphasis: true, script: true).lineLimit(1).fixedSize()
    }

    @ViewBuilder private func names(_ song: Song, lines: Int, size: CGFloat) -> some View {
        Text(song.title).cardFont(size, isFigure: true).lineLimit(lines).minimumScaleFactor(0.85)
        if let artist = song.artist { Caption(artist).padding(.top, 2) }
    }

    private func label(_ song: Song) -> String { [song.title, song.artist].compactMap(\.self).joined(separator: ", ") }

    private func buttons(_ isPlaying: Bool, size: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach([SongAction.previous, .playPause, .next], id: \.self) { action in
                Link(destination: DeepLink.song(action).url) {
                    Image(systemName: action.symbol(isPlaying: isPlaying)).font(.system(size: size))
                        .foregroundStyle(.ink)
                        .frame(maxWidth: .infinity, minHeight: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(action.label(isPlaying: isPlaying))
            }
        }
    }
}

public struct SongCover: View {
    /// How the cover is shown: as it is, or matching a retro theme.
    public enum Style: Equatable, Sendable {
        case plain, vinyl, cassette, pixel

        /// The style where the cover is shown: a retro look only where the retro theme shows that day.
        public init(_ vibe: VibeSettings, in place: VibeSettings.Place, on day: Day) {
            self = vibe.shows(place, on: day) ? Style(vibe.theme(on: day)) : .plain
        }

        /// The style for the theme shown: retro themes have their own, every other keeps the cover as it is.
        public init(_ theme: VibeTheme) {
            switch theme {
            case .vinyl: self = .vinyl
            case .cassette: self = .cassette
            case .pixel: self = .pixel
            default: self = .plain
            }
        }
    }

    private let picture: CGImage?
    private let side: CGFloat
    private let style: Style

    public init(picture: CGImage?, side: CGFloat, style: Style = .plain) {
        self.picture = picture
        self.side = side
        self.style = style
    }

    public var body: some View {
        Group {
            switch style {
            case .plain: square(art)
            case .pixel: square(pixelView)
            case .vinyl: record
            case .cassette: tape
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    private func square(_ content: some View) -> some View {
        content.frame(width: side, height: side).clipShape(.rect(cornerRadius: min(14, side * 0.13)))
    }

    @ViewBuilder private var art: some View {
        ZStack {
            if let picture {
                // In tinted and clear widgets, macOS would fill the picture with one colour.
                Image(decorative: picture, scale: 1).resizable().interpolation(.high).widgetAccentedRenderingMode(.desaturated).scaledToFill()
            } else {
                Color.primary.opacity(0.1)
                Image(systemName: "music.note").font(.system(size: side * 0.36)).foregroundStyle(.quiet)
            }
        }
    }

    /// Big, sharp pixels: the cover shrunk to 16 by 16 and drawn without smoothing.
    @ViewBuilder private var pixelView: some View {
        if let picture, let small = Self.pixelated(picture) {
            Image(decorative: small, scale: 1).resizable().interpolation(.none).widgetAccentedRenderingMode(.desaturated)
        } else {
            art
        }
    }

    /// The cover as the label of a black record, with grooves and the spindle.
    private var record: some View {
        ZStack {
            Circle().fill(Color(white: 0.05))
            ForEach(0..<6) { k in
                Circle().strokeBorder(Color(white: 0.2), lineWidth: max(0.5, side * 0.006)).padding(side * (0.03 + Double(k) * 0.045))
            }
            art.frame(width: side * 0.44, height: side * 0.44).clipShape(Circle())
            Circle().fill(Color(white: 0.9)).frame(width: side * 0.05, height: side * 0.05)
            Circle().trim(from: 0.05, to: 0.18).stroke(.white.opacity(0.12), lineWidth: side * 0.2).padding(side * 0.17)
        }
    }

    /// The cover printed as a cassette's label, above the window with two reels.
    private var tape: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: side * 0.07).fill(Color(white: 0.13))
            VStack(spacing: side * 0.04) {
                art.frame(width: side * 0.84, height: side * 0.42).clipShape(.rect(cornerRadius: side * 0.04))
                HStack(spacing: side * 0.2) {
                    ForEach(0..<2) { _ in
                        ZStack {
                            Circle().fill(Color(red: 0.18, green: 0.12, blue: 0.1))
                            Circle().fill(Color(white: 0.93)).padding(side * 0.04)
                            Circle().fill(Color(red: 0.18, green: 0.12, blue: 0.1)).frame(width: side * 0.05, height: side * 0.05)
                        }
                        .frame(width: side * 0.2, height: side * 0.2)
                    }
                }
                .padding(.horizontal, side * 0.1).padding(.vertical, side * 0.03)
                .background(RoundedRectangle(cornerRadius: side * 0.04).fill(Color(white: 0.06)))
            }
            .padding(.top, side * 0.08)
        }
        .frame(width: side, height: side * 0.8)
    }

    /// The centre square of a cover, 16 pixels across: wide art is cropped like the plain cover, never squeezed.
    public static func pixelated(_ image: CGImage) -> CGImage? {
        let side = min(image.width, image.height)
        let square = CGRect(x: (image.width - side) / 2, y: (image.height - side) / 2, width: side, height: side)
        return shrink(image.cropping(to: square) ?? image, to: 16)
    }

    /// A small copy of `image`, `side` pixels square.
    static func shrink(_ image: CGImage, to side: Int) -> CGImage? {
        guard let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        return context.makeImage()
    }
}

/// Moves by itself while the song plays. In a widget, macOS does that without a new picture. In the app, the same view
/// would lay out the whole card many times a second, even in a hidden window, so there it moves once a second.
private struct SongBar: View {
    let song: Song
    let isPlaying: Bool
    let isInApp: Bool
    /// When the widget's picture is drawn.
    let date: Date
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.designIsSeen) private var isSeen

    var body: some View {
        switch song.barLook(isPlaying: isPlaying, isInApp: isInApp, isFullColor: mode == .fullColor, at: date) {
        case .ticking(let duration):
            TimelineView(.periodic(from: .now, by: isSeen ? 1 : 3600)) { Meter(song.position(at: $0.date) / duration) }
                .accessibilityHidden(true)
        case .moving(let span):
            ProgressView(timerInterval: span, countsDown: false, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                .progressViewStyle(.linear).tint(PlannerStyle.planner).controlSize(.mini).frame(height: 4)
                .accessibilityHidden(true)
        case .standing(let share):
            Meter(share).accessibilityHidden(true)
        case nil:
            EmptyView()
        }
    }
}
