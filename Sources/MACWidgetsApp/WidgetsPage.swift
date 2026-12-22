import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import WidgetKit

/// Every widget as it looks now. A click opens it in Widget Studio, which gets its own page design in D-024.
struct WidgetsPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    private let scale = 0.57   // Three fit next to each other in the smallest window.

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 344 * scale), spacing: 18, alignment: .topLeading)], alignment: .leading, spacing: 20) {
            ForEach(StudioKind.allCases) { kind in
                Button { model.openStudio(kind) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        LiveCard(kind: kind, family: .systemMedium, model: model, gitHub: gitHub, songs: songs, scale: scale, hasMusicButtons: false)
                            .allowsHitTesting(false)
                            .disabled(true)   // The buttons inside must not take the keyboard either.
                            .accessibilityHidden(true)
                        Text(kind.name).designType(.callout)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(CardButtonStyle())
                .accessibilityLabel("Style \(kind.name)")
            }
        }
    }
}
