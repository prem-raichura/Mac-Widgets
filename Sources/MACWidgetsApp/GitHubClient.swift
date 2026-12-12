import Foundation
import MACWidgetsCore

/// The code a person types on github.com to connect this Mac.
struct DeviceCode: Equatable, Sendable {
    static let page = URL(string: "https://github.com/login/device")!

    let userCode: String
    let deviceCode: String
    let expiresAt: Date
    /// The shortest time between two questions, in seconds.
    let interval: Int
}

enum GitHubError: Error, Equatable {
    case offline
    /// The token was removed, expired or already used. Only connecting again helps.
    case signInEnded
    case denied
    case codeExpired
    case limited(until: Date)
    /// GitHub has trouble of its own, which usually passes.
    case unavailable
    /// GitHub answered with something this app does not understand.
    case unexpected
}

/// The only code that contacts GitHub. It signs in with a device code, which needs no secret and no server.
struct GitHubClient: Sendable {
    /// Names this app to GitHub. It is public and not a secret. A copy of this project needs its own:
    /// GitHub > Settings > Developer settings > OAuth Apps, with the device flow switched on.
    static let appID = "Ov23liHj2bHSf64AodXT"

    typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    enum Poll: Equatable, Sendable {
        case waiting
        case slowDown(Int)
        case token(GitHubToken)
    }

    let clientID: String
    private let transport: Transport
    private let now: @Sendable () -> Date

    init(clientID: String, transport: @escaping Transport = GitHubClient.live, now: @escaping @Sendable () -> Date = { .now }) {
        self.clientID = clientID
        self.transport = transport
        self.now = now
    }

    // MARK: Signing in

    /// Asks for no access to repositories. `offline_access` only makes the sign-in renewable.
    func requestCode(includePrivate: Bool) async throws -> DeviceCode {
        let answer = try await ask("login/device/code", [
            "client_id": clientID, "scope": includePrivate ? "read:user offline_access" : "offline_access",
        ])
        guard let userCode = answer.userCode, let deviceCode = answer.deviceCode else { throw GitHubError.unexpected }
        return DeviceCode(userCode: userCode, deviceCode: deviceCode,
                          expiresAt: now().addingTimeInterval(answer.expiresIn ?? 900), interval: max(1, answer.interval ?? 5))
    }

    func poll(_ code: DeviceCode) async throws -> Poll {
        let answer = try await ask("login/oauth/access_token", [
            "client_id": clientID, "device_code": code.deviceCode,
            "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
        ])
        switch answer.error {
        case nil: return .token(try token(from: answer))
        case "authorization_pending": return .waiting
        case "slow_down": return .slowDown(answer.interval ?? code.interval + 5)
        case "expired_token": throw GitHubError.codeExpired
        case "access_denied": throw GitHubError.denied
        default: throw GitHubError.unexpected
        }
    }

    /// The old pair stops working as soon as GitHub answers, so the new one has to be saved first of all.
    func renew(_ refresh: String) async throws -> GitHubToken {
        let answer = try await ask("login/oauth/access_token", [
            "client_id": clientID, "grant_type": "refresh_token", "refresh_token": refresh,
        ])
        switch answer.error {
        case nil: return try token(from: answer)
        case "bad_refresh_token": throw GitHubError.signInEnded
        default: throw GitHubError.unexpected
        }
    }

    private struct SignInAnswer: Decodable {
        var error: String?
        var userCode: String?
        var deviceCode: String?
        var interval: Int?
        var expiresIn: Double?
        var accessToken: String?
        var refreshToken: String?
        var scope: String?
    }

    private func token(from answer: SignInAnswer) throws -> GitHubToken {
        guard let access = answer.accessToken, !access.isEmpty else { throw GitHubError.unexpected }
        return GitHubToken(access: access, refresh: answer.refreshToken,
                           expiresAt: answer.expiresIn.map(now().addingTimeInterval), scope: answer.scope ?? "")
    }

    private func ask(_ path: String, _ fields: [String: String]) async throws -> SignInAnswer {
        var request = URLRequest(url: URL(string: "https://github.com/\(path)")!)
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        request.httpBody = Data(fields.map { "\($0)=\($1.addingPercentEncoding(withAllowedCharacters: plain)!)" }
            .sorted().joined(separator: "&").utf8)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let (data, _) = try await send(request)
        guard let answer = try? decoder.decode(SignInAnswer.self, from: data) else { throw GitHubError.unavailable }
        return answer
    }

    // MARK: Reading the counts

