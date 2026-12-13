import AppKit
import MACWidgetsCore
import Observation
import SwiftUI
import UserNotifications

/// How this copy of the app got here, because each way has its own command for an update.
enum InstallMethod: Equatable {
    case homebrew, git

    init(homebrewFolders: [String] = ["/opt/homebrew/opt/mac-widgets", "/usr/local/opt/mac-widgets"]) {
        self = homebrewFolders.contains(where: FileManager.default.fileExists) ? .homebrew : .git
    }

    var command: String {
        switch self {
        case .homebrew: "brew update && brew upgrade mac-widgets && mac-widgets"
        case .git: "git pull && ./scripts/build.sh"
        }
    }

    var place: String {
        switch self {
        case .homebrew: "Paste it into Terminal."
        case .git: "Paste it into Terminal, in your Mac-Widgets folder."
        }
    }
}

/// Asks GitHub once a day which version is the newest. Sends nothing about the person or their Mac.
@MainActor @Observable
final class Updates {
    enum Outcome: Equatable { case current, available(AppVersion), failed }

    private(set) var available: AppVersion?
    private var hidden: AppVersion?
    /// Also kept here, in case it cannot be saved.
    @ObservationIgnored private var announced: AppVersion?

    let current: AppVersion
    @ObservationIgnored let model: AppModel
    @ObservationIgnored private let transport: GitHubClient.Transport
    @ObservationIgnored private let announce: (AppVersion) -> Void

    init(model: AppModel, current: AppVersion = Updates.installed, transport: @escaping GitHubClient.Transport = GitHubClient.live,
         announce: @escaping (AppVersion) -> Void = { version in Task { await UpdateNotice.post(version) } }) {
        self.model = model
        self.current = current
        self.transport = transport
        self.announce = announce
    }

    /// For trying it out, the app can be started with `--args -pretendVersion 1.0.0`.
    static var installed: AppVersion {
        let pretended = UserDefaults.standard.string(forKey: "pretendVersion").flatMap(AppVersion.init)
        let real = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String).flatMap(AppVersion.init)
        return pretended ?? real ?? AppVersion("0.0.0")!
    }

    var isBannerShown: Bool { available != nil && available != hidden }
    func hideBanner() { hidden = available }
    func showBanner() { hidden = nil }

    /// Built here and never taken from an answer, so that it cannot lead anywhere else.
    var page: URL? { available.flatMap { URL(string: "https://github.com/prem-raichura/Mac-Widgets/releases/tag/v\($0)") } }

    /// Takes effect at once: off removes the line, and on looks for a new version now.
    @discardableResult
    func setChecking(_ on: Bool) -> Task<Void, Never>? {
        guard model.update({ $0.checksForUpdates = on }) else { return nil }
        guard on else {
            available = nil
            return nil
        }
        return Task { await check() }
    }

    func turnOffNotifications() { model.update { $0.notifiesAboutUpdates = false } }

    func start() {
        Task { [weak self] in
            while !Task.isCancelled {
                let worked = await self?.checkIfAllowed() ?? true
                try? await Task.sleep(for: .seconds(worked ? 24 * 3600 : 3600))
            }
        }
    }

    /// False when it should be tried again soon.
    @discardableResult
    func checkIfAllowed() async -> Bool {
        guard model.data.checksForUpdates else { return true }
        return await check() != .failed
    }

    @discardableResult
    func check() async -> Outcome {
        struct Release: Decodable {
            let tag_name: String
            let prerelease: Bool?
            let draft: Bool?
        }
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/prem-raichura/Mac-Widgets/releases/latest")!)
        request.httpMethod = "GET"
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("MAC-Widgets", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await transport(request), response.statusCode == 200,
              let release = try? JSONDecoder().decode(Release.self, from: data), release.prerelease != true, release.draft != true,
              let newest = AppVersion(release.tag_name) else { return .failed }
        guard newest > current else {
            available = nil
            return .current
        }
        available = newest
        if announced != newest, model.data.announcedVersion != newest.description {
            announced = newest
            model.update(quietly: true) { $0.announcedVersion = newest.description }
            if model.data.notifiesAboutUpdates { announce(newest) }
        }
        return .available(newest)
    }
}

