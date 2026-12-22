import MACWidgetsCore
import Observation

/// What GitHub counts and the targets, while somebody changes them. A stepper that is held down shows every number at
/// once, and the file is written when it rests.
@MainActor @Observable
final class GitHubTargets {
    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let pause: @MainActor () async throws -> Void
    @ObservationIgnored private var waiting: Task<Void, Never>?
    private var draft: GitHubGoal?

    init(model: AppModel, pause: @escaping @MainActor () async throws -> Void = { try await Task.sleep(for: .seconds(0.4)) }) {
        self.model = model
        self.pause = pause
    }

    var goal: GitHubGoal {
        get { draft ?? model.data.studio.github }
        set {
            draft = newValue
            waiting?.cancel()
            waiting = Task { [weak self, pause] in
                try? await pause()
                if !Task.isCancelled { self?.save() }
            }
        }
    }

    /// Also when the page goes.
    func save() {
        waiting?.cancel()
        guard let goal = draft else { return }
        draft = nil
        model.update { $0.studio.github = goal }
    }
}
