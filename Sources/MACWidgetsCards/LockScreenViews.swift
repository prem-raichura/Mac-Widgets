import MACWidgetsCore
import SwiftUI

// What the lock screen, its preview and the screen saver share: glass tiles, the music pill and the sentence (D-031). All of
// it is drawn in the size of the display: `scale` is that of `LockScreenGrid`.

/// Crystal glass over the picture of the lock screen. Whoever asks for more contrast or less transparency gets the solid glass
/// of the app.
private struct LockGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let scale: Double
    @Environment(\.designAppearance) private var design
    @Environment(\.designBackdrop) private var backdrop

    func body(content: Content) -> some View {
        // Dark in every appearance, like everything on the lock screen.
        var appearance = design
        appearance.dark = true
        appearance.lowPower = false
        let behind = backdrop ?? RGBA(hex: 0xFFFFFF), needsMore = design.reduceTransparency || design.increaseContrast || design.highContrastGlass
        let glass = GlassMaterial.resolve(.floating, in: appearance, over: behind)
        let floor = needsMore ? glass.floor : LockGlass.tint(over: behind)
        let shine = needsMore ? [glass.top, glass.bottom] : [LockGlass.shineTop, LockGlass.shineBottom]
        return content
            .background {
                shape.fill(Color(floor))
                shape.fill(LinearGradient(colors: shine.map { Color($0) }, startPoint: .top, endPoint: .bottom))
            }
            .overlay {
                // Without a blur, the edge has to say that this is glass.
                shape.strokeBorder(needsMore ? Color(glass.rim) : .white.opacity(0.24), lineWidth: max(1, glass.rimWidth * scale))
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35)), lineWidth: max(1, scale))
            }
    }
}

private func round(_ size: Double, _ weight: Font.Weight) -> Font { .system(size: size, weight: weight, design: .rounded) }

/// One tile: what it is about, and its value.
public struct LockTileView: View {
    let tile: LockTile
    let scale: Double
    /// In a column all are as wide as the widest may be.
    let width: Double?
    let textSize: TextSize

    public init(_ tile: LockTile, scale: Double, width: Double? = nil, textSize: TextSize = .standard) {
        self.tile = tile
        self.scale = scale
        self.width = width
        self.textSize = textSize
    }

    public var body: some View {
        let size = scale * textSize.rawValue
        VStack(alignment: .leading, spacing: 1 * scale) {
            Text(tile.label).font(round(14 * size, .medium)).foregroundStyle(Color(LockGlass.label))
            Text(tile.value).font(round(23 * size, .bold)).foregroundStyle(Color(LockGlass.value)).minimumScaleFactor(0.6)
        }
        .lineLimit(1)
        .frame(minWidth: width ?? 96 * scale, maxWidth: width ?? 190 * scale, alignment: .leading)
        .fixedSize(horizontal: width == nil, vertical: true)
        .padding(.horizontal, 14 * scale).padding(.vertical, 9 * scale)
        .modifier(LockGlassSurface(shape: RoundedRectangle(cornerRadius: 20 * scale, style: .continuous), scale: scale))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tile.label), \(tile.value)")
    }
}

/// All tiles: in centred rows under the clock, or in a column on the right.
public struct LockTiles<Tile: View>: View {
    let tiles: [LockTile]
    let isColumn: Bool
    let scale: Double
    /// With the scale and the width to draw it in.
    @ViewBuilder let tile: (LockTile, Double, Double?) -> Tile

    /// More are shared between two columns. A third would reach the clock.
    private static var mostInAColumn: Int { 8 }

    public init(_ tiles: [LockTile], isColumn: Bool, scale: Double, @ViewBuilder tile: @escaping (LockTile, Double, Double?) -> Tile) {
        self.tiles = tiles
        self.isColumn = isColumn
        self.scale = scale
        self.tile = tile
    }

