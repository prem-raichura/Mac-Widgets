import AppKit
import MACWidgetsCore
import Observation
import Security
import WidgetKit

/// Says what is playing, one line of JSON at a time, and takes commands.
protocol MediaSource: Sendable {
    /// `end` is called when it stops by itself. Trying again is of no use when macOS refuses it.
    func start(line: @escaping @Sendable (Data) -> Void, end: @escaping @Sendable (_ canRetry: Bool) -> Void)
    func send(_ word: String)
    func stop()
}

/// Whether the app's folder on disk is still exactly the app that runs.
enum BundleSeal {
    static func runningAppIsIntact() -> Bool { appIsIntact(Bundle.main.bundleURL, runningMatchesItsFile: runningMatchesItsFile) }

    /// Changed code in the folder breaks its seal. Swapped and signed again as a whole, the folder agrees with itself
    /// again, but its program is no longer the one running, which macOS still trusts. Checked in this order, so that
    /// a change made during the first check shows in the second.
    static func appIsIntact(_ bundle: URL, runningMatchesItsFile: () -> Bool) -> Bool {
        isSealed(bundle) && runningMatchesItsFile()
    }

    /// Every file and every nested piece of code in `bundle` matches the seal of its program, for this Mac's slice.
    static func isSealed(_ bundle: URL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(bundle as CFURL, [], &code) == errSecSuccess, let code else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckNestedCode), nil) == errSecSuccess
    }

    /// The program on disk is still the one running. Its fingerprint cannot tell: macOS reads it from the file.
    static func runningMatchesItsFile() -> Bool {
        var me: SecCode?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me else { return false }
        return SecCodeCheckValidity(me, [], nil) == errSecSuccess
    }
}

/// Runs the bridge in Apple's perl. See MediaBridge.m for the reason.
final class MediaBridgeProcess: MediaSource, @unchecked Sendable {
    private static let program = """
        require DynaLoader;
        my $library = DynaLoader::dl_load_file($ARGV[0], 0) or exit 3;
        my $run = DynaLoader::dl_find_symbol($library, "media_bridge_run") or exit 4;
        DynaLoader::dl_install_xsub("main::run", $run);
        main::run();
        """

    private let lock = NSLock()
    private var process: Process?
    private var input: FileHandle?
    private var rest = Data()
    private let library: URL?
    private let trusted: @Sendable () -> Bool

    /// The bridge runs as part of the app, with what macOS allows the app. So it starts only while the app on disk
    /// is still exactly what was signed: never with a library that another program put in its place.
    init(library: URL? = Bundle.main.privateFrameworksURL?.appending(path: "MediaBridge.so"),
         trusted: @escaping @Sendable () -> Bool = BundleSeal.runningAppIsIntact) {
        self.library = library
        self.trusted = trusted
    }

    func start(line: @escaping @Sendable (Data) -> Void, end: @escaping @Sendable (Bool) -> Void) {
        stop()
        guard let library, FileManager.default.fileExists(atPath: library.path), trusted() else { return end(false) }
        // Writing to a bridge that has just ended must not end the app.
        signal(SIGPIPE, SIG_IGN)
        let new = Process(), output = Pipe(), commands = Pipe()
        new.executableURL = URL(filePath: "/usr/bin/perl")
        new.arguments = ["-e", Self.program, library.path]
        new.environment = ["PATH": "/usr/bin:/bin"]   // No settings from outside can change what perl loads.
        new.standardOutput = output
        new.standardInput = commands
        new.standardError = FileHandle.nullDevice
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return handle.readabilityHandler = nil }
            self?.split(data, from: new).forEach(line)
        }
        new.terminationHandler = { [weak self] ended in
            guard let self, self.forget(ended) else { return }
            end(![3, 4, 5].contains(ended.terminationStatus))
        }
        lock.withLock {
            process = new
            input = commands.fileHandleForWriting
            rest = Data()
        }
        do { try new.run() } catch {
            if forget(new) { end(false) }
        }
    }

    func send(_ word: String) {
        let handle = lock.withLock { input }
        try? handle?.write(contentsOf: Data((word + "\n").utf8))
    }

    func stop() {
        let old = lock.withLock { () -> (Process?, FileHandle?) in
            defer { process = nil; input = nil }
            return (process, input)
        }
        try? old.1?.close()   // The bridge ends by itself then.
    }

    /// True when it was still in use, so when nobody had stopped it.
    private func forget(_ ended: Process) -> Bool {
        lock.withLock {
            guard process === ended else { return false }
            process = nil
            input = nil
            return true
        }
    }

    private func split(_ data: Data, from source: Process) -> [Data] {
        lock.withLock {
            guard process === source else { return [] }
            rest.append(data)
            var lines: [Data] = []
            while let end = rest.firstIndex(of: 0x0A) {
                lines.append(rest[rest.startIndex..<end])
                rest = Data(rest[rest.index(after: end)...])
            }
            if rest.count > 16_000_000 { rest = Data() }
            return lines
        }
    }
}

