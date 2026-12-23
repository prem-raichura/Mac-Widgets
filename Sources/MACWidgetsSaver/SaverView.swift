import MACWidgetsScenes
import ScreenSaver
import SwiftUI

/// What macOS creates for each display, and once more in a small size for System Settings.
@objc(MACWidgetsSaverView)
final class SaverView: ScreenSaverView {
    // Shared by all displays. They live as long as the process.
    private static let model = SaverModel()
    private static let motion: MotionWatcher = {
        let motion = MotionWatcher()
        motion.start()
        return motion
    }()
    private static let run: SaverRun = {
        let run = SaverRun()
        run.follow()
        return run
    }()

    private struct Screen: View {
        let model: SaverModel
        let motion: MotionWatcher
        var body: some View {
            ZStack {
                SaverPicture(data: model.data, rules: motion.rules)
                SaverWidgets(model: model, isLocked: motion.rules.isLocked)
                if model.data.pet.sleepsOnSaver { SleepingNimbus().allowsHitTesting(false) }
            }
        }
    }

    private var screen: NSView?
    private var timer: Timer?
    private var isJoined = false

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 60   // SwiftUI and Core Animation do the drawing.
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    override var hasConfigureSheet: Bool { false }

    // macOS does not always call startAnimation, so being in a window counts too.
    override func startAnimation() {
        super.startAnimation()
        begin()
    }

    override func stopAnimation() {
        super.stopAnimation()
        finish()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { finish() } else { begin() }
    }

    private func begin() {
        // System Settings must go on after its preview. macOS 26 does not always say that it is one.
        let isRun = !isPreview && bounds.width > 480
        for step in SaverStart.needs(hasScreen: screen != nil, hasTimer: timer != nil, isJoined: isJoined || !isRun) {
            switch step {
            case .screen:
                Self.model.refresh()
                let view = NSHostingView(rootView: Screen(model: Self.model, motion: Self.motion))
                view.safeAreaRegions = []
                view.frame = bounds
                view.autoresizingMask = [.width, .height]
                addSubview(view)
                screen = view
            case .timer:
                Self.model.refresh()
                timer = .scheduledTimer(withTimeInterval: 1, repeats: true) { _ in MainActor.assumeIsolated { Self.model.refresh() } }
            case .join:
                isJoined = true
                // The picture stays while macOS fades it out. The process ends a second later.
                Self.run.join(self) { [weak self] in
                    self?.timer?.invalidate()
                    self?.timer = nil
                    self?.isJoined = false
                }
            }
        }
    }

    private func finish() {
        Self.run.leave(self)
        isJoined = false
        timer?.invalidate()
        timer = nil
        screen?.removeFromSuperview()
        screen = nil
    }
}
