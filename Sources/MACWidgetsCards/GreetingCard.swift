import MACWidgetsCore
import SwiftUI
import WidgetKit

/// Says hi as a sentence: "hi Prem [DEC|21] Mon / It's (clock) 10:43 and [22°C] / GATE in [47 days]".
struct GreetingCard: View {
    let entry: GoalEntry
    /// Off in the app, where a click on the card opens Widget Studio, and pictures cannot draw links.
    let hasLinks: Bool

    var body: some View {
        if let data = entry.data {
            content(Greeting.make(name: data.studio.greetingName ?? "", data: data, weather: entry.weather, at: entry.date))
                .widgetURL(DeepLink.open.url)
        } else { Notice.broken }
    }

    private func content(_ greeting: Greeting) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(greeting.hello).font(WidgetLook.Face.caveat.font(size: 28, weight: .bold)).minimumScaleFactor(0.6).handwriting(size: 28)
                HStack(spacing: 6) {
                    CardChip(text: greeting.month)
                    Text("\(greeting.day)").cardFont(19, emphasis: true).padding(.trailing, 8)
                }
                .padding(2).background(Capsule().fill(.primary.opacity(0.12)))
                Text(greeting.weekday).cardFont(20, emphasis: true)
            }
            HStack(spacing: 7) {
                Text("It’s").cardFont(20, emphasis: true)
                ClockFace(hands: greeting.hands).frame(width: 26, height: 26)
                Text(greeting.time).cardFont(20, emphasis: true).monospacedDigit()
                Text("and").cardFont(20, emphasis: true)
                link(.vibe(.weather)) {
                    CardChip(text: greeting.weather?.text ?? "–°", symbol: greeting.weather?.symbol, tone: .weather)
                }
            }
            if let third = greeting.third { line(third) }
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private func link(_ target: DeepLink, @ViewBuilder _ label: () -> some View) -> some View {
        if hasLinks { Link(destination: target.url, label: label) } else { label() }
    }

    @ViewBuilder private func line(_ third: GreetingThird) -> some View {
        switch third {
        case .goal(_, let title, let days):
            link(.show(.dates)) {
                HStack(spacing: 7) {
                    Text(title).cardFont(17, emphasis: true).truncationMode(.tail)
                    if days > 0 { Text("in").cardFont(17) }
                    CardChip(text: days == 0 ? "today" : days == 1 ? "1 day" : "\(days) days")
                }
            }
        case .focus(let minutes):
            link(.vibe(.focus)) {
                HStack(spacing: 7) {
                    Text("Focus").cardFont(17, emphasis: true)
                    CardChip(text: "\(minutes) min")
                    Text("left").cardFont(17)
                }
            }
        }
    }
}

/// A small clock face whose hands show the time of the picture.
private struct ClockFace: View {
    let hands: ClockHands

    var body: some View {
        ZStack {
            Circle().fill(.primary.opacity(0.12)).overlay(Circle().strokeBorder(.primary.opacity(0.35), lineWidth: 1))
            ForEach(0..<12, id: \.self) { mark in
                Capsule().fill(.primary.opacity(mark % 3 == 0 ? 0.7 : 0.4)).frame(width: 1, height: mark % 3 == 0 ? 3 : 2)
                    .offset(y: -10).rotationEffect(.degrees(Double(mark) * 30))
            }
            hand(length: 7, width: 2, angle: hands.hourAngle)
            hand(length: 10, width: 1.3, angle: hands.minuteAngle)
            Circle().fill(.primary).frame(width: 2.5, height: 2.5)
        }
        .accessibilityHidden(true)
    }

    private func hand(length: Double, width: Double, angle: Double) -> some View {
        Capsule().fill(.primary).frame(width: width, height: length)
            .offset(y: -length / 2).rotationEffect(.degrees(angle))
    }
}