/// Keeps the song of the moment for the widget. Nothing runs and nothing is saved while it is switched off,
/// and nothing about songs ever leaves the Mac.
@MainActor @Observable
final class SongWatcher {
    private struct Report: Decodable {
        var title: String?
        var artist: String?
        var album: String?
        var player: String?
        var duration: Double?
        var elapsed: Double?
        var measured: Double?
        var rate: Double?
        var playing: Bool?
        /// Names the picture. The picture itself comes only once.
        var cover: String?
        var picture: String?
    }

    private(set) var song: Song?
    /// True when this version of macOS does not let the app see what is playing.
    private(set) var isUnavailable = false
    /// True when the song's player has closed, or macOS has turned to another one. The song stays, but its buttons
    /// would press nothing, or something else.
    private(set) var isPlayerGone = false

    @ObservationIgnored let model: AppModel
    @ObservationIgnored private let store: Store
    @ObservationIgnored private let source: any MediaSource
    @ObservationIgnored private let settle: Duration
    /// A press made before the player is known is sent when it is, if not older than this.
    @ObservationIgnored private let waitingLimit: Duration
    @ObservationIgnored private let retry: Duration
    @ObservationIgnored private let playerName: @MainActor (String) -> String?
    @ObservationIgnored private let reloadWidgets: () -> Void

    /// Goes up with every start and stop. Anything from an earlier run is late and does not count.
    @ObservationIgnored private var run = 0
    @ObservationIgnored private var failures = 0
    /// macOS has let the app see what is playing since it was turned on.
    @ObservationIgnored private var hasSeen = false
    @ObservationIgnored private var picture: (name: String, data: String)?
    /// The name of the picture that the current song shows.
    @ObservationIgnored private var coverName = ""
    @ObservationIgnored private var unsettledSince: ContinuousClock.Instant?
    @ObservationIgnored private var settling: Task<Void, Never>?
    @ObservationIgnored private var waiting: (action: SongAction, since: ContinuousClock.Instant)?

