import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Picks one day. A click chooses and closes; arrow keys move, Return closes.
struct DayPicker: View {
    @Binding var selection: Day
    let today: Day
    let limits: ClosedRange<Day>
    let choices: [(label: String, day: Day)]
    let close: () -> Void
    @State private var month: Day?
    @FocusState private var focused: Bool
    @Environment(\.designTextSize) private var textSize

    var body: some View {
        VStack(spacing: 12) {
            MonthCalendar(
                month: Binding(get: { month ?? selection }, set: { month = $0 }), today: today, limits: limits,
                isFilled: { $0 == selection }, filledValue: "Selected"
            ) { day in
                selection = day
                close()
            }
            .focusable()
            .focused($focused)
            .focusEffectDisabled()
            .onMoveCommand { direction in
                switch direction {
                case .left: move(to: selection.adding(-1))
                case .right: move(to: selection.adding(1))
                case .up: move(to: selection.adding(-7))
                case .down: move(to: selection.adding(7))
                @unknown default: break
                }
            }
            .onKeyPress(.pageUp) { move(to: selection.addingMonths(-1)) }
            .onKeyPress(.pageDown) { move(to: selection.addingMonths(1)) }
            .onKeyPress(.return) {
                close()
                return .handled
            }
            let offered = choices.filter { limits.contains($0.day) }
            if !offered.isEmpty {
                Divider()
                HStack(spacing: 6) {
                    ForEach(offered, id: \.label) { choice in
                        Button(choice.label) { move(to: choice.day) }
                            .buttonStyle(ChoiceButtonStyle(isSelected: choice.day == selection))
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 292 * textSize.rawValue)
        .onAppear { focused = true }
    }

    @discardableResult
    private func move(to day: Day) -> KeyPress.Result {
        selection = day.clamped(to: limits)
        month = selection
        return .handled
    }
}

/// One month of days to click, with its month and year to jump by. Also used to correct check-ins.
struct MonthCalendar: View {
    /// Any day of the month on show.
    @Binding var month: Day
    let today: Day
    let limits: ClosedRange<Day>
    let isFilled: (Day) -> Bool
    /// How VoiceOver calls a filled day.
    let filledValue: String
    let pick: (Day) -> Void

    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
    @Environment(\.designTextSize) private var textSize
    private var rowHeight: Double { 32 * textSize.rawValue }

    var body: some View {
        let grid = MonthGrid(on: month), labels = 20 * textSize.rawValue
        VStack(spacing: 10) {
            header(grid)
            LazyVGrid(columns: Self.columns, spacing: 2) {
                ForEach(0..<7, id: \.self) { column in
                    Text(grid.weekdayLabels[column]).designType(.caption)
                        .foregroundStyle(.quiet).frame(height: labels).accessibilityHidden(true)
                }
                ForEach(0..<grid.leadingSpaces, id: \.self) { _ in Color.clear.frame(height: rowHeight) }
                ForEach(grid.days, id: \.self) { day in
                    Button(String(day.day)) { pick(day) }
                        .buttonStyle(DayButtonStyle(isFilled: isFilled(day), isToday: day == today))
                        .disabled(!limits.contains(day))
                        .accessibilityLabel(day.startOfDay().formatted(date: .complete, time: .omitted))
                        .accessibilityValue(isFilled(day) ? filledValue : "")
                        .accessibilityAddTraits(isFilled(day) ? .isSelected : [])
                }
            }
            // Room for six weeks, so the buttons stay in place from month to month.
            .frame(height: labels + 6 * (rowHeight + 2), alignment: .top)
        }
    }

    private func header(_ grid: MonthGrid) -> some View {
        HStack(spacing: 2) {
            Menu {
                ForEach(1...12, id: \.self) { number in
                    let target = month.addingMonths(number - month.month)
                    Button(target.startOfDay().formatted(.dateTime.month(.wide))) { show(target) }
                        .disabled(!isAvailable(target))
                }
            } label: {
                MenuTitle(month.startOfDay().formatted(.dateTime.month(.wide)))
            }
            .accessibilityLabel("Month, \(month.startOfDay().formatted(.dateTime.month(.wide)))")
            Menu {
                ForEach(years, id: \.self) { year in
                    Button(String(year)) { show(month.addingMonths((year - month.year) * 12)) }
                }
            } label: {
                MenuTitle(String(month.year))
            }
            .accessibilityLabel("Year, \(String(month.year))")
            Spacer(minLength: 0)
            Button("Previous month", systemImage: "chevron.left") { show(month.addingMonths(-1)) }
                .disabled(grid.days[0] <= limits.lowerBound)
            Button("Next month", systemImage: "chevron.right") { show(month.addingMonths(1)) }
                .disabled(grid.days[grid.days.count - 1] >= limits.upperBound)
        }
        .menuStyle(.button).menuIndicator(.hidden)
        .buttonStyle(HeaderButtonStyle())
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Ten years back and thirty ahead, as far as the limits allow.
    private var years: ClosedRange<Int> {
        let last = max(limits.lowerBound.year, min(limits.upperBound.year, today.year + 30))
        return max(limits.lowerBound.year, min(today.year, last) - 10)...last
    }

    private func isAvailable(_ day: Day) -> Bool {
        let days = MonthGrid(on: day).days
        return days[0] <= limits.upperBound && days[days.count - 1] >= limits.lowerBound
    }

    private func show(_ day: Day) { month = day.clamped(to: limits) }
}

// MARK: - Styles

/// The month or year with a small arrow, so that it reads as something to open.
private struct MenuTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(spacing: 4) {
            Text(text)
            Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.quiet)
        }
    }
}

private struct DayButtonStyle: ButtonStyle {
    let isFilled: Bool
    let isToday: Bool
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.designAppearance) private var appearance
    @Environment(\.designTextSize) private var textSize

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .designType(isFilled || isToday ? .button : .body).monospacedDigit()
            .foregroundStyle(isFilled ? AnyShapeStyle(Color.token(.onAccent, in: appearance)) : isToday ? AnyShapeStyle(Color.token(.brandBlue, in: appearance)) : AnyShapeStyle(.primary))
            .frame(width: 32 * textSize.rawValue, height: 32 * textSize.rawValue)
            .background {
                if isFilled {
                    Circle().fill(Color.token(.brandBlue, in: appearance))
                } else if isEnabled && (hovering || configuration.isPressed) {
                    Circle().fill(.primary.opacity(configuration.isPressed ? 0.16 : 0.08))
                }
            }
            .overlay { if isToday && !isFilled { Circle().strokeBorder(Color.token(.brandBlue, in: appearance), lineWidth: 1.5) } }
            .opacity(isEnabled ? 1 : 0.3)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

private struct HeaderButtonStyle: ButtonStyle {
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .designType(.headline).monospacedDigit()
            .padding(.horizontal, 7)
            .frame(minWidth: 28, minHeight: 28)
            .background(.primary.opacity(isEnabled && (hovering || configuration.isPressed) ? 0.08 : 0),
                        in: .rect(cornerRadius: 7))
            .opacity(isEnabled ? 1 : 0.3)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

private struct ChoiceButtonStyle: ButtonStyle {
    let isSelected: Bool
    @Environment(\.designAppearance) private var appearance

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .designType(.chip).lineLimit(1)
            .foregroundStyle(isSelected ? AnyShapeStyle(Color.token(.onAccent, in: appearance)) : AnyShapeStyle(.primary))
            .frame(maxWidth: .infinity, minHeight: 26)
            .background(isSelected ? AnyShapeStyle(Color.token(.brandBlue, in: appearance))
                : AnyShapeStyle(.primary.opacity(configuration.isPressed ? 0.14 : 0.06)), in: Capsule())
            .contentShape(Capsule())
    }
}
