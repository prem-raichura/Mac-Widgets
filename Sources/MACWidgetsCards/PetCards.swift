import MACWidgetsCore
import SwiftUI
import WidgetKit

/// A round, soft creature drawn in code. It is never sad: a slow day only makes it calm.
public struct PetCreature: View {
    let color: PetColor
    let mood: PetMood
    let wearsScarf: Bool
    /// Only in the app, and never with Reduce Motion.
    let moves: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(color: PetColor, mood: PetMood, wearsScarf: Bool, moves: Bool = false) {
        self.color = color
        self.mood = mood
        self.wearsScarf = wearsScarf
        self.moves = moves
    }

    private static let ink = Color(red: 0.23, green: 0.2, blue: 0.19)
    private static let cheek = Color(red: 0.96, green: 0.55, blue: 0.55)
    private static let scarf = Color(red: 0.78, green: 0.22, blue: 0.27)

    public var body: some View {
        if moves && !reduce && mood != .asleep {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                drawing.offset(y: sin(time * (mood == .celebrating ? 5 : 2)) * (mood == .celebrating ? 3 : 1.5))
            }
        } else {
            drawing
        }
    }

    private var drawing: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                feet(side)
                RoundedRectangle(cornerRadius: side * 0.42, style: .continuous)
                    .fill(LinearGradient(colors: [color.color.mix(with: .white, by: 0.35), color.color], startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: side * 0.42, style: .continuous).strokeBorder(Self.ink.opacity(0.14), lineWidth: max(1, side * 0.015)))
                    .frame(width: side * 0.86, height: side * 0.74)
                    .offset(y: side * 0.04)
                face(side)
                if wearsScarf { scarf(side) }
                if mood == .asleep { sleepMarks(side) }
                if mood == .celebrating { sparkles(side) }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.describe(mood))
    }

    static func describe(_ mood: PetMood) -> String {
        switch mood {
        case .asleep: "Your pet is asleep"
        case .calm: "Your pet is calm"
        case .happy: "Your pet is happy"
        case .celebrating: "Your pet is celebrating"
        }
    }

    private func feet(_ side: CGFloat) -> some View {
        HStack(spacing: side * 0.22) {
            Capsule().fill(color.color.mix(with: Self.ink, by: 0.12)).frame(width: side * 0.18, height: side * 0.1)
            Capsule().fill(color.color.mix(with: Self.ink, by: 0.12)).frame(width: side * 0.18, height: side * 0.1)
        }
        .offset(y: side * 0.4)
    }

    @ViewBuilder private func face(_ side: CGFloat) -> some View {
        let eyeGap = side * 0.24, eyeY = -side * 0.02
        ZStack {
            ForEach([-1.0, 1.0], id: \.self) { sideSign in
                eye(side).offset(x: sideSign * eyeGap / 2 * 1.4, y: eyeY)
                if mood == .happy || mood == .celebrating {
                    Ellipse().fill(Self.cheek.opacity(0.55)).frame(width: side * 0.12, height: side * 0.07)
                        .offset(x: sideSign * side * 0.27, y: eyeY + side * 0.1)
                }
            }
            mouth(side).offset(y: eyeY + side * 0.12)
        }
    }

    @ViewBuilder private func eye(_ side: CGFloat) -> some View {
        switch mood {
        case .asleep:
            Arc(up: false).stroke(Self.ink, style: StrokeStyle(lineWidth: side * 0.028, lineCap: .round))
                .frame(width: side * 0.11, height: side * 0.05)
        case .celebrating:
            Arc(up: true).stroke(Self.ink, style: StrokeStyle(lineWidth: side * 0.03, lineCap: .round))
                .frame(width: side * 0.11, height: side * 0.06)
        case .calm, .happy:
            Circle().fill(Self.ink).frame(width: side * 0.085, height: side * 0.085)
                .overlay(Circle().fill(.white).frame(width: side * 0.03).offset(x: side * 0.015, y: -side * 0.015))
        }
    }

    @ViewBuilder private func mouth(_ side: CGFloat) -> some View {
        switch mood {
        case .asleep:
            Capsule().fill(Self.ink).frame(width: side * 0.06, height: side * 0.02)
        case .calm:
            Arc(up: false).stroke(Self.ink, style: StrokeStyle(lineWidth: side * 0.025, lineCap: .round))
                .frame(width: side * 0.1, height: side * 0.04)
        case .happy:
            Arc(up: false).stroke(Self.ink, style: StrokeStyle(lineWidth: side * 0.028, lineCap: .round))
                .frame(width: side * 0.16, height: side * 0.07)
        case .celebrating:
            HalfDisc().fill(Self.ink).frame(width: side * 0.16, height: side * 0.09)
                .overlay(HalfDisc().fill(Self.cheek).frame(width: side * 0.08, height: side * 0.04).offset(y: side * 0.025))
        }
    }

    private func scarf(_ side: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            Capsule().fill(Self.scarf).frame(width: side * 0.8, height: side * 0.1)
            RoundedRectangle(cornerRadius: side * 0.03).fill(Self.scarf.mix(with: Self.ink, by: 0.15))
                .frame(width: side * 0.1, height: side * 0.2).offset(x: -side * 0.12, y: side * 0.06)
        }
        .offset(y: side * 0.22)
    }

    private func sleepMarks(_ side: CGFloat) -> some View {
        Text("z z").font(.system(size: side * 0.13, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
            .offset(x: side * 0.36, y: -side * 0.38)
    }

    private func sparkles(_ side: CGFloat) -> some View {
        ZStack {
            Image(systemName: "sparkle").font(.system(size: side * 0.12)).offset(x: -side * 0.42, y: -side * 0.32)
            Image(systemName: "sparkle").font(.system(size: side * 0.09)).offset(x: side * 0.43, y: -side * 0.22)
            Image(systemName: "sparkle").font(.system(size: side * 0.07)).offset(x: side * 0.36, y: -side * 0.42)
        }
        .foregroundStyle(Color(red: 0.95, green: 0.68, blue: 0.16))
    }
}

/// A smile when it bends down in the middle, a happy closed eye when it bends up.
private struct Arc: Shape {
    let up: Bool
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: up ? rect.maxY : rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: up ? rect.maxY : rect.minY),
                          control: CGPoint(x: rect.midX, y: up ? rect.minY - rect.height : rect.maxY + rect.height))
        return path
    }
}

