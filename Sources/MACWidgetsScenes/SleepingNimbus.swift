import AppKit
import MACWidgetsCore
import SceneKit
import SwiftUI

/// Nimbus asleep, drifting slowly across the sky of the screen saver or the lock screen. It shows nothing about the person.
public struct SleepingNimbus: NSViewRepresentable {
    public init() {}

    public func makeCoordinator() -> Driver { Driver() }

    public func makeNSView(context: Context) -> NSView {
        let host = NSView()
        host.wantsLayer = true
        context.coordinator.attach(host)
        return host
    }

    public func updateNSView(_ view: NSView, context: Context) {}

    public static func dismantleNSView(_ view: NSView, coordinator: Driver) { coordinator.stop() }

    @MainActor public final class Driver {
        private weak var host: NSView?
        private var view: SCNView?, stage: NimbusStage?, timer: Timer?
        private var drift: CloudDrift?, driftSize = CGSize.zero, time = 0.0
        private var motion = PetMotion(rig: PetRig())
        private let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        func attach(_ host: NSView) {
            self.host = host
            Task {
                await NimbusNode.prepare([.cloud])
                let stage = NimbusStage(shape: .cloud, look: .night)
                let view = SCNView(frame: .zero)
                view.scene = stage.scene; view.pointOfView = stage.camera
                view.backgroundColor = .clear; view.layer?.isOpaque = false
                view.antialiasingMode = .multisampling4X; view.rendersContinuously = false
                host.addSubview(view)
                self.view = view; self.stage = stage
                timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.step(1.0 / 30) } }
            }
        }

        func stop() { timer?.invalidate(); timer = nil }

        private func step(_ dt: Double) {
            guard let host, let view, let stage else { return }
            let size = host.bounds.size
            guard size.width > 0, size.height > 0 else { return }
            if drift == nil || driftSize != size {
                drift = CloudDrift(seed: UInt64.random(in: 1...UInt64.max), width: size.width, height: size.height); driftSize = size
            }
            time += dt
            let side = min(size.width, size.height) * 0.24
            // With Reduce Motion it rests in one place and only breathes.
            let place = reduceMotion ? CGPoint(x: size.width * 0.72, y: size.height * 0.62) : drift?.position(at: time)
            guard let place else { view.isHidden = true; return }
            view.isHidden = false
            view.frame = CGRect(x: place.x - side / 2, y: place.y - side / 2, width: side, height: side)
            let calm = PetSignals(habitsDone: 0, habitsTotal: 0, goalsReached: 0, commitsToday: 0, songPlaying: false, focus: .idle, paused: false,
                                  focusLeft: nil, feeling: nil, weather: .clear, temperature: nil, hour: 2, snowTheme: false, awaySeconds: 0,
                                  battery: nil, charging: false)
            motion.step(toward: PetRig.target(for: .sleep, phase: time, signals: calm), spring: .gentle, dt: dt)
            stage.nimbus.apply(motion.rig, blink: 1, look: .night, dt: dt, time: time)
        }
    }
}
