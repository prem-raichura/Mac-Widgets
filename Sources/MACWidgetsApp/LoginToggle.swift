import ServiceManagement
import SwiftUI

/// Counts are only updated and snow only falls while the app runs, so it can start with the Mac. Once
/// switched on, the switch stays visible where it would not be offered otherwise.
struct LoginToggle: View {
    var isOffered = true
    var fillsWidth = false
    @State private var wasOn = false
    @State private var isOn = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isOffered || wasOn {
                Toggle(isOn: Binding(get: { isOn }, set: change)) {
                    if fillsWidth {
                        Label("Open at login", systemImage: "power").frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text("Open at login")
                    }
                }
            }
            if let problem {
                Text(problem).font(.callout).foregroundStyle(.quiet).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear(perform: refresh)
    }

    private func change(_ on: Bool) {
        problem = nil
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            problem = error.localizedDescription
        }
        refresh()
        if on, SMAppService.mainApp.status == .requiresApproval {
            problem = "Allow MAC Widgets in System Settings > General > Login Items."
        }
    }

    private func refresh() {
        isOn = SMAppService.mainApp.status == .enabled
        if isOn { wasOn = true }
    }
}