/// The notification of macOS. It asks for permission only now, when there is something to tell.
enum UpdateNotice {
    static let turnOff = "turn-off"
    private static let category = "update"
    static let settings = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!

    /// macOS shows its question only once. After a "No", only System Settings can change it.
    static func isAllowed() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) == true
    }

    static func post(_ version: AppVersion) async {
        guard await isAllowed() else { return }
        let center = UNUserNotificationCenter.current()
        let button = UNNotificationAction(identifier: turnOff, title: "Turn Off Notifications")
        center.setNotificationCategories([UNNotificationCategory(identifier: category, actions: [button], intentIdentifiers: [])])
        let content = UNMutableNotificationContent()
        content.title = "MAC Widgets \(version) is available"
        content.body = "Click to see what is new and how to update."
        content.categoryIdentifier = category
        try? await center.add(UNNotificationRequest(identifier: "update-\(version)", content: content, trigger: nil))
    }
}

/// Both ways of hearing about a new version. The notification can be off while the app still shows its line.
struct UpdateSwitches: View {
    let updates: Updates
    private var model: AppModel { updates.model }
    @Environment(\.openURL) private var openURL
    @State private var isBlocked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(get: { model.data.checksForUpdates }, set: { updates.setChecking($0) })) {
                SwitchLabel("Tell me about updates", symbol: "arrow.down.circle")
            }
            if model.data.checksForUpdates {
                Toggle(isOn: Binding(get: { model.data.notifiesAboutUpdates }, set: changeNotifications)) {
                    SwitchLabel("With a notification", symbol: "bell")
                }
                .padding(.leading, 26)
                if isBlocked, model.data.notifiesAboutUpdates {
                    HStack {
                        Text("macOS blocks it.").font(.callout).foregroundStyle(.quiet)
                        Button("Open settings") { openURL(UpdateNotice.settings) }.controlSize(.small)
                    }
                    .padding(.leading, 26)
                }
            }
        }
    }

    private func changeNotifications(_ on: Bool) {
        guard model.update({ $0.notifiesAboutUpdates = on }), on else { return }
        Task { isBlocked = await !UpdateNotice.isAllowed() }
    }
}

/// One line with everything an update needs. Shown in the window and, shorter, in the menu bar panel.
struct UpdateBanner: View {
    let updates: Updates
    var isCompact = false
    @Environment(\.openURL) private var openURL
    @State private var copied = false

    var body: some View {
        if let version = updates.available {
            let method = InstallMethod()
            let layout = isCompact ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle.fill").foregroundStyle(.planner).accessibilityHidden(true)
                    Text(copied ? "Copied. \(method.place)" : "Version \(version.description) is available.")
                        .fontWeight(.medium).fixedSize(horizontal: false, vertical: true)
                }
                if !isCompact { Spacer(minLength: 0) }
                HStack(spacing: 8) {
                    Button("What’s new") { if let page = updates.page { openURL(page) } }
                    Button("Copy update command") {
                        NSPasteboard.general.clearContents()
                        copied = NSPasteboard.general.setString(method.command, forType: .string)
                    }
                    .help(method.command)
                    if !isCompact {
                        Button("Later", systemImage: "xmark") { updates.hideBanner() }.labelStyle(.iconOnly).buttonStyle(.plain)
                            .frame(width: 24, height: 24).contentShape(Rectangle()).help("Later")
                    }
                }
            }
            .font(.system(size: 13))
            .padding(.horizontal, isCompact ? 0 : 16).padding(.vertical, isCompact ? 0 : 8)
        }
    }
}
