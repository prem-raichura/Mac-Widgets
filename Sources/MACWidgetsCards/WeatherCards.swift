import MACWidgetsCore
import SwiftUI
import WidgetKit

private func degrees(_ value: Double) -> String { Weather.wholeDegrees(value).map { "\($0)°" } ?? "–°" }

private extension Weather {
    func time(_ date: Date, _ style: Date.FormatStyle) -> String {
        var style = style
        style.timeZone = TimeZone(identifier: timezone) ?? .current
        return date.formatted(style)
    }
}

/// The weather of the chosen city. The next hours come from the kept forecast, so it changes without a network.
struct WeatherCard: View {
    let entry: GoalEntry
    let family: WidgetFamily

    var body: some View {
        if let data = entry.data {
            if let place = data.weather.place {
                // Weather that was kept for another city does not count.
                if let weather = entry.weather, weather.isFor(place) {
                    content(weather).widgetURL(DeepLink.vibe(.weather).url)
                } else {
                    Notice(title: place.name, action: "The weather is on its way.", link: .vibe(.weather))
                }
            } else {
                Notice(title: "Weather", action: "Choose your city in the app.", link: .vibe(.weather))
            }
        } else { Notice.broken }
    }

    @ViewBuilder private func content(_ weather: Weather) -> some View {
        if family == .systemSmall {
            now(weather)
        } else {
            HStack(spacing: 14) {
                now(weather).frame(width: 118)
                Divider()
                ahead(weather)
            }
        }
    }

