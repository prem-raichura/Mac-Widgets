import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

struct GitHubPage: View {
    let model: AppModel
    let gitHub: GitHubAccount

    var body: some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 18) {
                LiveCard(kind: .commits, family: .systemMedium, model: model, gitHub: gitHub)
                LiveCard(kind: .contributions, family: .systemMedium, model: model, gitHub: gitHub)
                Button("Style these widgets", systemImage: "slider.horizontal.3") { model.openStudio(.commits) }
                    .buttonStyle(AddLinkStyle())
            }
            .frame(width: 344)
            GitHubPanel(account: gitHub, goal: Binding(
                get: { model.data.studio.github }, set: { goal in model.update { $0.studio.github = goal } }), showsGoal: true)
                .frame(maxWidth: 380, alignment: .leading)
                .vibePanel(model.data.studio.vibe)
        }
    }
}