    init(model: AppModel, store: Store = Store(), source: any MediaSource = MediaBridgeProcess(),
         settle: Duration = .milliseconds(450), retry: Duration = .seconds(3), waitingLimit: Duration = .seconds(10),
         playerName: @escaping @MainActor (String) -> String? = SongWatcher.appName,
         reloadWidgets: @escaping () -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: StudioKind.song.rawValue) }) {
        self.model = model
        self.store = store
        self.source = source
        self.settle = settle
        self.retry = retry
        self.waitingLimit = waitingLimit
        self.playerName = playerName
        self.reloadWidgets = reloadWidgets
    }

    func start() {
        if model.data.showsSongs { begin() } else { try? store.deleteSong() }
    }

    func setOn(_ on: Bool) {
        guard on != model.data.showsSongs, model.update({ $0.showsSongs = on }) else { return }
        if on {
            begin()
        } else {
            halt()
            clear()
        }
    }

    /// After macOS refused. The setting stays as it is.
    func tryAgain() {
        guard model.data.showsSongs else { return }
        halt()
        begin()
    }

    /// Before the app ends, so that the widget does not go on alone.
    func quit() {
        halt()
        guard var last = song, last.isPlaying else { return }
        last.position = last.position(at: .now)
        last.measured = .now
        last.isPlaying = false
        try? store.saveSong(last, cover: nil)
        reloadWidgets()
    }

    func perform(_ action: SongAction) {
        guard model.data.showsSongs, !isUnavailable else { return }
        // A click on the widget may have started the app just now. Then the player is not known yet.
        if song == nil { waiting = (action, .now) } else { source.send(action.rawValue) }
    }

    private func begin() {
        isUnavailable = false
        failures = 0
        hasSeen = false
        launch()
    }

    private func launch() {
        run += 1
        let current = run
        source.start(line: { [weak self] data in
            Task { @MainActor in self?.receive(data, in: current) }
        }, end: { [weak self] canRetry in
            Task { @MainActor in self?.ended(canRetry: canRetry, in: current) }
        })
    }

    private func halt() {
        run += 1
        settling?.cancel()
        source.stop()
        model.clearNotices(.music)
        unsettledSince = nil
        picture = nil
        waiting = nil
    }

    private func ended(canRetry: Bool, in current: Int) {
        guard current == run else { return }
        failures += 1
        guard canRetry, failures <= 3 else {
            isUnavailable = true
            settling?.cancel()
            // A refusal at the start is only on the page, where somebody has just turned it on.
            if hasSeen { model.say(Notice(text: "MAC Widgets cannot see what is playing.", action: .music, stays: true)) }
            return clear()
        }
        let pause = retry * failures
        Task {
            try? await Task.sleep(for: pause)
            if current == run { launch() }
        }
    }

    /// The song stops where it was and stays, also when that cannot be saved: its player has nothing more to say about it.
    private func rest(_ song: Song) {
        isPlayerGone = true
        guard song.isPlaying else { return }
        var kept = song
        kept.position = song.position(at: .now)
        kept.measured = .now
        kept.isPlaying = false
        self.song = kept
        try? store.saveSong(kept, cover: nil)
        reloadWidgets()
    }

    private func clear() {
        // After a restart, the widget may still show the song from before.
        let hadSong = song != nil || store.loadSong() != nil
        song = nil
        isPlayerGone = false
        coverName = ""
        waiting = nil
        try? store.deleteSong()
        if hadSong { reloadWidgets() }
    }

    /// Players report one change in several steps, so the last one counts after a short rest.
    private func receive(_ data: Data, in current: Int) {
        guard current == run, let report = try? JSONDecoder().decode(Report.self, from: data) else { return }
        if let name = report.cover, let data = report.picture { picture = (name, data) }
        // Some players report their position all the time, so the rest has an end.
        let since = unsettledSince ?? .now
        unsettledSince = since
        let pause = min(settle, max(.zero, settle * 3 - since.duration(to: .now)))
        settling?.cancel()
        settling = Task {
            try? await Task.sleep(for: pause)
            if !Task.isCancelled { accept(report) }
        }
    }

    private func accept(_ report: Report) {
        failures = 0
        hasSeen = true
        unsettledSince = nil
        // When its player closes, the song played last stays, paused. A song from before a restart goes.
        guard let title = report.title, !title.isEmpty else { return song.map(rest) ?? clear() }
        var new = Song(title: title, artist: report.artist, album: report.album, player: report.player.flatMap { playerName($0) },
                       isPlaying: report.playing ?? false, duration: report.duration.flatMap { $0 > 0 ? $0 : nil },
                       position: report.elapsed ?? 0, measured: report.measured.map(Date.init(timeIntervalSince1970:)) ?? .now)
        if let rate = report.rate, rate > 0 { new.rate = rate }
        // Closing a player can hand macOS's "Now Playing" to an old paused tab or app. That song did not play,
        // so the one played last stays. In the same player, a new paused song is a skip, and it counts.
        if let song, !new.isPlaying, new.player != song.player { return rest(song) }
        isPlayerGone = false
        var cover: Data?
        let name = report.cover ?? ""
        // The same picture goes on, for example on an album. Between two reports it may be missing for a moment.
        let keeps = name.isEmpty ? title == song?.title && new.artist == song?.artist : name == coverName
        if keeps {
            new.cover = song?.cover
            new.tint = song?.tint
        } else {
            coverName = name
            if let picture, picture.name == name, let ready = Data(base64Encoded: picture.data).flatMap(Cover.prepare) {
                new.cover = UUID()
                new.tint = ready.tint
                cover = ready.picture
            }
            picture = nil
        }
        if new.differs(from: song), (try? store.saveSong(new, cover: cover)) != nil {
            song = new
            reloadWidgets()
        }
        if let waiting, waiting.since.duration(to: .now) < waitingLimit { source.send(waiting.action.rawValue) }
        waiting = nil
    }

    private static func appName(_ identifier: String) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) else { return nil }
        let name = FileManager.default.displayName(atPath: url.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }
}