    public var body: some View {
        if isColumn {
            ViewThatFits(in: .vertical) {
                columns(scale)
                columns(scale * 0.84)
                columns(scale * 0.7)
            }
            .padding(.top, 12 * scale).padding(.trailing, 20 * scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        } else {
            // Many tiles step down instead of reaching the music.
            ViewThatFits(in: .vertical) {
                rows(scale)
                rows(scale * 0.84)
                rows(scale * 0.7)
            }
            .padding(.top, 12 * scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func columns(_ scale: Double) -> some View {
        let length = tiles.count > Self.mostInAColumn ? (tiles.count + 1) / 2 : max(1, tiles.count)
        let columns = stride(from: 0, to: tiles.count, by: length).map { Array(tiles[$0..<min(tiles.count, $0 + length)]) }
        // The first tiles are at the edge.
        return HStack(alignment: .top, spacing: 10 * scale) {
            ForEach(Array(columns.enumerated().reversed()), id: \.offset) { _, column in
                VStack(spacing: 10 * scale) { ForEach(column) { tile($0, scale, 118 * scale) } }
            }
        }
    }

    private func rows(_ scale: Double) -> some View {
        SentenceFlow(spacing: 10 * scale, lineSpacing: 10 * scale) { ForEach(tiles) { tile($0, scale, nil) } }
    }
}

/// The music: its cover, title and artist, and the buttons that the person wants.
public struct LockPill: View {
    let song: Song
    let cover: CGImage?
    let isRecord: Bool
    let isPlaying: Bool
    /// In a corner there is only room for the title.
    let isShort: Bool
    let buttons: [SongAction]
    let scale: Double
    let textSize: TextSize
    /// Nil where the buttons are only a picture.
    let perform: ((SongAction) -> Void)?

    public init(_ song: Song, cover: CGImage?, isRecord: Bool = false, isPlaying: Bool, isShort: Bool = false, buttons: [SongAction] = [], scale: Double, textSize: TextSize = .standard,
                perform: ((SongAction) -> Void)? = nil) {
        self.song = song
        self.cover = cover
        self.isRecord = isRecord
        self.isPlaying = isPlaying
        self.isShort = isShort
        self.buttons = buttons
        self.scale = scale
        self.textSize = textSize
        self.perform = perform
    }

    public var body: some View {
        let size = 16 * scale * textSize.rawValue, artist = isShort ? nil : song.artist.flatMap { $0.isEmpty ? nil : $0 }
        HStack(spacing: 10 * scale) {
            SongCover(picture: cover, side: 38 * scale, style: isRecord ? .vinyl : .plain).clipShape(Circle())
            Text("\(Text(song.title).font(round(size, .bold)))\(Text(artist.map { ", \($0)" } ?? "").font(round(size, .regular)))")
                .foregroundStyle(Color(LockGlass.value)).lineLimit(1).truncationMode(.tail)
                .accessibilityLabel([isPlaying ? "Playing" : "Paused", song.title, artist].compactMap(\.self).joined(separator: ", "))
            if !buttons.isEmpty {
                HStack(spacing: 2 * scale) { ForEach(buttons, id: \.self, content: button) }
            }
        }
        .padding(.leading, 6 * scale).padding(.trailing, (buttons.isEmpty ? 18 : 10) * scale).padding(.vertical, 6 * scale)
        .modifier(LockGlassSurface(shape: Capsule(), scale: scale))
    }

    @ViewBuilder private func button(_ action: SongAction) -> some View {
        let symbol = Image(systemName: action.symbol(isPlaying: isPlaying)).font(.system(size: 15 * scale, weight: .semibold))
            .foregroundStyle(Color(LockGlass.value))
            .frame(width: 32 * scale, height: 38 * scale).contentShape(Rectangle())
        if let perform {
            Button { perform(action) } label: { symbol }.buttonStyle(.plain).accessibilityLabel(action.label(isPlaying: isPlaying))
        } else {
            symbol.accessibilityHidden(true)
        }
    }
}

/// The sentence: the greeting by hand, the words round, and what matters on dusk blue and peach.
public struct LockSentenceView: View {
    let sentence: LockSentence
    let scale: Double
    let textSize: TextSize

    public init(_ sentence: LockSentence, scale: Double, textSize: TextSize = .standard) {
        self.sentence = sentence
        self.scale = scale
        self.textSize = textSize
    }

    private enum Piece {
        case hand(String), word(String)
        case chip(String, symbol: String?, tone: Sentence.Tone, after: String)
    }

    /// Words one by one, so that lines break between them.
    private var pieces: [Piece] {
        func words(_ text: String) -> [String] { text.split(separator: " ").map(String.init) }
        return words(sentence.greeting).map(Piece.hand) + sentence.parts.flatMap { part -> [Piece] in
            switch part {
            case .words(let text): words(text).map(Piece.word)
            case .chip(let label, let symbol, let tone, let after): [.chip(label, symbol: symbol, tone: tone, after: after)]
            case .button: []
            }
        }
    }

    public var body: some View {
        let largest = 27 * textSize.rawValue
        // The largest text whose lines fit: a long sentence steps down instead of being cut off.
        ViewThatFits(in: .vertical) {
            flow(largest * scale)
            flow(largest * 0.86 * scale)
            flow(largest * 0.72 * scale)
            flow(16 * scale)
        }
        .padding(.top, 14 * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // One shadow around the words and chips, and none behind the words on a chip. The wallpaper can have any colour, also white.
        .compositingGroup()
        .shadow(color: .black.opacity(0.55), radius: 2.5 * scale, y: 1)
        .shadow(color: .black.opacity(0.35), radius: 14 * scale)
        .environment(\.cardIsInApp, true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sentence.spoken)
    }

    private func flow(_ size: Double) -> some View {
        SentenceFlow(spacing: size * 0.27, lineSpacing: size * 0.34, isOnBaseline: true) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in view(piece, size) }
        }
    }

    @ViewBuilder private func view(_ piece: Piece, _ size: Double) -> some View {
        switch piece {
        case .hand(let word):
            Text(word).font(WidgetLook.Face.caveat.font(size: size * 1.06, weight: .medium)).handwriting(size: size * 1.06).foregroundStyle(.white).lineLimit(1)
        case .word(let word):
            Text(word).font(round(size, .medium)).foregroundStyle(.white).lineLimit(1)
        case .chip(let label, let symbol, let tone, let after):
            HStack(alignment: .firstTextBaseline, spacing: size * 0.06) {
                HStack(alignment: .firstTextBaseline, spacing: size * 0.18) {
                    Text(label).font(round(size * 0.94, .bold)).lineLimit(1)
                    if let symbol { Image(systemName: symbol).font(.system(size: size * 0.74, weight: .semibold)) }
                }
                .foregroundStyle(Color.token(.onLift, dark: true))
                .padding(.horizontal, size * 0.4).padding(.vertical, size * 0.09)
                .background(color(tone), in: Capsule())
                if !after.isEmpty { Text(after).font(round(size, .medium)).foregroundStyle(.white) }
            }
        }
    }

    private func color(_ tone: Sentence.Tone) -> Color {
        switch tone {
        case .accent: .token(.brandBlue, dark: true)
        case .weather, .warm: .token(.brandPeach, dark: true)
        case .urgent: .token(.urgent, dark: true)
        }
    }
}
