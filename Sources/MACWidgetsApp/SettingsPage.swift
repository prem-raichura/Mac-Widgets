import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The settings of the app itself, in one page of short groups (D-028).
struct SettingsPage: View {
    let model: AppModel
    let updates: Updates
    @State private var isChecking = false
    @State private var answer: String?
    @State private var isBlocked = false
    @State private var copied = false
    @Environment(\.openURL) private var openURL
    @Environment(\.pageScroll) private var scroll

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                RowCaption("General").padding(.top, -12)
                LoginToggle()
                SettingToggle("Run in background", isOn: binding(\.runsInBackground), note: "Without a window, the app leaves the Dock and stays in the menu bar.")
            }
            .arrives(0)
            Group {
                RowCaption("Appearance")
                SettingRow("Colours") {
                    CrystalSegmented("Colours", selection: binding(\.appearance.scheme), options: AppearanceSettings.Scheme.allCases.map { ($0, $0.name) }).fixedSize()
                }
                SettingRow("Text size", note: "Widgets keep their size.") {
                    CrystalSegmented("Text size", selection: binding(\.appearance.textSize), options: [(.smaller, "Smaller"), (.standard, "Default"), (.larger, "Larger"), (.largest, "Largest")]).fixedSize()
                }
                SettingToggle("High-contrast glass", isOn: binding(\.appearance.highContrastGlass), note: "Solid surfaces with stronger text and edges.")
            }
            .arrives(1)
            Group {
                RowCaption("Notifications")
                SettingToggle("New versions", isOn: Binding(get: { model.data.notifiesAboutUpdates }, set: changeNotifications))
                    .disabled(!model.data.checksForUpdates)
                if isBlocked, model.data.notifiesAboutUpdates {
                    SettingRow("Notifications are off for MAC Widgets", isSpoken: true) { Button("Open System Settings") { openURL(UpdateNotice.settings) }.crystalButton(.secondary, small: true) }
                }
                SettingToggle("End of a focus session or break", isOn: binding(\.focusSettings.notifies))
            }
            .arrives(2)
            Group {
                RowCaption("Privacy")
                SettingRow("Your data", note: "Everything you add stays on this Mac. Once a day the app asks GitHub if there is a new version. You can turn this off below. If you connect GitHub, the app reads your activity. For weather, Open-Meteo gets the city you search for and its position.", isSpoken: true) {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([Store().fileURL]) }.crystalButton(.secondary, small: true)
                }
                SettingRow("Accessibility access, \(model.data.pet.seesSystem ? "on" : "off")", note: "Only Nimbus can use it, to find the Dock and the text cursor. Text is never read.") {
                    Button("Open Nimbus") { model.show(.nimbus, at: .nimbusPrivacy) }.crystalButton(.secondary, small: true)
                        .accessibilityLabel("Accessibility access, \(model.data.pet.seesSystem ? "on" : "off"), open Nimbus")
                }
            }
            .arrives(3)
            Group {
                RowCaption("Updates").id(Self.updates)
                if let version = updates.available { newVersion(version) }
                SettingToggle("Check for updates every day", isOn: Binding(get: { model.data.checksForUpdates }, set: { updates.setChecking($0) }))
                SettingRow(answer ?? "Version \(updates.current.description)", isSpoken: true) {
                    Button("Check now", action: check).crystalButton(.secondary, small: true).buttonFeedback(isChecking ? .loading : .none)
                }
            }
            .arrives(4)
            Group {
                RowCaption("About")
                Lockup(detail: "Version \(updates.current.description)").padding(.horizontal, 4).padding(.vertical, 8)
                SettingRow("By Prem Raichura", note: "Free and open, under the MIT licence.", isSpoken: true) {
                    Button("View on GitHub") { openURL(URL(string: "https://github.com/prem-raichura/Mac-Widgets")!) }.crystalButton(.secondary, small: true)
                }
            }
            .arrives(5)
        }
        // Somebody came for the new version, which is far down.
        .task(id: model.target) {
            guard model.target == .update, (try? await Task.sleep(for: .milliseconds(80))) != nil else { return }
            scroll?.scrollTo(Self.updates, anchor: .top)
            model.takeTarget(.update)
        }
    }

    private static let updates = "updates"

    private func newVersion(_ version: AppVersion) -> some View {
        let method = InstallMethod()
        return SettingRow("Version \(version.description) is ready", note: copied ? "Copied. \(method.place)" : "Copy the command, then paste it into Terminal.", isSpoken: true) {
            HStack(spacing: 8) {
                Button("See what’s new") { if let page = updates.page { openURL(page) } }.crystalButton(.secondary, small: true)
                Button("Copy update command") {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.setString(method.command, forType: .string)
                    if copied { AccessibilityNotification.Announcement("Copied. \(method.place)").post() }
                }
                .crystalButton(.primary, small: true).help(method.command)
            }
            .fixedSize()
        }
    }

    private func binding<Value>(_ path: WritableKeyPath<AppData, Value>) -> Binding<Value> {
        Binding(get: { model.data[keyPath: path] }, set: { value in model.update { $0[keyPath: path] = value } })
    }

    private func changeNotifications(_ on: Bool) {
        guard model.update({ $0.notifiesAboutUpdates = on }), on else { return }
        Task { isBlocked = await !UpdateNotice.isAllowed() }
    }

    private func check() {
        guard !isChecking else { return }
        isChecking = true
        Task {
            switch await updates.check() {
            case .available: answer = nil
            case .current: answer = "You have the newest version, \(updates.current.description)."
            case .failed: answer = "GitHub could not be reached. Try again later."
            }
            isChecking = false
            AccessibilityNotification.Announcement(answer ?? "A new version is ready.").post()
        }
    }
}
