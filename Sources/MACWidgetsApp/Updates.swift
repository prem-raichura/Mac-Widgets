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
        if model.data.announcedVersion != newest.description {
            model.update { $0.announcedVersion = newest.description }
            announce(newest)
        }
        return .available(newest)
    }
}

/// The notification of macOS. It asks for permission only now, when there is something to tell.
enum UpdateNotice {
    static func post(_ version: AppVersion) async {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert])) == true else { return }
        let content = UNMutableNotificationContent()
        content.title = "MAC Widgets \(version) is available"
        content.body = "Click to see what is new and how to update."
        try? await center.add(UNNotificationRequest(identifier: "update-\(version)", content: content, trigger: nil))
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
