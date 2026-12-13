import CoreGraphics
import Foundation
import MACWidgetsCards
import MACWidgetsCore
import Observation

public struct LockScreenContent {
    public var data: AppData?
    public var github: GitHubActivity?
    public var song: Song?
    public var cover: CGImage?
    public var photos: [UUID: CGImage] = [:]

    public init(data: AppData? = nil, github: GitHubActivity? = nil, song: Song? = nil, cover: CGImage? = nil,
                photos: [UUID: CGImage] = [:]) {
        self.data = data
        self.github = github
        self.song = song
        self.cover = cover
        self.photos = photos
    }
}

/// Follows the files that the app writes. The screen saver runs in a process of its own and may only read them.
@MainActor @Observable
public final class LockScreenModel {
    public private(set) var content = LockScreenContent()
    @ObservationIgnored private let store: Store
    @ObservationIgnored private var stamps: [Date?]?

    public init(store: Store = Store()) { self.store = store }

    /// Cheap enough for once a second, because it reads nothing until a file has changed.
    public func refresh() {
        let files = [store.fileURL, store.gitHubURL, store.songURL]
        let now = files.map { try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }
        guard now != stamps else { return }
        // Unreadable: the last state is better than an empty screen, and the next second brings another try.
        guard let data = try? store.load() else { return }
        stamps = now
        let widgets = data.lockScreen.widgets
        let song = widgets.contains(.song) && data.showsSongs ? store.loadSong() : nil
        let looks = widgets.map { data.studio.look($0) }.filter { $0.background == .photo }
        let photos = looks.compactMap(\.photo).compactMap { id in store.photo(id).map { (id, $0) } }
        content = LockScreenContent(data: data, github: widgets.contains(where: \.isGitHub) ? store.loadGitHub() : nil, song: song,
                                    cover: store.cover(song), photos: Dictionary(photos) { first, _ in first })
    }
}
