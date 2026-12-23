import MACWidgetsCore
import SwiftUI
import WidgetKit

/// Any widget said as one sentence: words, chips and its button, centred on as many lines as it needs.
struct SentenceCard: View {
    let sentence: Sentence
    /// Off in pictures, which cannot press anything.
    let hasButtons: Bool
    /// Off in the app's plain previews, where a click opens Widget Studio and pictures cannot draw links.
    let linksWork: Bool
    let isSmall: Bool
    /// The largest letters to try.
    var largest: CGFloat?
    /// Tried last, when the largest ones follow the text size of the app.
    var smallest: CGFloat?
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.widgetLook) private var look
    @Environment(\.colorScheme) private var scheme

    /// Words one by one, so lines break between words; chips and buttons whole.
    private var pieces: [Sentence.Part] {
        sentence.parts.flatMap { part -> [Sentence.Part] in
            switch part {
            case .words(let words): words.split(separator: " ").map { .words(String($0)) }
            case .button: hasButtons ? [part] : []
            case .chip: [part]
            }
        }
    }

    private var base: CGFloat { largest ?? (isSmall ? 15 : 18) }

    var body: some View {
        // The largest text whose lines fit the card: a long sentence steps down instead of being cut off.
        ViewThatFits(in: .vertical) {
            flow(base)
            flow((base * 0.89).rounded())
            flow((base * 0.78).rounded())
            flow((base * 0.67).rounded())
            if let smallest, smallest < (base * 0.67).rounded() { flow(smallest) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // VoiceOver hears the sentence once; the button stays its own element.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(sentence.spoken)
        .widgetURL(sentence.opens.url)
    }

    private func flow(_ size: CGFloat) -> some View {
        SentenceFlow(spacing: (size * 0.33).rounded(), lineSpacing: (size * 0.44).rounded()) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, part in piece(part, size: size) }
        }
    }

    @ViewBuilder private func piece(_ part: Sentence.Part, size: CGFloat) -> some View {
        switch part {
        case .words(let word):
            Text(word).cardFont(size, emphasis: true, for: .of(word)).lineLimit(1).accessibilityHidden(true)
        case .chip(let label, let symbol, let tone, let after):
            HStack(spacing: 1) {
                chip(label, symbol: symbol, tone: tone, size: size)
                if !after.isEmpty { Text(after).cardFont(size, emphasis: true) }
            }
            .accessibilityHidden(true)
        case .button(let label, let symbol, let link):
            if linksWork {
                Link(destination: link.url) { chip(label, symbol: symbol, tone: .accent, size: size) }.accessibilityLabel(label)
            } else {
                chip(label, symbol: symbol, tone: .accent, size: size)
            }
        }
    }

    private func chip(_ label: String, symbol: String?, tone: Sentence.Tone, size: CGFloat) -> some View {
        HStack(spacing: 4) {
            Text(label).cardFont(size - 1, emphasis: true, for: .of(label)).lineLimit(1)
            if let symbol { Image(systemName: symbol).font(.system(size: size - 3, weight: .semibold)).accessibilityHidden(true) }
        }
        .foregroundStyle(mode != .fullColor ? AnyShapeStyle(.primary)
                         // Dark mode's accent colours are pale: white on them is hard to read.
                         : tone == .accent && scheme == .dark ? AnyShapeStyle(.black.opacity(0.85)) : AnyShapeStyle(.white))
        .widgetAccentable()
        .padding(.horizontal, isSmall ? 7 : 9).padding(.vertical, 2)
        .background {
            if mode == .fullColor { Capsule().fill(color(tone)) } else { Capsule().fill(.primary.opacity(0.18)) }
        }
    }

    private func color(_ tone: Sentence.Tone) -> Color {
        switch tone {
        case .accent: look.accent.color(dark: scheme == .dark)
        case .weather: Color(red: 0.94, green: 0.33, blue: 0.12)
        case .urgent: Color(red: 0.80, green: 0.10, blue: 0.16)
        }
    }
}

/// The sentence of the lock screen: white words on the wallpaper, in the size of one that is `scale` times a card's.
public struct LockSentenceView: View {
    let sentence: Sentence
    let scale: Double
    let textSize: TextSize

    public init(_ sentence: Sentence, scale: Double, textSize: TextSize = .standard) {
        self.sentence = sentence
        self.scale = scale
        self.textSize = textSize
    }

    public var body: some View {
        SentenceCard(sentence: sentence, hasButtons: false, linksWork: false, isSmall: false, largest: 27 * scale * textSize.rawValue, smallest: (18 * scale).rounded())
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
            .environment(\.cardIsInApp, true)
            // One shadow around the words and chips, and none behind the words on a chip.
            .compositingGroup()
            // The wallpaper can have any colour, also white.
            .shadow(color: .black.opacity(0.55), radius: 2.5 * scale, y: 1)
            .shadow(color: .black.opacity(0.35), radius: 14 * scale)
    }
}

/// Lays pieces out in centred lines, breaking only between pieces, as `Sentence.rows` says.
private struct SentenceFlow: Layout {
    let spacing: CGFloat
    let lineSpacing: CGFloat

    private func lines(_ sizes: [CGSize], width: CGFloat) -> [[Int]] {
        Sentence.rows(widths: sizes.map { Double($0.width) }, maxWidth: Double(width), spacing: Double(spacing))
    }

    private func sizes(_ subviews: Subviews, width: CGFloat) -> [CGSize] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 300
        let sizes = sizes(subviews, width: width)
        let rows = lines(sizes, width: width)
        let height = rows.map { row in row.map { sizes[$0].height }.max() ?? 0 }.reduce(0, +)
            + lineSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = sizes(subviews, width: bounds.width)
        var y = bounds.minY
        for row in lines(sizes, width: bounds.width) {
            let rowWidth = row.map { sizes[$0].width }.reduce(0, +) + spacing * CGFloat(row.count - 1)
            let rowHeight = row.map { sizes[$0].height }.max() ?? 0
            var x = bounds.minX + max(0, (bounds.width - rowWidth) / 2)
            for index in row {
                subviews[index].place(at: CGPoint(x: x, y: y + (rowHeight - sizes[index].height) / 2), proposal: ProposedViewSize(sizes[index]))
                x += sizes[index].width + spacing
            }
            y += rowHeight + lineSpacing
        }
    }
}
