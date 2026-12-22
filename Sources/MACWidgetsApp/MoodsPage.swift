import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Moods: how a day felt, and the year in one picture (D-021).
struct MoodsPage: View {
    let model: AppModel
    @State private var choice = MoodChoice()
    /// Under the pointer.
    @State private var pointed: Day?
    @State private var isPicking = false
    @FocusState private var focus: Stop?
    @Environment(MoodReminders.self) private var reminders: MoodReminders?
    @Environment(\.openURL) private var openURL
    @Environment(\.designAppearance) private var appearance

    private enum Stop: Hashable { case mood(MoodLevel), remove, back }

    private var today: Day { model.today }
    private var day: Day { choice.day(today: today) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HeroBlock { question }.arrives(0)
            year.arrives(1)
            if let reminders { reminder(reminders).arrives(2) }
            Text("Moods stay on this Mac.").designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
                .frame(maxWidth: .infinity, alignment: .leading).row().arrives(3)
        }
        .onChange(of: model.moodQuestions) { choose(nil) }
    }

    // MARK: The day

    private var question: some View {
        let mood = model.data.mood(on: day)
        return VStack(alignment: .leading, spacing: 12) {
            Text(choice.question(today: today)).designType(.headline).foregroundStyle(Color.token(.textPrimary, in: appearance)).accessibilityAddTraits(.isHeader)
            FlowLayout(spacing: 8) {
                ForEach(MoodLevel.allCases) { level in
                    Button { model.setMood(level, on: day) } label: {
                        HStack(spacing: 6) {
                            Image(systemName: level.symbol).symbolRenderingMode(.hierarchical)
                            Text(level.name)
                            Swatch(level: level)
                        }
                    }
                    .crystalButton(mood == level ? .primary : .secondary, small: true)
                    .focused($focus, equals: .mood(level))
                    .keyboardShortcut(KeyEquivalent(Character(String(level.rawValue))), modifiers: [])
                    .help("\(level.name) (key \(level.rawValue))")
                    .accessibilityLabel(level.name)
                    .accessibilityAddTraits(mood == level ? .isSelected : [])
                }
            }
            if mood != nil || choice.isAnotherDay(today: today) {
                HStack(spacing: 8) {
                    if let mood { Button("Remove mood") { leave(.remove, for: mood) { model.setMood(nil, on: day) } }.crystalButton(.secondary, small: true).focused($focus, equals: .remove) }
                    if choice.isAnotherDay(today: today) {
                        Button("Back to today") { leave(.back, for: model.data.mood(on: today)) { choose(nil) } }.crystalButton(.secondary, small: true).focused($focus, equals: .back)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The button goes away with what it did, so the keyboard moves on to the moods.
    private func leave(_ stop: Stop, for mood: MoodLevel?, _ change: () -> Void) {
        let hadFocus = focus == stop
        change()
        if hadFocus { Task { focus = .mood(mood ?? .okay) } }
    }

    private func choose(_ day: Day?) {
        choice.choose(day, today: today)
        pointed = nil
    }

    // MARK: The year

    private var year: some View {
        let first = model.data.firstMoodYear, years = choice.years(today: today, first: first), year = choice.year(today: today, first: first)
        let moods = model.data.moods(in: year), counts = model.data.moodCounts(in: year), shown = pointed ?? day
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("\(String(year)) in moods").designType(.headline).foregroundStyle(Color.token(.textPrimary, in: appearance)).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button("Pick a day") { isPicking = true }.crystalButton(.secondary, small: true)
                    .popover(isPresented: $isPicking, arrowEdge: .bottom) {
                        DayPicker(selection: Binding(get: { day }, set: { choose($0) }), today: today, limits: Day.earliest...today,
                                  choices: [("Today", today), ("Yesterday", today.adding(-1)), ("1 week ago", today.adding(-7))]) { isPicking = false }
                    }
                step(-1, "chevron.left", "Previous year", from: year, in: years)
                step(1, "chevron.right", "Next year", from: year, in: years)
            }
            MoodGrid(year: MoodYear(year), moods: moods, moodOn: model.data.mood(on:), day: day, today: today, pointed: $pointed, choose: choose)
            Text(MoodYear.words(shown, model.data.mood(on: shown), today: today)).designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance))
                .accessibilityHidden(true)   // The grid says it.
            if counts.isEmpty {
                Text("No moods in \(String(year)) yet.").designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
            } else {
                FlowLayout(spacing: 14) {
                    ForEach(MoodLevel.allCases.reversed()) { level in
                        HStack(spacing: 6) {
                            Swatch(level: level)
                            Text("\(level.name) \(counts[level] ?? 0)").designType(.callout).monospacedDigit().foregroundStyle(Color.token(.textSecondary, in: appearance))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(.reading, cornerRadius: RadiusToken.tile.rawValue)
    }

    // MARK: The reminder

    private func reminder(_ reminders: MoodReminders) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Remind me in the evening", isOn: Binding(get: { model.data.remindsOfMood }, set: { on in Task { await reminders.set(on) } }))
                .toggleStyle(CrystalToggleStyle())
            RowNote(line: MoodReminder.line(isOn: model.data.remindsOfMood, isBlocked: reminders.isBlocked)) { _ in openURL(UpdateNotice.settings) }
        }
        .row()
        .task { await reminders.check() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await reminders.check() } }
    }

    private func step(_ step: Int, _ symbol: String, _ label: String, from year: Int, in years: ClosedRange<Int>) -> some View {
        Button { choice.show(year: year + step) } label: { Image(systemName: symbol) }
            .crystalButton(.icon).disabled(!years.contains(year + step)).help(label).accessibilityLabel(label)
    }
}

/// The colour of a mood, always next to its name.
private struct Swatch: View {
    let level: MoodLevel
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3)
        shape.fill(level.color(dark: appearance.dark)).overlay(shape.strokeBorder(.white.opacity(0.7), lineWidth: 1)).frame(width: 12, height: 12)
    }
}

