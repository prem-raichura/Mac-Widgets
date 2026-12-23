import AppKit
import MACWidgetsCore
import Observation
import SwiftUI
import WidgetKit

/// The connected GitHub account. Signs in, keeps the sign-in valid and saves the counts for the widgets.
/// Sends nothing until the person connects, and nothing again after disconnecting.
@MainActor @Observable
final class GitHubAccount {
    enum State: Equatable {
        case off
        case waiting(DeviceCode)
        case connected
        /// The app was updated, and macOS protects the saved sign-in from the new build until the person allows it.
        case needsAccess
        case needsReconnect
    }

    private enum Connection { case off, connected, needsAccess, needsReconnect }

    private var connection = Connection.off
    private var code: DeviceCode?
    private(set) var activity: GitHubActivity?
    /// What went wrong with the last counts, in words. Nothing in the background shows an alert.
    private(set) var problem: String?
    /// What went wrong when the person last connected, allowed access or disconnected.
    private(set) var signInProblem: String?
    /// While macOS shows its question about the saved sign-in.
    private(set) var isAskingMac = false
    /// The code on the screen is in the clipboard.
    private(set) var isCodeCopied = false
    private(set) var attempt: Task<Void, Never>?
    private var running: Task<Void, Never>?
    private var token: GitHubToken?
    private var lastSync: Date?
    private var waitUntil: Date?

    @ObservationIgnored private var lastReload: Date?
    @ObservationIgnored private var isOffline = false
    /// False while the Keychain does not hold the current token.
    @ObservationIgnored private var isSaved = true
    @ObservationIgnored private let client: GitHubClient
    @ObservationIgnored private let vault: any TokenVault
    @ObservationIgnored private let store: Store
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let sleep: (Int) async throws -> Void
    @ObservationIgnored private let reloadWidgets: () -> Void
    @ObservationIgnored private let copy: (String) -> Bool
    @ObservationIgnored private let announce: (String) -> Void

    init(
        client: GitHubClient = GitHubClient(clientID: GitHubClient.appID), vault: any TokenVault = KeychainVault(),
        store: Store = Store(), now: @escaping () -> Date = { .now },
        sleep: @escaping (Int) async throws -> Void = { try await Task.sleep(for: .seconds($0)) },
        reloadWidgets: @escaping () -> Void = {
            for kind in StudioKind.allCases where kind.usesGitHub { WidgetCenter.shared.reloadTimelines(ofKind: kind.rawValue) }
        },
        copy: @escaping (String) -> Bool = {
            NSPasteboard.general.clearContents()
            return NSPasteboard.general.setString($0, forType: .string)
        },
        announce: @escaping (String) -> Void = { AccessibilityNotification.Announcement($0).post() }
    ) {
        self.client = client
        self.vault = vault
        self.store = store
        self.now = now
        self.sleep = sleep
        self.reloadWidgets = reloadWidgets
        self.copy = copy
        self.announce = announce
    }

    var state: State {
        if let code { return .waiting(code) }
        return switch connection {
        case .off: .off
        case .connected: .connected
        case .needsAccess: .needsAccess
        case .needsReconnect: .needsReconnect
        }
    }

    /// False in a copy of the project that has no ID of its own yet.
    var isAvailable: Bool { !client.clientID.isEmpty }
    var isConnecting: Bool { attempt != nil }
    var isSyncing: Bool { running != nil }
    /// Also known after the sign-in ended, so that connecting again asks for the same.
    var includesPrivate: Bool { token.map(Self.allowsPrivate) ?? activity?.includesPrivate ?? false }
    private static func allowsPrivate(_ token: GitHubToken) -> Bool { token.scope.contains("read:user") }
    /// GitHub's page for this app, where a person can take its access away for good.
    var accessPage: URL { URL(string: "https://github.com/settings/connections/applications/\(client.clientID)")! }

    /// At most one question a minute, and none while GitHub asks to wait.
    var canSync: Bool {
        token != nil && now() >= (nextSync ?? .distantPast)
    }
    /// When GitHub may be asked again. Nil when nothing was asked yet.
    var nextSync: Date? { [waitUntil, lastSync?.addingTimeInterval(60)].compactMap { $0 }.max() }

    // MARK: Starting

    /// Reads what was saved. Never shows a window, and never contacts GitHub.
    func load() {
        activity = store.loadGitHub()
        do {
            token = try vault.read(asking: false)
            connection = token != nil ? .connected : activity != nil ? .needsReconnect : .off
        } catch {
            connection = .needsAccess
        }
        if connection == .needsAccess || connection == .needsReconnect { setNeedsReconnect(true) }
    }

