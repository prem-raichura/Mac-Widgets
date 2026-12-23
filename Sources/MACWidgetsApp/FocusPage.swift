import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Focus as a sentence: what it is for, how long it still takes and what comes next (D-022).
struct FocusPage: View {
    let model: AppModel
    @Environment(FocusController.self) private var focus: FocusController?
    @Environment(\.designAppearance) private var appearance
    @Environment(\.designIsSeen) private var isSeen

    /// A length was changed while a session or break runs.
    @State private var changedLength = false

    private var settings: FocusSettings { model.data.focusSettings }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TimelineView(CountdownSchedule(end: model.data.focusTimer.endsAt, isSeen: isSeen)) { _ in now }
            rows.padding(.top, 32)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var now: some View {
        let data = model.data, date = model.date
        let timer = data.focusTimer.settled(at: date, settings: settings)
        return VStack(alignment: .leading, spacing: 0) {
            PageLineView(line: FocusLines.sentence(data, at: date), isLarge: true, model: model)
                .arrives(1)
                .accessibilityAddTraits(.updatesFrequently)
            ProgressLine(fraction: FocusLines.fraction(data, at: date)).padding(.top, 18).arrives(2)
            HStack(spacing: 8) {
                Button(timer.phase == .idle ? "Start focus" : timer.isPaused ? "Resume" : "Pause") { focus?.perform(.toggle) }.crystalButton(.primary)
                if timer.phase != .idle {
                    Button(timer.phase == .rest ? "Skip break" : "Skip") { focus?.perform(.skip) }.crystalButton(.secondary)
                        .help(timer.phase == .rest ? "End the break now" : "Go to the break without counting this session")
                    // During a break, Skip ends everything already.
                    if timer.phase == .focus {
                        Button("Stop") { focus?.perform(.stop) }.quietButton().help("End this session without counting it")
                    }
                }
            }
            .padding(.top, 20).arrives(3)
        }
    }

    private var rows: some View {
        VStack(spacing: 8) {
            SettingRow("Session length") {
                HStack(spacing: 4) {
                    CrystalSegmented("Session length", selection: length(\.focusMinutes), options: settings.usualSessions.map { ($0, "\($0) min") }).fixedSize()
                    Menu {
                        Picker("Session length", selection: length(\.focusMinutes)) { ForEach(settings.allSessions, id: \.self) { Text("\($0) min").tag($0) } }
                            .pickerStyle(.inline).labelsHidden()
                    } label: { Image(systemName: "chevron.down") }
                        .menuIndicator(.hidden).menuStyle(.button).quietButton().fixedSize()
                        .accessibilityLabel("Other session length").help("Other length")
                }
            }
            .arrives(4)
            SettingRow("Break length") { ChoiceMenu("Break length", selection: length(\.restMinutes), options: settings.allBreaks.map { ($0, "\($0) min") }) }.arrives(5)
            SettingRow("Sessions per round") {
                ChoiceMenu("Sessions per round", selection: binding(\.sessionsPerRound), options: FocusSettings.roundRange.map { ($0, "\($0)") })
            }
            .arrives(6)
            SettingRow("Linked goal") {
                Button(model.data.focusGoalTitle.map(Notice.name) ?? "Choose") { model.chooseFocusGoal(from: .linkedGoal) }.crystalButton(.secondary, small: true)
                    .takesFocusBack(model, as: .linkedGoal)
                    .accessibilityLabel("Linked goal, \(model.data.focusGoalTitle ?? "none"), choose")
            }
            .arrives(7)
            VStack(alignment: .leading, spacing: 2) {
                Toggle("Show a floating timer while focusing", isOn: binding(\.showsFloatingTimer)).toggleStyle(CrystalToggleStyle())
                if settings.showsFloatingTimer, model.data.pet.hidesWhileSharing {
                    Text("“Hide while I share my screen” on the Nimbus page hides it for now.")
                        .designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
                }
            }
            .row().arrives(8)
            if changedLength, model.data.focusTimer.phase != .idle {
                QuietText("A new length counts from the next session or break.").frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 14)
            }
        }
        .onChange(of: model.data.focusTimer.phase) { changedLength = false }
    }

    private func length(_ path: WritableKeyPath<FocusSettings, Int>) -> Binding<Int> {
        Binding(get: { settings[keyPath: path] }, set: { value in
            if value != settings[keyPath: path] { changedLength = true }
            model.update { $0.focusSettings[keyPath: path] = value }
        })
    }

    private func binding<Value>(_ path: WritableKeyPath<FocusSettings, Value>) -> Binding<Value> {
        Binding(get: { settings[keyPath: path] }, set: { value in model.update { $0.focusSettings[keyPath: path] = value } })
    }
}

/// "Session 2 of 4", where other pages have their title.
struct FocusSession: View {
    let model: AppModel
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let _ = model.today
        // The controller saves the end of a session, which draws this again. The minute is for midnight.
        TimelineView(.everyMinute) { _ in
            Text(FocusLines.session(model.data, at: model.date)).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance))
        }
        .accessibilityAddTraits(.isHeader)
    }
}
