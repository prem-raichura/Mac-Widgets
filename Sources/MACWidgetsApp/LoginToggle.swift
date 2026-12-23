import ServiceManagement
import SwiftUI

/// Counts are only updated and snow only falls while the app runs, so it can start with the Mac.
struct LoginToggle: View {
    @State private var isOn = false
    @State private var problem: String?

    var body: some View {
        SettingToggle("Open at login", isOn: Binding(get: { isOn }, set: change), note: problem)
            .onAppear(perform: refresh)
    }

    private func change(_ on: Bool) {
        problem = nil
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            problem = "Open at login could not be changed. Change it in System Settings > General > Login Items & Extensions."
        }
        refresh()
        if on, SMAppService.mainApp.status == .requiresApproval {
            problem = "Allow MAC Widgets in System Settings > General > Login Items & Extensions."
        }
    }

    private func refresh() { isOn = SMAppService.mainApp.status == .enabled }
}