    /// Days are sent as UTC. GitHub cuts its days in an unclear way when a time zone is added.
    func activity(token: String, today: Day) async throws -> GitHubActivity {
        var request = URLRequest(url: URL(string: "https://api.github.com/graphql")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Query(query: Self.query, variables: [
            "yearFrom": "\(today.adding(-363))T00:00:00Z", "recentFrom": "\(today.adding(-13))T00:00:00Z",
            "to": "\(today)T23:59:59Z",
        ]))
        let (data, response) = try await send(request)
        guard let answer = try? JSONDecoder().decode(ActivityAnswer.self, from: data) else { throw GitHubError.unexpected }
        if answer.errors?.contains(where: { $0.type == "RATE_LIMITED" }) == true { throw limit(from: response) }
        // An organization may hide its part of the work. After any other error, days could be missing.
        guard answer.errors?.allSatisfy({ $0.type == "FORBIDDEN" }) ?? true, let viewer = answer.data?.viewer else {
            throw GitHubError.unexpected
        }

        var commits: [Day: Int] = [:]
        for node in viewer.recent.commitContributionsByRepository.compactMap(\.self).flatMap(\.contributions.nodes) {
            guard let day = Day(String(node.occurredAt.prefix(10))) else { throw GitHubError.unexpected }
            commits[day, default: 0] += node.commitCount
        }
        let days = viewer.year.contributionCalendar.weeks.flatMap(\.contributionDays).map { day in
            GitHubActivity.DayCount(day: day.date, contributions: day.contributionCount,
                                    level: Self.levels[day.contributionLevel] ?? min(1, day.contributionCount),
                                    commits: commits[day.date] ?? 0)
        }
        return GitHubActivity(login: viewer.login, days: days.sorted { $0.day < $1.day }, syncedAt: now())
    }

    private static let levels = [
        "NONE": 0, "FIRST_QUARTILE": 1, "SECOND_QUARTILE": 2, "THIRD_QUARTILE": 3, "FOURTH_QUARTILE": 4,
    ]

    /// Asks for counts only, never for the names of repositories.
    private static let query = """
        query($yearFrom: DateTime!, $recentFrom: DateTime!, $to: DateTime!) {
          viewer {
            login
            year: contributionsCollection(from: $yearFrom, to: $to) {
              contributionCalendar { weeks { contributionDays { date contributionCount contributionLevel } } }
            }
            recent: contributionsCollection(from: $recentFrom, to: $to) {
              commitContributionsByRepository(maxRepositories: 100) {
                contributions(first: 14) { nodes { occurredAt commitCount } }
              }
            }
          }
        }
        """

    private struct Query: Encodable {
        let query: String
        let variables: [String: String]
    }

    private struct ActivityAnswer: Decodable {
        struct Content: Decodable { let viewer: Viewer? }
        struct Failure: Decodable { let type: String? }
        struct Viewer: Decodable {
            let login: String
            let year: Year
            let recent: Recent
        }
        struct Year: Decodable {
            struct Calendar: Decodable { let weeks: [Week] }
            struct Week: Decodable { let contributionDays: [CalendarDay] }
            struct CalendarDay: Decodable { let date: Day; let contributionCount: Int; let contributionLevel: String }
            let contributionCalendar: Calendar
        }
        struct Recent: Decodable {
            struct Repository: Decodable { let contributions: Contributions }
            struct Contributions: Decodable { let nodes: [Node] }
            struct Node: Decodable { let occurredAt: String; let commitCount: Int }
            let commitContributionsByRepository: [Repository?]
        }
        let data: Content?
        let errors: [Failure]?
    }

    // MARK: Sending

    private func send(_ original: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var request = original
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("MAC-Widgets", forHTTPHeaderField: "User-Agent")
        let (data, response): (Data, HTTPURLResponse)
        do {
            (data, response) = try await transport(request)
        } catch let error as URLError {
            if error.code == .cancelled { throw CancellationError() }
            throw GitHubError.offline
        }
        switch response.statusCode {
        case 200..<300: return (data, response)
        case 401: throw GitHubError.signInEnded
        case 403, 429: throw limit(from: response)
        case 500...: throw GitHubError.unavailable
        default: throw GitHubError.unexpected
        }
    }

    private func limit(from response: HTTPURLResponse) -> GitHubError {
        func number(_ name: String) -> Double? { response.value(forHTTPHeaderField: name).flatMap(Double.init) }
        if let seconds = number("retry-after") { return .limited(until: now().addingTimeInterval(seconds)) }
        if let reset = number("x-ratelimit-reset") { return .limited(until: Date(timeIntervalSince1970: reset)) }
        return .limited(until: now().addingTimeInterval(60))
    }

    /// Keeps nothing on disk and follows no redirects, so a token cannot end up at another address.
    static let live: Transport = { request in
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, response)
    }

    private static let session: URLSession = {
        let settings = URLSessionConfiguration.ephemeral
        settings.httpCookieStorage = nil
        settings.urlCache = nil
        settings.urlCredentialStorage = nil
        settings.timeoutIntervalForRequest = 20
        settings.timeoutIntervalForResource = 40
        return URLSession(configuration: settings, delegate: RefuseRedirects(), delegateQueue: nil)
    }()

    private final class RefuseRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? { nil }
    }
}