private struct HalfDisc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY + rect.height))
        path.closeSubpath()
        return path
    }
}

struct PetCard: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let data = entry.data { content(data) } else { Notice.broken }
    }

    @ViewBuilder private func content(_ data: AppData) -> some View {
        let day = data.petDay(at: entry.date, github: entry.github)
        let creature = PetCreature(color: data.pet.color, mood: day.mood, wearsScarf: data.studio.vibe.theme == .snow)
        if family == .systemSmall {
            VStack(spacing: 4) {
                creature.frame(maxHeight: .infinity)
                Text(data.pet.name).cardFont(14, emphasis: true).lineLimit(1).minimumScaleFactor(0.7)
                Caption(day.line)
            }
            .frame(maxWidth: .infinity)
            .widgetURL(DeepLink.vibe(.pet).url)
        } else {
            HStack(spacing: 14) {
                creature.frame(width: 112)
                VStack(alignment: .leading, spacing: 4) {
                    Text(data.pet.name).cardFont(17, emphasis: true).lineLimit(1).minimumScaleFactor(0.7)
                    Text(day.line).cardFont(13).foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    if day.habitsTotal > 0 { fact("checkmark.circle", "\(day.habitsDone) of \(day.habitsTotal) habits") }
                    if let goal = day.commitGoal {
                        let work = day.countsContributions ? "contributions" : "commits"
                        fact("arrow.triangle.branch", day.commits >= goal ? "\(day.commits) \(work), goal reached" : "\(day.commits) of \(goal) \(work)")
                    }
                    fact("timer", day.focusRounds == 1 ? "1 focus round" : "\(day.focusRounds) focus rounds")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .widgetURL(DeepLink.vibe(.pet).url)
        }
    }

    private func fact(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(.quiet).frame(width: 14).accessibilityHidden(true)
            Caption(text)
        }
    }
}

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
                Text(family == .systemLarge ? String(today.year) : today.startOfDay().formatted(.dateTime.month(.wide))).cardFont(13, emphasis: true)
                Spacer()
                Caption(todayMood.map { "Today: \($0.name)" } ?? "How was today?")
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
                .accessibilityLabel("Today's mood: \(level.name)")
                .accessibilityAddTraits(chosen == level ? .isSelected : [])
            }
        }
    }
}
