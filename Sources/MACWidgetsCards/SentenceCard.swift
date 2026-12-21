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

    private var size: CGFloat { isSmall ? 15 : 18 }

    var body: some View {
        SentenceFlow(spacing: isSmall ? 4 : 6, lineSpacing: isSmall ? 5 : 8) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, part in piece(part) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetURL(sentence.opens.url)
    }

    @ViewBuilder private func piece(_ part: Sentence.Part) -> some View {
        switch part {
        case .words(let word):
            Text(word).cardFont(size, emphasis: true).lineLimit(1)
        case .chip(let label, let symbol, let tone, let after):
            HStack(spacing: 1) {
                chip(label, symbol: symbol, tone: tone)
                if !after.isEmpty { Text(after).cardFont(size, emphasis: true) }
            }
        case .button(let label, let symbol, let link):
            if linksWork { Link(destination: link.url) { chip(label, symbol: symbol, tone: .accent) } } else { chip(label, symbol: symbol, tone: .accent) }
        }
    }

    private func chip(_ label: String, symbol: String?, tone: Sentence.Tone) -> some View {
        HStack(spacing: 4) {
            Text(label).cardFont(size - 1, emphasis: true).lineLimit(1)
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
