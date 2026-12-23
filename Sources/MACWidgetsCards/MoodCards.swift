import MACWidgetsCore
import SwiftUI
import WidgetKit

/// One square per day of the year, coloured by the mood of that day, and five buttons for today's mood.
struct MoodsCard: View {
    let entry: GoalEntry
    let family: WidgetFamily
    let hasButtons: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        if let data = entry.data { content(data) } else { Notice.broken }
    }

    private static let monthLetters = ["J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"]

    @ViewBuilder private func content(_ data: AppData) -> some View {
        let today = entry.today, todayMood = data.mood(on: today)
        VStack(alignment: .leading, spacing: family == .systemLarge ? 10 : 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(family == .systemLarge ? String(today.year) : today.startOfDay().formatted(.dateTime.month(.wide))).cardFont(13, emphasis: true, for: family == .systemLarge ? .number : .words)
                Spacer()
                Caption(todayMood.map { "Today: \($0.name)" } ?? "How is today?")
            }
            if family == .systemLarge {
                yearGrid(data, today).frame(height: 136)
                legend(data.moodCounts(in: today.year))
            } else {
                monthStrip(data, today)
            }
            Spacer(minLength: 0)
            buttons(todayMood)
        }
        .widgetURL(DeepLink.vibe(.moods).url)
    }

    private func fill(_ mood: MoodLevel?, isFuture: Bool) -> AnyShapeStyle {
        guard let mood else { return AnyShapeStyle(Color.primary.opacity(isFuture ? 0.04 : 0.1)) }
        if mode == .accented { return AnyShapeStyle(Color.white.opacity([0.3, 0.45, 0.6, 0.8, 1][mood.rawValue - 1])) }
        return AnyShapeStyle(mood.color(dark: scheme == .dark))
    }

    private func cell(_ data: AppData, _ day: Day?, today: Day, side: CGFloat) -> some View {
        let mood = day.flatMap(data.mood(on:))
        return RoundedRectangle(cornerRadius: side * 0.25)
            .fill(day == nil ? AnyShapeStyle(Color.clear) : fill(mood, isFuture: day.map { $0 > today } ?? false))
            .overlay(RoundedRectangle(cornerRadius: side * 0.25).strokeBorder(Color.primary.opacity(day == today ? 0.9 : 0), lineWidth: 1))
            .frame(width: side, height: side)
    }

    private func monthStrip(_ data: AppData, _ today: Day) -> some View {
        let count = Day.dayCount(year: today.year, month: today.month)
        // Two rows: the 1st to the 16th, then the rest.
        return VStack(alignment: .leading, spacing: 3) {
            ForEach([1...16, 17...max(count, 17)], id: \.lowerBound) { numbers in
                HStack(spacing: 3) {
                    ForEach(numbers, id: \.self) { number in
                        cell(data, number <= count ? Day(String(format: "%04d-%02d-%02d", today.year, today.month, number)) : nil, today: today, side: 15)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary(data, from: Day(String(format: "%04d-%02d-01", today.year, today.month))!, to: today, period: "this month"))
        .accessibilityAddTraits(.isImage)
    }

    private func yearGrid(_ data: AppData, _ today: Day) -> some View {
        GeometryReader { proxy in
            let side = min(12, ((proxy.size.width - 14) - 2 * 30) / 31, (proxy.size.height - 2 * 11) / 12)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(1...12, id: \.self) { month in
                    HStack(spacing: 2) {
                        Text(Self.monthLetters[month - 1]).font(.system(size: 8, weight: .medium)).foregroundStyle(.quiet)
                            .frame(width: 12, alignment: .leading)
                        ForEach(1...31, id: \.self) { number in
                            let day = number <= Day.dayCount(year: today.year, month: month)
                                ? Day(String(format: "%04d-%02d-%02d", today.year, month, number)) : nil
                            cell(data, day, today: today, side: side)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary(data, from: Day(String(format: "%04d-01-01", today.year))!, to: today, period: "this year"))
        .accessibilityAddTraits(.isImage)
    }

    private func summary(_ data: AppData, from start: Day, to end: Day, period: String) -> String {
        let counts = data.moods(in: end.year).filter { $0.key >= start && $0.key <= end }.values
            .reduce(into: [MoodLevel: Int]()) { $0[$1, default: 0] += 1 }
        guard !counts.isEmpty else { return "No moods \(period) yet" }
        return "Moods \(period): " + MoodLevel.allCases.reversed().compactMap { level in counts[level].map { "\($0) \(level.name)" } }.joined(separator: ", ")
    }

    /// Names the colours, with how often each came this year.
    private func legend(_ counts: [MoodLevel: Int]) -> some View {
        HStack(spacing: 10) {
            ForEach(MoodLevel.allCases) { level in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(fill(level, isFuture: false)).frame(width: 8, height: 8)
                    Text("\(level.name) \(counts[level] ?? 0)").font(.system(size: 10)).monospacedDigit().foregroundStyle(.quiet)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func buttons(_ chosen: MoodLevel?) -> some View {
        HStack(spacing: 0) {
            ForEach(MoodLevel.allCases) { level in
                let face = VStack(spacing: 3) {
                    Image(systemName: level.symbol).symbolRenderingMode(.hierarchical).font(.system(size: 15))
                        .foregroundStyle(Color.primary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(fill(level, isFuture: false)).opacity(chosen == level ? 1 : 0.35))
                        .overlay(Circle().strokeBorder(Color.primary.opacity(chosen == level ? 0.85 : 0), lineWidth: 1.5))
                    Text(level.name).font(.system(size: 10)).foregroundStyle(chosen == level ? AnyShapeStyle(.primary) : AnyShapeStyle(.quiet))
                }
                .frame(maxWidth: .infinity).contentShape(Rectangle())
                Group {
                    if hasButtons {
                        Link(destination: DeepLink.mood(level).url) { face }.buttonStyle(.plain)
                    } else {
                        face
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Set today’s mood to \(level.name)")
                .accessibilityAddTraits(chosen == level ? .isSelected : [])
            }
        }
    }
}
