import AppKit
import MACWidgetsCore
import ServiceManagement
import SwiftUI

/// Connects GitHub and sets the commit goals. The connection changes at once, while the goals are part of
/// the Studio's draft until Save.
struct GitHubPanel: View {
    let account: GitHubAccount
    @Binding var goal: GitHubGoal
    /// The heatmap has no goal.
    let showsGoal: Bool

    @Environment(\.openURL) private var openURL
    @State private var copied = false
    @State private var askingForPrivate = false
    @State private var askingToDisconnect = false
    @State private var disconnected = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            connection
            if let problem = account.problem {
                Label(problem, systemImage: "exclamationmark.circle").font(.callout)
                    .accessibilityElement(children: .combine)
            }
            if showsGoal, account.activity != nil {
                Divider()
                goals
            }
            if account.state == .connected {
                Divider()
                options
            }
            LoginToggle(isOffered: account.state == .connected)
        }
        .toggleStyle(.switch)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: account.state) { old, new in announce(from: old, to: new) }
        .confirmationDialog("Include private totals?", isPresented: $askingForPrivate) {
            Button("Continue to GitHub") { account.connect(includePrivate: true) }
        } message: {
            Text("GitHub asks for permission to read your profile. The app then learns how many private "
                + "contributions you made each day, but no names and no code.")
        }
        .confirmationDialog("Disconnect GitHub?", isPresented: $askingToDisconnect) {
            Button("Disconnect", role: .destructive) {
                account.disconnect()
                disconnected = true
            }
        } message: {
            Text("The sign-in and the saved counts are removed from this Mac. Your goals stay.")
        }
    }

    // MARK: Connection

    @ViewBuilder private var connection: some View {
        switch account.state {
        case .off:
            section("GitHub account", "Shows your own commits and contributions. The app reads public activity only "
                + "and asks for no access to your repositories.")
            if !account.isAvailable {
                note("This copy of the app has no GitHub ID. The README explains how to add one.")
            } else {
                connectButton("Connect GitHub")
                if disconnected {
                    note("To take away the app’s access for good, remove it on GitHub as well.")
                    Button("Open GitHub settings") { openURL(account.accessPage) }
                }
            }
        case .waiting(let code): waiting(code)
        case .connected: connected
        case .needsAccess:
            section("Allow access again", "The app was updated, so macOS protects your saved sign-in from it. "
                + "macOS asks for your Mac password once. Choose Always Allow.")
            HStack {
                Button("Allow access") { Task { await account.allowAccess() } }
                    .buttonStyle(.glassProminent).tint(.plannerFill)
                connectButton("Connect again", prominent: false)
            }
        case .needsReconnect:
            section("Sign-in ended", "The last counts stay until you connect again.")
            connectButton("Reconnect GitHub")
        }
    }

    @ViewBuilder private func connectButton(_ title: String, prominent: Bool = true) -> some View {
        if account.isConnecting {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Asking GitHub for a code…")
                Spacer()
                Button("Stop") { account.cancel() }
            }
        } else if prominent {
            Button(title) { connect() }.buttonStyle(.glassProminent).tint(.plannerFill)
        } else {
            Button(title) { connect() }
        }
    }

    private func connect() {
        disconnected = false
        account.connect()
    }

    private func waiting(_ code: DeviceCode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Enter this code on GitHub")
            HStack {
                Text(code.userCode)
                    .font(.system(size: 30, weight: .medium, design: .monospaced))
                    .textSelection(.enabled)
                    .speechSpellsOutCharacters()
                Spacer()
                Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") { copy(code) }
            }
            HStack {
                Button("Open GitHub") { openURL(DeviceCode.page) }
                    .buttonStyle(.glassProminent).tint(.plannerFill)
                Button("Stop") { account.cancel() }
                Spacer()
                Text(timerInterval: min(.now, code.expiresAt)...code.expiresAt, countsDown: true)
                    .monospacedDigit().foregroundStyle(.quiet)
                    .accessibilityLabel("Time left for this code")
            }
            note("Only use a code shown here. Never enter a code that someone sent you.")
        }
    }

    private var connected: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(account.activity?.login ?? "GitHub").font(.system(size: 15, weight: .semibold))
                    .lineLimit(1).truncationMode(.middle)
                TimelineView(.periodic(from: .now, by: 20)) { time in
                    Text(updated(at: time.date)).font(.callout).foregroundStyle(.quiet)
                }
            }
            Spacer()
            TimelineView(.periodic(from: .now, by: 5)) { _ in
                Button("Sync now") { Task { await account.sync() } }
                    .disabled(account.isSyncing || !account.canSync)
                    .help("At most once a minute")
            }
        }
    }

    private func updated(at date: Date) -> String {
        if account.isSyncing { return "Updating…" }
        guard let sync = account.activity?.syncedAt else { return "Not updated yet" }
        guard date.timeIntervalSince(sync) >= 60 else { return "Updated just now" }
        return "Updated \(sync.formatted(.relative(presentation: .numeric)))"
    }

    // MARK: Goals

    private var goals: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Goal counts")
            Picker("Goal counts", selection: $goal.measure) {
                Text("Commits").tag(GitHubGoal.Measure.commits)
                Text("All contributions").tag(GitHubGoal.Measure.contributions)
            }
            .pickerStyle(.segmented).labelsHidden()
            note(goal.measure == .commits
                ? "Public commits only. GitHub does not say how much of your private work is commits."
                : "Commits, pull requests, issues, reviews and private totals.")
            Stepper("Daily goal · \(goal.daily)", value: $goal.daily, in: GitHubGoal.dailyRange)
            Stepper("Weekly goal · \(goal.weekly)", value: $goal.weekly, in: GitHubGoal.weeklyRange)
        }
    }

    // MARK: Options

    private var options: some View {
        VStack(alignment: .leading, spacing: 12) {
            if account.includesPrivate {
                note("Private totals are included. To stop, disconnect and remove the app’s access on GitHub.")
            } else {
                Button("Include private totals…") { askingForPrivate = true }.disabled(account.isConnecting)
            }
            note("GitHub can take up to 24 hours to count a commit. The app checks every half hour while it runs.")
            Button("Disconnect…", role: .destructive) { askingToDisconnect = true }
        }
    }

    // MARK: Pieces

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: title)
            Text(text)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.quiet)
    }

    private func copy(_ code: DeviceCode) {
        NSPasteboard.general.clearContents()
        copied = NSPasteboard.general.setString(code.userCode, forType: .string)
    }

    private func announce(from old: GitHubAccount.State, to new: GitHubAccount.State) {
        switch new {
        case .waiting(let code):
            copy(code)
            AccessibilityNotification.Announcement("The code for GitHub is copied.").post()
        case .connected where old != .connected:
            AccessibilityNotification.Announcement("GitHub is connected.").post()
        default: copied = false
        }
    }
}

/// Counts are only updated while the app runs, so it can start with the Mac. Once switched on, the switch
/// stays visible without a connection too.
private struct LoginToggle: View {
    let isOffered: Bool
    @State private var wasOn = false
    @State private var isOn = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isOffered || wasOn { Toggle("Open at login", isOn: Binding(get: { isOn }, set: change)) }
            if let problem { Text(problem).font(.callout).foregroundStyle(.quiet) }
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