/// Twelve months of days, drawn as one picture: as 365 buttons, the page took 0.2 s to open. One stop for the Tab key.
private struct MoodGrid: View {
    let year: MoodYear
    /// Of the year on show, for the squares and the months.
    let moods: [Day: MoodLevel]
    /// The chosen day can be in another year.
    let moodOn: (Day) -> MoodLevel?
    let day: Day
    let today: Day
    @Binding var pointed: Day?
    let choose: (Day?) -> Void
    @State private var width = 600.0
    @FocusState private var focused: Bool
    @Environment(\.designAppearance) private var appearance
    @Environment(\.pageScroll) private var scroll
    @Environment(\.accessibilityDifferentiateWithoutColor) private var needsNumbers

    private static let gap = 3.0, names = 36.0, months = MoodYear.monthNames()
    private var side: Double { min(19, max(8, ((width - Self.names - Self.gap * 30) / 31).rounded(.down))) }

    var body: some View {
        let side = side, height = side * 12 + Self.gap * 11
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: Self.gap) {
                ForEach(1...12, id: \.self) { month in
                    Text(Self.months[month - 1]).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance)).lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: side, maxHeight: side, alignment: .leading)
                        .accessibilityElement(children: .ignore)
                        .accessibilityAddTraits(.isStaticText)
                        .accessibilityLabel(year.spoken(month: month, moods: moods, today: today))
                        .id("month-\(month)")
                }
            }
            Canvas { context, _ in draw(in: context, side: side) }
                .frame(width: side * 31 + Self.gap * 30, height: height)
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    let new: Day? = if case .active(let point) = phase { found(at: point) } else { nil }
                    if new != pointed { pointed = new }
                }
                .gesture(SpatialTapGesture().onEnded { tap in if let day = found(at: tap.location) { choose(day) } })
                .focusRing(RoundedRectangle(cornerRadius: 6), isShown: focused, dark: appearance.dark)
                .focusable()
                .focused($focused)
                .focusEffectDisabled()
                .onKeyPress(.leftArrow) { move(.left) }
                .onKeyPress(.rightArrow) { move(.right) }
                .onKeyPress(.upArrow) { move(.up) }
                .onKeyPress(.downArrow) { move(.down) }
                .onKeyPress(.home) { move(.home) }
                .onKeyPress(.end) { move(.end) }
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isStaticText)
                .accessibilityLabel("Chosen day")
                .accessibilityValue(words(day))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: _ = move(.right)
                    case .decrement: _ = move(.left)
                    @unknown default: break
                    }
                }
                .padding(.leading, Self.names)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
    }

    private func words(_ day: Day) -> String { MoodYear.words(day, moodOn(day), today: today) }
    private func found(at point: CGPoint) -> Day? { year.day(at: point, side: side, gap: Self.gap, today: today) }

    private func move(_ move: MoodYear.Move) -> KeyPress.Result {
        let new = MoodYear.move(day, move, shownYear: year.year, today: today)
        choose(new)
        scroll?.scrollTo("month-\(new.month)")
        AccessibilityNotification.Announcement(words(new)).post()
        return .handled
    }

    private func draw(in context: GraphicsContext, side: Double) {
        let ink = Color.token(.textPrimary, in: appearance), corner = side * 0.24
        for (row, days) in year.months.enumerated() {
            for (column, cell) in days.enumerated() {
                let frame = CGRect(x: Double(column) * (side + Self.gap), y: Double(row) * (side + Self.gap), width: side, height: side)
                let square = Path(roundedRect: frame, cornerRadius: corner)
                if let mood = moods[cell] {
                    context.fill(square, with: .color(mood.color(dark: appearance.dark)))
                    if needsNumbers {
                        context.draw(Text(String(mood.rawValue)).font(.system(size: side * 0.62, weight: .bold, design: .rounded)).foregroundStyle(Color(mood.ink(dark: appearance.dark))),
                                     at: CGPoint(x: frame.midX, y: frame.midY))
                    }
                } else {
                    context.fill(square, with: .color(ink.opacity(cell > today ? 0.04 : 0.12)))
                }
                if cell == day || cell == pointed {
                    let line = cell == day ? 2.0 : 1
                    context.stroke(Path(roundedRect: frame.insetBy(dx: line / 2 - 1, dy: line / 2 - 1), cornerRadius: corner), with: .color(ink), lineWidth: line)
                }
            }
        }
    }
}
