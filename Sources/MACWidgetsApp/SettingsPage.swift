import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The settings of the app itself. For now the switches of the menu bar panel; the full page comes with D-028.
struct SettingsPage: View {
    let model: AppModel
    let updates: Updates
    @State private var isChecking = false
    @State private var answer: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            group("General") {
                LoginToggle(fillsWidth: true)
                Toggle(isOn: Binding(get: { model.data.runsInBackground }, set: { on in model.update { $0.runsInBackground = on } })) {
                    SwitchLabel("Run in background", symbol: "dock.arrow.down.rectangle")
                }
                if model.data.runsInBackground {
                    Text("When you close the window, the app leaves the Dock and stays in the menu bar.")
                        .designType(.callout).foregroundStyle(.quiet).fixedSize(horizontal: false, vertical: true)
                }
            }
            group("Updates") {
                UpdateSwitches(updates: updates)
                HStack(spacing: 12) {
                    Button("Check for updates", action: check)
                        .crystalButton(.secondary)
                        .buttonFeedback(isChecking ? .loading : .none)
                        .disabled(isChecking)
                    Text(answer ?? "Version \(updates.current.description)").designType(.callout).foregroundStyle(.quiet)
                }
            }
        }
        .designType(.body)
        .toggleStyle(CrystalToggleStyle())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func group(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).designType(.headline).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func check() {
        isChecking = true
        Task {
            switch await updates.check() {
            case .available:
                updates.showBanner()
                answer = nil
            case .current: answer = "You have the newest version, \(updates.current.description)."
            case .failed: answer = "GitHub could not be reached. Try again later."
            }
            isChecking = false
            AccessibilityNotification.Announcement(answer ?? "A new version is available.").post()
        }
    }
}
