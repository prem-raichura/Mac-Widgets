import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// GitHub: today's count, the year, the account and the targets (D-021).
struct GitHubPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    @State private var targets: GitHubTargets
    /// GitHub itself still knows the app until its access is removed there.
    @State private var wasDisconnected = false
    /// The control with the keyboard went away, and the one that comes next is not there yet.
    @State private var owesFocus = false
    @FocusState private var focus: Stop?
    @Environment(\.openURL) private var openURL
    @Environment(\.designAppearance) private var appearance

    private enum Stop: Hashable { case line, open, count, include }

    /// Where the page stands, for the keyboard.
    private enum Phase: Equatable { case off, askingMac, connecting, waiting, stuck, syncing, connected }

    init(model: AppModel, gitHub: GitHubAccount) {
        self.model = model
        self.gitHub = gitHub
        _targets = State(initialValue: GitHubTargets(model: model))
    }

    var body: some View {
        // Draws again when GitHub may be asked again. A new day comes with the model. macOS never draws the last date.
        TimelineView(.explicit([.distantPast] + (gitHub.nextSync.map { [$0.addingTimeInterval(0.1)] } ?? []) + [.distantFuture])) { _ in
            let lines = lines(on: model.today)
            VStack(alignment: .leading, spacing: 8) {
                top(lines).padding(.bottom, 8).arrives(0)
                if let activity = gitHub.activity { year(activity).padding(.bottom, 8).arrives(1) }
                if let note = lines.note { problem(note, hasHero: lines.hero != nil).padding(.bottom, 8) }
                rows(week: lines.week)
            }
        }
        .onChange(of: phase) { old, new in handOver(from: old, to: new) }
        .onDisappear { targets.save() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in targets.save() }
    }

    private var firstWeekday: Int { model.data.studio.weekStart.weekday }

    /// `today` is here so that the page is drawn again at midnight.
    private func lines(on today: Day) -> GitHubLines {
        let stage: GitHubStage = switch gitHub.state {
        case .off: .off
        case .waiting: .waiting
        case .connected: .connected
        case .needsAccess: .needsAccess
        case .needsReconnect: .needsReconnect
        }
        return .make(stage: stage, activity: gitHub.activity, goal: targets.goal, firstWeekday: firstWeekday, isAvailable: gitHub.isAvailable, isConnecting: gitHub.isConnecting,
                     isAskingMac: gitHub.isAskingMac, isSyncing: gitHub.isSyncing, signInProblem: gitHub.signInProblem, problem: gitHub.problem, at: .now)
    }

    // MARK: The hero

    @ViewBuilder private func top(_ lines: GitHubLines) -> some View {
        VStack(spacing: 8) {
            HeroBlock {
                if case .waiting(let code) = gitHub.state {
                    waiting(code)
                } else if let line = lines.hero {
                    self.line(line, inHero: true).focused($focus, equals: .line)
                } else {
                    counts(lines)
                }
            }
            if wasDisconnected, gitHub.state == .off {
                LiveLineView(LiveLine("To take away the app’s access for good, remove it on GitHub.", action: .openGitHubAccess), inHero: false, perform: perform)
            }
        }
    }

    @ViewBuilder private func problem(_ note: LiveLine, hasHero: Bool) -> some View {
        if hasHero { line(note, inHero: false, hasWayOut: false) } else { line(note, inHero: false).focused($focus, equals: .line) }
    }

    private func line(_ line: LiveLine, inHero: Bool, hasWayOut: Bool = true) -> some View {
        let other: LiveAction? = if !hasWayOut || gitHub.isAskingMac { nil }
            else if gitHub.isConnecting { .stopGitHub }
            else if gitHub.state == .needsAccess { .connectAgain }
            else { nil }
        return LiveLineView(line, inHero: inHero, other: other, isOff: line.action == .syncGitHub && !gitHub.canSync, perform: perform)
    }

    private func counts(_ lines: GitHubLines) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(lines.today ?? "").designType(.display).foregroundStyle(Color.token(.textPrimary, in: appearance))
            if let pace = lines.pace { Text(pace).designType(.body).foregroundStyle(Color.token(.textSecondary, in: appearance)).fixedSize(horizontal: false, vertical: true) }
        }
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func waiting(_ code: DeviceCode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Enter this code on GitHub.").designType(.headline).foregroundStyle(Color.token(.textPrimary, in: appearance)).accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(code.userCode).designType(.display).monospaced().textSelection(.enabled).speechSpellsOutCharacters()
                    .foregroundStyle(Color.token(.textPrimary, in: appearance))
                Spacer(minLength: 0)
                Group {
                    if gitHub.isCodeCopied { Text("Copied") }
                    Text(timerInterval: min(.now, code.expiresAt)...code.expiresAt, countsDown: true).monospacedDigit().accessibilityLabel("Time left for this code")
                }
                .designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
            }
            HStack(spacing: 8) {
                Button("Open github.com") { openURL(DeviceCode.page) }.crystalButton(.primary)
                Button("Copy code") { gitHub.copyCode() }.crystalButton(.secondary)
                Button("Stop") { gitHub.cancel() }.crystalButton(.secondary).keyboardShortcut(.cancelAction)
            }
            .focused($focus, equals: .open)   // All three go away together.
            Text("Only use a code shown here. Never enter a code that someone sent you.").designType(.callout)
                .foregroundStyle(Color.token(.textSecondary, in: appearance)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func perform(_ action: LiveAction) {
        switch action {
        case .connectGitHub, .reconnectGitHub, .connectAgain: gitHub.connect()
        case .allowGitHub: Task { await gitHub.allowAccess() }
        case .syncGitHub: Task { await gitHub.sync() }
        case .stopGitHub: gitHub.cancel()
        case .openGitHubAccess: openURL(gitHub.accessPage)
        default: break
        }
    }

    // MARK: The year

    private func year(_ activity: GitHubActivity) -> some View {
        let year = GitHubYear(activity, on: model.today, firstWeekday: firstWeekday)
        return VStack(alignment: .leading, spacing: 8) {
            ActivityGrid(weeks: year.weeks, today: model.today, alignment: .topLeading, tint: Color.token(.brandBlue, in: appearance))
                .aspectRatio(Double(year.weeks.count) / 7, contentMode: .fit)
            Text(year.words()).designType(.caption).foregroundStyle(Color.token(.textSecondary, in: appearance))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onPage(over: model.hasPictureBehindPages)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(year.words())
    }

    // MARK: The rows

    @ViewBuilder private func rows(week: String?) -> some View {
        let isConnected = gitHub.state == .connected, hasCounts = gitHub.activity != nil
        if isConnected || hasCounts { account(isConnected: isConnected).arrives(2) }
        if hasCounts {
            let isCommits = targets.goal.measure == .commits
            SettingRow("Count", note: isCommits ? "Public commits only. GitHub does not say how much of your private work is commits."
                                                : gitHub.includesPrivate ? "Commits, pull requests, issues, reviews and private totals." : "Commits, pull requests, issues and reviews.") {
                CrystalSegmented("Count", selection: $targets.goal.measure, options: [(.commits, "Commits"), (.contributions, "All contributions")]).fixedSize()
                    .focused($focus, equals: .count)
            }
            .arrives(3)
            let unit = isCommits ? "commits" : "contributions", one = isCommits ? "commit" : "contribution"
            SettingRow("Daily target") { CrystalStepper("Daily target", value: $targets.goal.daily, range: GitHubGoal.dailyRange, unit: unit, one: one, repeats: true) }.arrives(4)
            SettingRow("Weekly target", note: week.map { "\($0)." }) { CrystalStepper("Weekly target", value: $targets.goal.weekly, range: GitHubGoal.weeklyRange, unit: unit, one: one, repeats: true) }.arrives(5)
        }
        if isConnected { privateTotals.arrives(6) }
        if isConnected || gitHub.state == .needsAccess || gitHub.state == .needsReconnect {
            SettingRow("Connection", note: isConnected ? "GitHub can take up to 24 hours to count a commit. The app checks every half hour." : nil, isSpoken: true) {
                Button("Disconnect GitHub") { model.ask(.disconnectGitHub, from: .disconnect) }.crystalButton(.secondary, small: true).takesFocusBack(model, as: .disconnect)
            }
            .arrives(7)
        }
    }

    private func account(isConnected: Bool) -> some View {
        SettingRow("Account", note: GitHubLines.updated(gitHub.activity?.syncedAt, isSyncing: gitHub.isSyncing, at: .now)) {
            if let login = gitHub.activity?.login {
                Text(login).designType(.body).foregroundStyle(Color.token(.textSecondary, in: appearance)).lineLimit(1).truncationMode(.middle).help(login)
                    .accessibilityLabel("Account, \(login)")
            }
            if isConnected {
                Button("Update now") { perform(.syncGitHub) }.crystalButton(.secondary, small: true).fixedSize()
                    .disabled(gitHub.isSyncing || !gitHub.canSync).help("At most once a minute")
            }
        }
    }

    @ViewBuilder private var privateTotals: some View {
        if gitHub.includesPrivate {
            ValueRow("Private totals", value: "Included", help: "To stop, disconnect and remove the app’s access on GitHub.")
        } else {
            SettingRow("Private totals") {
                Button("Include") { model.ask(.privateTotals, from: .privateTotals) }.crystalButton(.secondary, small: true).disabled(gitHub.isConnecting)
                    .takesFocusBack(model, as: .privateTotals).focused($focus, equals: .include).accessibilityLabel("Include private totals")
            }
        }
    }

    // MARK: The keyboard

    private var phase: Phase {
        if gitHub.isAskingMac { return .askingMac }
        switch gitHub.state {
        case .waiting: return .waiting
        case _ where gitHub.isConnecting: return .connecting
        case .off: return .off
        case .needsAccess, .needsReconnect: return .stuck
        case .connected: return gitHub.isSyncing ? .syncing : .connected
        }
    }

    /// A step of the sign-in takes the control away that was pressed. The keyboard goes on to the one that is next.
    private func handOver(from old: Phase, to new: Phase) {
        if new == .connecting || new == .waiting { wasDisconnected = false }
        if new == .off, old == .connected || old == .syncing || old == .stuck { wasDisconnected = true }
        // These two are answers to a question over the page, which had the keyboard until now.
        let isAnswer = (new == .off && model.focusReturn == .disconnect) || (new == .connecting && model.focusReturn == .privateTotals)
        // A sync in the background takes nothing away from these.
        let stays = (new == .syncing || new == .connected) && (focus == .count || focus == .include)
        if (focus != nil && !stays) || isAnswer { owesFocus = true }
        guard owesFocus else { return }
        let next: Stop? = switch new {
        case .askingMac, .syncing: nil
        case .off, .stuck, .connecting: .line
        case .waiting: .open
        case .connected: gitHub.activity != nil ? .count : gitHub.canSync ? .line : .include
        }
        guard let next else { return }
        owesFocus = false
        Task { focus = next }
    }
}
