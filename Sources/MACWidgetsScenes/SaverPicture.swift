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

    /// While the Mac is locked, the app lets the snow fall in front of everything.
    public static func snowFalls(_ settings: LockScreenSettings, _ rules: MotionRules) -> Bool {
        settings.hasSnow && !(settings.isOn && rules.isLocked)
    }
}

/// The same picture as on the lock screen. The app shows the widgets in front of it while the Mac is locked.
public struct SaverPicture: View {
    private let data: AppData
    private let rules: MotionRules

    public init(data: AppData, rules: MotionRules) {
        self.data = data
        self.rules = rules
    }

    public var body: some View {
        let vibe = data.studio.vibe, rests = rules.forLockScreen.allowing(battery: vibe.movesOnBattery).isPaused
        let falls = SaverModel.snowFalls(data.lockScreen, rules)
        TimelineView(.everyMinute) { time in
            ZStack {
                ThemeArt(.snow, scene: data.lockScreen.scene, day: Day(time.date), showsFlakes: falls && rests)
                SceneView(theme: .snow, intensity: vibe.intensity, isPaused: rests || !falls)
            }
        }
        .background(.black)
        .clipped()
    }
}
