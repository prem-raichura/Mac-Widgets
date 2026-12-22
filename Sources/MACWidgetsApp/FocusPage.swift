import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

struct FocusPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    @Environment(FocusController.self) private var focus: FocusController?

    private var settings: FocusSettings { model.data.focusSettings }
    private var timer: FocusTimer { model.data.focusTimer }

    var body: some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 18) {
                LiveCard(kind: .focus, family: .systemMedium, model: model, gitHub: gitHub)
                LiveCard(kind: .focus, family: .systemSmall, model: model, gitHub: gitHub)
                Button("Style these widgets", systemImage: "slider.horizontal.3") { model.openStudio(.focus) }
                    .buttonStyle(AddLinkStyle())
            }
            .frame(width: 344)
            panel.frame(maxWidth: 380, alignment: .leading).vibePanel(model.data.studio.vibe)
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Button(timer.phase == .idle ? "Start" : timer.isPaused ? "Go on" : "Pause") { focus?.perform(.toggle) }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.space, modifiers: [])
                Button("Skip") { focus?.perform(.skip) }.disabled(timer.phase == .idle)
                Button("Stop") { focus?.perform(.stop) }.disabled(timer.phase == .idle)
            }
            .controlSize(.large)
            Divider()
            Stepper(value: binding(\.focusMinutes), in: FocusSettings.focusRange, step: 5) {
                Text("Focus for \(settings.focusMinutes) minutes")
            }
            Stepper(value: binding(\.restMinutes), in: FocusSettings.restRange) {
                Text("Rest for \(settings.restMinutes) minutes")
            }
            Text("Changes count from the next round.").font(.callout).foregroundStyle(.quiet)
            Divider()
            Picker("Count rounds in", selection: binding(\.goal)) {
                Text("No goal").tag(nil as UUID?)
                ForEach(model.data.numberGoals) { goal in Text(goal.title).tag(Optional(goal.id)) }
            }
            if model.data.numberGoals.isEmpty {
                Text("Add a goal in Numbers to count your rounds there.").font(.callout).foregroundStyle(.quiet)
            }
            Toggle(isOn: binding(\.notifies)) {
                Text("Tell me when a round ends").frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
        }
    }

    private func binding<Value>(_ path: WritableKeyPath<FocusSettings, Value>) -> Binding<Value> {
        Binding(get: { settings[keyPath: path] }, set: { value in model.update { $0.focusSettings[keyPath: path] = value } })
    }
}
