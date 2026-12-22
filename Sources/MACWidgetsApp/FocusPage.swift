import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Focus as a sentence: what it is for, how long it still takes and what comes next (D-022).
struct FocusPage: View {
    let model: AppModel
    @Environment(FocusController.self) private var focus: FocusController?
    @Environment(\.designAppearance) private var appearance

    private var settings: FocusSettings { model.data.focusSettings }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TimelineView(CountdownSchedule(end: model.data.focusTimer.endsAt)) { _ in now }
            rows.padding(.top, 32)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var now: some View {
        let data = model.data, date = model.date
        let timer = data.focusTimer.settled(at: date, settings: settings)
        return VStack(alignment: .leading, spacing: 0) {
            Text(FocusLines.session(data, at: date)).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance)).arrives(0)
            PageLineView(line: FocusLines.sentence(data, at: date), isLarge: true, model: model)
                .padding(.top, 10).arrives(1)
                .accessibilityAddTraits(.updatesFrequently)
            ProgressLine(fraction: FocusLines.fraction(data, at: date), isBreak: timer.phase == .rest).padding(.top, 18).arrives(2)
            HStack(spacing: 8) {
                Button(timer.phase == .idle ? "Start focus" : timer.isPaused ? "Resume" : "Pause") { focus?.perform(.toggle) }.crystalButton(.primary)
                if timer.phase != .idle {
                    Button(timer.phase == .rest ? "Skip break" : "Skip") { focus?.perform(.skip) }.crystalButton(.secondary)
                        .help(timer.phase == .rest ? "End the break now" : "Go to the break without counting this session")
                    // During a break, Skip ends everything already.
                    if timer.phase == .focus {
                        Button("Stop") { focus?.perform(.stop) }.crystalButton(.secondary).help("End this session without counting it")
                    }
                }
            }
            .padding(.top, 20).arrives(3)
        }
    }

    private var rows: some View {
        VStack(spacing: 8) {
            SettingRow("Session length") { CrystalStepper("Session length", value: binding(\.focusMinutes), step: 5, range: FocusSettings.focusRange, unit: "min") }.arrives(4)
            SettingRow("Break length") { CrystalStepper("Break length", value: binding(\.restMinutes), range: FocusSettings.restRange, unit: "min") }.arrives(5)
            SettingRow("Sessions per round") { CrystalStepper("Sessions per round", value: binding(\.sessionsPerRound), range: FocusSettings.roundRange) }.arrives(6)
            SettingRow("Linked goal") {
                Button(model.data.focusGoalTitle.map(Notice.name) ?? "Choose") { model.chooseFocusGoal(from: .linkedGoal) }.crystalButton(.secondary, small: true)
                    .takesFocusBack(model, as: .linkedGoal)
                    .accessibilityLabel("Linked goal, \(model.data.focusGoalTitle ?? "none"), choose")
            }
            .arrives(7)
            Toggle("Tell me when a session ends", isOn: binding(\.notifies)).toggleStyle(CrystalToggleStyle()).row().arrives(8)
            VStack(alignment: .leading, spacing: 2) {
                Toggle("Show a floating timer while focusing", isOn: binding(\.showsFloatingTimer)).toggleStyle(CrystalToggleStyle())
                if settings.showsFloatingTimer, model.data.pet.hidesWhileSharing {
                    Text("Hidden for now, together with \(model.data.pet.name), by “Hide while I share my screen”.")
                        .designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
                }
            }
            .row().arrives(9)
            Text("A new length counts from the next session.").designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
                .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 14).arrives(10)
        }
    }

    private func binding<Value>(_ path: WritableKeyPath<FocusSettings, Value>) -> Binding<Value> {
        Binding(get: { settings[keyPath: path] }, set: { value in model.update { $0.focusSettings[keyPath: path] = value } })
    }
}

/// A setting with its control on the right, on the same glass as the rows of the lists.
struct SettingRow<Control: View>: View {
    let title: String
    @ViewBuilder let control: Control
    @Environment(\.designAppearance) private var appearance

    init(_ title: String, @ViewBuilder control: () -> Control) {
        self.title = title
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(title).designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance)).accessibilityHidden(true)
            Spacer(minLength: 0)
            control
        }
        .row()
    }
}

/// How much of the session or break is over.
private struct ProgressLine: View {
    let fraction: Double
    let isBreak: Bool
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let color = Color.token(isBreak ? .brandPeach : .brandBlue, in: appearance)
        GeometryReader { space in
            Capsule().fill(color.opacity(0.2))
                .overlay(alignment: .leading) { Capsule().fill(color).frame(width: space.size.width * fraction) }
                .clipShape(Capsule())
        }
        // Without an animation: a second is less than half a point, and moving that costs 6% of a processor for hours.
        .frame(height: 5)
        .accessibilityHidden(true)   // The sentence says it.
    }
}