    /// Syncs now, every half hour, when the Mac wakes up and when a new day begins.
    func start() {
        guard isAvailable else { return }
        load()
        Task { [weak self] in
            while !Task.isCancelled {
                await self?.sync()
                // A short wait after a failed try, since the network is often back within minutes.
                try? await Task.sleep(for: .seconds(self?.isOffline == true ? 300 : 1800))
            }
        }
        let wake = NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification)
        Task { [weak self] in
            for await _ in wake.map({ _ in }) {
                try? await Task.sleep(for: .seconds(10))   // The network needs a moment after waking up.
                await self?.sync()
            }
        }
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map({ _ in }) {
                await self?.beginDay()
            }
        }
    }

    /// Yesterday's counts say nothing about today, so the app's own minute of rest does not count. GitHub's does.
    func beginDay() async {
        lastSync = nil
        await sync()
    }

    // MARK: Connecting

    /// Shows a code and waits until it was entered on github.com. An existing connection stays until then.
    func connect(includePrivate: Bool = false) {
        let includePrivate = includePrivate || includesPrivate
        cancel()
        problem = nil
        signInProblem = nil
        attempt = Task {
            do {
                let token = try await signIn(includePrivate: includePrivate)
                try Task.checkCancellation()
                attempt = nil
                announce("GitHub is connected.")
                await use(token)
            } catch is CancellationError {
                // cancel() has already cleaned up, and another attempt may be running.
            } catch {
                guard !Task.isCancelled else { return }
                attempt = nil
                code = nil
                signInProblem = Self.signInText(for: error)
            }
        }
    }

    func copyCode() {
        if let code { isCodeCopied = copy(code.userCode) }
    }

    func cancel() {
        attempt?.cancel()
        attempt = nil
        code = nil
    }

    private func signIn(includePrivate: Bool) async throws -> GitHubToken {
        let code = try await client.requestCode(includePrivate: includePrivate)
        try Task.checkCancellation()
        self.code = code
        // Here and not in a view: the page and Widget Studio can be open at the same time.
        copyCode()
        if isCodeCopied { announce("The code for GitHub is copied.") }
        var interval = code.interval
        while true {
            try await sleep(interval)
            guard now() < code.expiresAt else { throw GitHubError.codeExpired }
            do {
                switch try await client.poll(code) {
                case .waiting: continue
                case .slowDown(let seconds): interval = seconds
                case .token(let token): return token
                }
            } catch GitHubError.offline, GitHubError.unavailable {
                continue   // The code stays valid through a short interruption.
            } catch GitHubError.limited(let date) {
                try await sleep(Int(max(0, date.timeIntervalSince(now())).rounded(.up)))
            }
        }
    }

    private func use(_ new: GitHubToken) async {
        stopSync()
        code = nil
        token = new
        connection = .connected
        lastSync = nil
        waitUntil = nil
        save(new)
        setNeedsReconnect(false)
        await sync()
    }

    /// Shows the macOS question about the saved sign-in. Called from a button only.
    func allowAccess() async {
        guard !isAskingMac else { return }
        signInProblem = nil
        isAskingMac = true
        let vault = vault
        let answer = await Task.detached { Result { try vault.read(asking: true) } }.value
        isAskingMac = false
        // The question can stay open for long. Whoever connected again or disconnected meanwhile has decided already.
        guard connection == .needsAccess else { return }
        switch answer {
        case .success(let saved?):
            cancel()   // Nobody needs a code any more.
            announce("GitHub is connected.")
            await use(saved)
        case .success(nil): connection = activity != nil ? .needsReconnect : .off
        case .failure: signInProblem = "macOS did not allow access. Try again and enter your Mac password, or reconnect GitHub."
        }
    }

    func disconnect() {
        cancel()
        stopSync()
        token = nil
        connection = .off
        activity = nil
        problem = nil
        signInProblem = nil
        do {
            try vault.delete()
        } catch {
            signInProblem = "The sign-in could not be removed. Open Keychain Access and delete “\(KeychainVault.service)”."
        }
        do {
            try store.deleteGitHub()
        } catch {
            // The sign-in matters more, so its words stay.
            signInProblem = signInProblem ?? "The saved counts could not be removed. Quit the app, open it again and disconnect GitHub once more."
        }
        reload()
    }

    // MARK: Syncing

    func sync() async {
        if let running { return await running.value }
        guard canSync else { return }
        let task = Task { await fetch() }
        running = task
        await task.value
        if running == task { running = nil }
    }

    /// A late answer of a stopped sync is thrown away.
    private func stopSync() {
        running?.cancel()
        running = nil
    }

    private func fetch() async {
        do {
            let fresh = try await freshActivity()
            try Task.checkCancellation()
            isOffline = false
            lastSync = now()
            if !isSaved, let token { save(token) }
            problem = isSaved ? nil : Self.notSaved
            signInProblem = nil   // The connection works, whatever was refused before.
            try accept(fresh)
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            isOffline = error as? GitHubError == .offline
            if !isOffline { lastSync = now() }
            if case GitHubError.limited(let date) = error { waitUntil = date }
            problem = text(for: error)
            if error as? GitHubError == .signInEnded { endSignIn() }
        }
    }

    private func freshActivity() async throws -> GitHubActivity {
        guard var current = token else { throw CancellationError() }
        var renewed = false
        if let expiry = current.expiresAt, now() >= expiry.addingTimeInterval(-300) {
            current = try await renew(current)
            renewed = true
        }
        do {
            return try await client.activity(token: current.access, today: Day(now()))
        } catch GitHubError.signInEnded where !renewed && current.refresh != nil {
            current = try await renew(current)
            return try await client.activity(token: current.access, today: Day(now()))
        }
    }

    /// Saves the new pair before anything else happens, because the old one has already stopped working.
    private func renew(_ old: GitHubToken) async throws -> GitHubToken {
        guard let refresh = old.refresh else { throw GitHubError.signInEnded }
        let new = try await client.renew(refresh)
        try Task.checkCancellation()
        token = new
        save(new)
        return new
    }

    private func save(_ token: GitHubToken) {
        isSaved = (try? vault.write(token)) != nil
        if !isSaved { problem = Self.notSaved }
    }

    /// The app only shows counts that were saved, so it never differs from the widgets.
    private func accept(_ new: GitHubActivity) throws {
        var fresh = new
        fresh.includesPrivate = includesPrivate
        try store.saveGitHub(fresh)
        let old = activity
        activity = fresh
        let changed = old?.login != fresh.login || old?.days != fresh.days
        let shownAsOld = old.map { $0.needsReconnect || $0.isStale(at: now()) } ?? true
        let reloadIsOld = lastReload.map { now().timeIntervalSince($0) >= 3 * 3600 } ?? true
        if changed || shownAsOld || reloadIsOld { reload() }
    }

    private func endSignIn() {
        token = nil
        connection = .needsReconnect
        try? vault.delete()   // It no longer works, so leaving it behind does no harm.
        setNeedsReconnect(true)
    }

    /// Keeps the counts and lets the widgets ask for the connection, or stop asking.
    private func setNeedsReconnect(_ needed: Bool) {
        guard var counts = activity, counts.needsReconnect != needed else { return }
        counts.needsReconnect = needed
        do {
            try store.saveGitHub(counts)
            activity = counts
            reload()
        } catch {
            problem = text(for: error)
        }
    }

    private func reload() {
        lastReload = now()
        reloadWidgets()
    }

    // MARK: Words

    private static let notSaved = "The sign-in could not be saved in the Keychain. You may need to reconnect GitHub after you quit the app."

    /// A sign-in is not repeated by itself, so its words say what to do.
    private static func signInText(for error: any Error) -> String {
        switch error as? GitHubError {
        case .offline: "No connection to GitHub. Try again when you are online."
        case .denied: "The request was declined on GitHub. Try again to get a new code."
        case .codeExpired: "The code was not used in time. Try again to get a new one."
        case .limited(let date): "GitHub asks you to wait until \(date.formatted(date: .omitted, time: .shortened))."
        case .unavailable: "GitHub has a problem at the moment. Try again later."
        case .signInEnded, .unexpected, nil: "GitHub did not answer as expected. Try again later."
        }
    }

    private func text(for error: any Error) -> String {
        switch error as? GitHubError {
        case .offline: activity == nil ? "No connection to GitHub." : "No connection to GitHub. The last counts stay until it is back."
        case .signInEnded: "Your GitHub sign-in has ended. Reconnect GitHub to keep counting."
        case .denied: "The request was declined on GitHub."
        case .codeExpired: "The code was not used in time. Try again to get a new one."
        case .limited(let date): "GitHub asks you to wait until \(date.formatted(date: .omitted, time: .shortened))."
        case .unavailable: "GitHub has a problem at the moment. The app tries again later."
        case .unexpected: "GitHub did not answer as expected. The app tries again later."
        case nil: "The counts could not be saved. Check that your disk has free space."
        }
    }
}

/// What the app tells about the connection to GitHub (D-035).
struct GitHubNews {
    private var told: GitHubAccount.State?
    private var isLost = false

    /// The notices that are settled, and what to say. Nil when nothing changed.
    mutating func next(_ state: GitHubAccount.State) -> (settled: [Notice.Action], notice: Notice?)? {
        guard state != told else { return nil }
        told = state
        switch state {
        case .needsAccess:
            isLost = true
            return ([.reconnect], Notice(text: "GitHub needs access again.", action: .github, stays: true))
        case .needsReconnect:
            isLost = true
            return ([.github], Notice(text: "Your GitHub sign-in has ended.", action: .reconnect, stays: true))
        case .connected:
            // Not at every start, and not after the first sign-in: only when it had been lost.
            defer { isLost = false }
            return ([.github, .reconnect], isLost ? Notice(text: "GitHub is connected again.") : nil)
        case .off:
            isLost = false
            return ([.github, .reconnect], nil)
        case .waiting:
            return ([.github, .reconnect], nil)
        }
    }
}