    private func now(_ weather: Weather) -> some View {
        let current = weather.now(at: entry.date), condition = WeatherCondition(code: current.code)
        let today = weather.days(from: entry.date).first
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(weather.place).cardFont(13, emphasis: true).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: condition.symbol(isDay: current.isDay)).symbolRenderingMode(.hierarchical).font(.system(size: 20))
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 2)
            Figure(text: degrees(current.temperature), size: 44)
            Text(condition.name).cardFont(13).lineLimit(1).minimumScaleFactor(0.8)
            if let today { Caption("H \(degrees(today.high))  L \(degrees(today.low))") }
            // The licence of the data asks for this wherever it is shown.
            Text(weather.isStale(at: entry.date) ? "As of \(weather.time(weather.fetchedAt, .dateTime.hour().minute())) · Open-Meteo" : "Open-Meteo")
                .cardFont(9).foregroundStyle(.quiet).lineLimit(1).minimumScaleFactor(0.75).padding(.top, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func ahead(_ weather: Weather) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                ForEach(weather.hours(after: entry.date, count: 5), id: \.time) { hour in
                    column(weather.time(hour.time, .dateTime.hour()), WeatherCondition(code: hour.code).symbol(isDay: hour.isDay),
                           degrees(hour.temperature))
                }
            }
            Divider()
            HStack(spacing: 0) {
                ForEach(weather.days(from: entry.date).dropFirst().prefix(3), id: \.date) { day in
                    column(weather.time(day.date, .dateTime.weekday(.abbreviated)), WeatherCondition(code: day.code).symbol(isDay: true),
                           "\(degrees(day.high)) \(degrees(day.low))")
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func column(_ top: String, _ symbol: String, _ bottom: String) -> some View {
        VStack(spacing: 4) {
            Text(top).cardFont(11).foregroundStyle(.quiet)
            Image(systemName: symbol).symbolRenderingMode(.hierarchical).font(.system(size: 15)).frame(height: 17).accessibilityHidden(true)
            Text(bottom).cardFont(12, emphasis: true).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Worked out on the Mac, so it needs no city and no network.
struct MoonCard: View {
    let entry: GoalEntry

    var body: some View {
        let moon = Moon(at: entry.date)
        VStack(alignment: .leading, spacing: 0) {
            MoonDisc(moon: moon).frame(width: 62, height: 62)
            Spacer(minLength: 4)
            Text(moon.phase.name).cardFont(14, emphasis: true).lineLimit(1).minimumScaleFactor(0.8)
            Caption(next(moon))
            Caption("\(Int((moon.illumination * 100).rounded()))% lit")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .widgetURL(DeepLink.vibe(.weather).url)
    }

    private func next(_ moon: Moon) -> String {
        // From the full moon on, the next new moon is the one that comes first.
        let towardsNew = !moon.isWaxing || moon.phase == .full, target = towardsNew ? moon.nextNew : moon.nextFull
        let days = Day(entry.date).days(to: Day(target)), name = towardsNew ? "New moon" : "Full moon"
        return switch days {
        case ...0: "\(name) today"
        case 1: "\(name) tomorrow"
        default: "\(name) in \(days) days"
        }
    }
}

/// The lit part of the moon as seen from the north of the Earth.
public struct MoonDisc: View {
    private let moon: Moon

    public init(moon: Moon) { self.moon = moon }

    public var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2, center = CGPoint(x: size.width / 2, y: size.height / 2)
            context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                         with: .color(.primary.opacity(0.16)))
            // The edge of the moon on the lit side, then back along the line between day and night.
            let side = moon.isWaxing ? 1.0 : -1.0, squeeze = 1 - 2 * moon.illumination
            var lit = Path()
            let steps = 48
            for step in 0...steps {
                let angle = Double.pi * (Double(step) / Double(steps) - 0.5)
                let point = CGPoint(x: center.x + side * radius * cos(angle), y: center.y + radius * sin(angle))
                step == 0 ? lit.move(to: point) : lit.addLine(to: point)
            }
            for step in (0...steps).reversed() {
                let angle = Double.pi * (Double(step) / Double(steps) - 0.5)
                lit.addLine(to: CGPoint(x: center.x + side * radius * cos(angle) * squeeze, y: center.y + radius * sin(angle)))
            }
            lit.closeSubpath()
            context.fill(lit, with: .color(Color(red: 0.97, green: 0.89, blue: 0.62)))
            context.stroke(Path(ellipseIn: CGRect(x: center.x - radius + 0.5, y: center.y - radius + 0.5, width: radius * 2 - 1, height: radius * 2 - 1)),
                           with: .color(.primary.opacity(0.12)), lineWidth: 1)
        }
        .accessibilityLabel("\(moon.phase.name), \(Int((moon.illumination * 100).rounded())) percent lit")
    }
}

/// A focus timer. It counts down by itself, and its buttons work without opening the app.
struct FocusCard: View {
    let entry: GoalEntry
    let family: WidgetFamily
    let hasButtons: Bool

    var body: some View {
        if let data = entry.data { content(data) } else { Notice.broken }
    }

    @ViewBuilder private func content(_ data: AppData) -> some View {
        let settings = data.focusSettings, timer = data.focusTimer.settled(at: entry.date, settings: settings)
        let goal = settings.goal.flatMap { id in data.numberGoals.first { $0.id == id } }
        if family == .systemSmall {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(label(timer)).cardFont(13, emphasis: true)
                    Spacer()
                    if hasButtons { Image(systemName: toggleSymbol(timer)).font(.system(size: 15)).accessibilityHidden(true) }
                }
                Spacer(minLength: 2)
                clock(timer, settings, size: 38)
                bar(timer, settings).padding(.vertical, 8)
                Caption(rounds(timer))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL((hasButtons ? DeepLink.focus(.toggle) : .vibe(.focus)).url)
        } else {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(label(timer)).cardFont(13, emphasis: true)
                    Spacer(minLength: 2)
                    clock(timer, settings, size: 46)
                    bar(timer, settings).padding(.top, 10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 8) {
                    if hasButtons {
                        HStack(spacing: 0) {
                            button(.toggle, toggleSymbol(timer), toggleLabel(timer))
                            button(.skip, "forward.end.fill", "Skip")
                            button(.stop, "stop.fill", "Stop")
                        }
                    }
                    Spacer(minLength: 0)
                    Caption(rounds(timer))
                    if let goal { Caption("Adds 1 to \(goal.title)") }
                }
                .frame(width: 128, alignment: .leading)
            }
            .widgetURL(DeepLink.vibe(.focus).url)
        }
    }

    private func label(_ timer: FocusTimer) -> String {
        if timer.isPaused { return "Paused" }
        return switch timer.phase {
        case .idle: "Focus"
        case .focus: "Focus"
        case .rest: "Rest"
        }
    }

    private func toggleSymbol(_ timer: FocusTimer) -> String { timer.phase != .idle && !timer.isPaused ? "pause.fill" : "play.fill" }

    private func toggleLabel(_ timer: FocusTimer) -> String {
        timer.phase == .idle ? "Start" : timer.isPaused ? "Go on" : "Pause"
    }

    private func rounds(_ timer: FocusTimer) -> String {
        let count = timer.rounds(on: Day(entry.date))
        return count == 1 ? "1 round today" : "\(count) rounds today"
    }

    @ViewBuilder private func clock(_ timer: FocusTimer, _ settings: FocusSettings, size: CGFloat) -> some View {
        Group {
            if let end = timer.endsAt {
                Text(timerInterval: entry.date...max(entry.date, end), countsDown: true)
            } else {
                let seconds = Int(timer.remaining ?? Double(settings.focusMinutes) * 60)
                Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
            }
        }
        .cardFont(size).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
    }

    private func length(_ timer: FocusTimer, _ settings: FocusSettings) -> Double {
        Double(timer.phase == .rest ? settings.restMinutes : settings.focusMinutes) * 60
    }

    @ViewBuilder private func bar(_ timer: FocusTimer, _ settings: FocusSettings) -> some View {
        let total = length(timer, settings)
        if let end = timer.endsAt {
            ProgressView(timerInterval: end.addingTimeInterval(-total)...end, countsDown: true, label: { EmptyView() },
                         currentValueLabel: { EmptyView() })
                .progressViewStyle(.linear).tint(PlannerStyle.planner).controlSize(.mini).frame(height: 4).accessibilityHidden(true)
        } else {
            Meter(timer.remaining.map { $0 / total } ?? 1).accessibilityHidden(true)
        }
    }

    private func button(_ action: FocusAction, _ symbol: String, _ label: String) -> some View {
        Link(destination: DeepLink.focus(action).url) {
            Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(Color.primary)
                .frame(maxWidth: .infinity, minHeight: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
