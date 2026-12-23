import Foundation
import MACWidgetsCards
import MACWidgetsCore
import Observation
import SwiftUI

/// Follows the files that the app writes. The screen saver runs in a process of its own and may only read them.
@MainActor @Observable
public final class SaverModel {
    public private(set) var data = AppData()
    /// What the widgets show besides the person's own entries. Nil where there is nothing.
    private(set) var song: Song?
    private(set) var cover: CGImage?
    private(set) var weather: Weather?
    private(set) var gitHub: GitHubActivity?
    private(set) var photos: [UUID: CGImage] = [:]
    @ObservationIgnored private let store: Store
    @ObservationIgnored private var stamps: [URL: Date?] = [:]

    public init(store: Store = Store()) { self.store = store }

    /// Cheap enough for once a second, because it reads nothing until a file has changed.
    public func refresh() {
        refreshData()
        guard data.lockScreen.isOn else { return }
        let kinds = data.lockScreen.widgets
        if kinds.contains(.song), hasChanged(store.songURL) {
            let new = store.loadSong()
            if new?.cover != song?.cover || cover == nil { cover = store.cover(new) }
            song = new
        }
        if kinds.contains(where: \.usesWeather), hasChanged(store.weatherURL) { weather = store.loadWeather() }
        if kinds.contains(where: \.usesGitHub), hasChanged(store.gitHubURL) { gitHub = store.loadGitHub() }
    }

    private func refreshData() {
        let changed = modified(store.fileURL)
        // Unreadable: the last picture stays, and the next second brings another try.
        guard let changed, stamps[store.fileURL] != changed, let new = try? store.load() else { return }
        stamps[store.fileURL] = changed
        data = new
        let wanted = Set(new.lockScreen.widgets.compactMap { new.studio.look($0).photo })
        photos = photos.filter { wanted.contains($0.key) }
        for id in wanted where photos[id] == nil { photos[id] = store.photo(id) }
    }

    private func modified(_ file: URL) -> Date? {
        try? FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date
    }

    /// True once for each change. A file that went away is a change too: the song ended, or GitHub was disconnected.
    private func hasChanged(_ file: URL) -> Bool {
        let now = modified(file)
        guard stamps[file] != .some(now) else { return false }
        stamps[file] = .some(now)
        return true
    }
}

/// The picture of the lock screen. While the Mac is locked, the app shows the widgets in front of it and lets its own snow rest.
public struct SaverPicture: View {
    private let data: AppData
    private let rules: MotionRules

    public init(data: AppData, rules: MotionRules) {
        self.data = data
        self.rules = rules
    }

    struct Scene {
        let theme: VibeTheme
        let sky: SnowScene
        let moves: Bool
    }

    func scene(on day: Day) -> Scene {
        let vibe = data.studio.vibe
        if vibe.shows(.saver, on: day) {
            return Scene(theme: vibe.theme(on: day), sky: vibe.scene, moves: true)
        }
        return Scene(theme: .snow, sky: data.lockScreen.scene, moves: data.lockScreen.hasSnow)
    }

    public var body: some View {
        let vibe = data.studio.vibe, rests = rules.forLockScreen.allowing(battery: vibe.movesOnBattery).isPaused
        TimelineView(.everyMinute) { time in
            let day = Day(time.date)
            let choice = scene(on: day)
            ZStack {
                ThemeArt(choice.theme, scene: choice.sky, day: day, showsFlakes: choice.moves && rests)
                SceneView(theme: choice.theme, intensity: vibe.intensity, isPaused: rests || !choice.moves)
            }
        }
        .background(.black)
        .clipped()
    }
}
