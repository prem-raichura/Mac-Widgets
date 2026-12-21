import Foundation
import MACWidgetsCards
import MACWidgetsCore
import Observation
import SwiftUI

/// Follows the file that the app writes. The screen saver runs in a process of its own and may only read it.
@MainActor @Observable
public final class SaverModel {
    public private(set) var data = AppData()
    @ObservationIgnored private let store: Store
    @ObservationIgnored private var stamp: Date?

    public init(store: Store = Store()) { self.store = store }

    /// Cheap enough for once a second, because it reads nothing until the file has changed.
    public func refresh() {
        let changed = try? FileManager.default.attributesOfItem(atPath: store.fileURL.path)[.modificationDate] as? Date
        // Unreadable: the last picture stays, and the next second brings another try.
        guard let changed, changed != stamp, let new = try? store.load() else { return }
        stamp = changed
        data = new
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
