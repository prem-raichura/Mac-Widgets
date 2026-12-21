import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import WidgetKit

struct SongsPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher

    var body: some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 16) {
                LiveCard(kind: .song, family: .systemLarge, model: model, gitHub: gitHub, songs: songs)
                Button("Style this widget", systemImage: "slider.horizontal.3") { model.openStudio(.song) }
                    .buttonStyle(AddLinkStyle())
            }
            .frame(width: 344)
            VStack(alignment: .leading, spacing: 16) {
                Toggle(isOn: Binding(get: { model.data.showsSongs }, set: { songs.setOn($0) })) {
                    Text("Show what is playing").font(.system(size: 15, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
                if songs.isUnavailable {
                    Label("The app cannot see what is playing. This version of macOS may not allow it, or the app was changed after it was installed: then install it again. Switch it off and on to try again.",
                          systemImage: "exclamationmark.circle").font(.callout)
                }
                Divider()
                SectionHeading(title: "Works with every player")
                Text("Apple Music, Spotify, YouTube Music, YouTube, VLC, podcasts and everything else that shows up in Control Center, in an app or in the browser.")
                Text("Titles stay on this Mac. The app keeps only the current one and deletes it when you switch this off.")
                    .font(.callout).foregroundStyle(.quiet)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 380, alignment: .leading)
            .vibePanel(model.data.studio.vibe)
        }
    }
}

struct SongButtons: View {
    let songs: SongWatcher
    let size: CGFloat

    var body: some View {
        let isPlaying = songs.song?.isPlaying ?? false
        HStack(spacing: 4) {
            ForEach([SongAction.previous, .playPause, .next], id: \.self) { action in
                Button { songs.perform(action) } label: {
                    Image(systemName: action.symbol(isPlaying: isPlaying)).font(.system(size: size))
                        .frame(width: size * 2.2, height: max(28, size * 1.7)).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(action.label(isPlaying: isPlaying))
                .accessibilityLabel(action.label(isPlaying: isPlaying))
            }
        }
    }
}

/// One line for the menu bar panel.
struct SongLine: View {
    let songs: SongWatcher
    @State private var cover: CGImage?

    var body: some View {
        if let song = songs.song {
            HStack(spacing: 10) {
                SongCover(picture: cover, side: 36, style: SongCover.Style(songs.model.data.studio.vibe, in: .app, on: songs.model.today))
                VStack(alignment: .leading, spacing: 1) {
                    Text(song.title).fontWeight(.medium).lineLimit(1)
                    if let artist = song.artist { Text(artist).font(.callout).foregroundStyle(.quiet).lineLimit(1) }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                SongButtons(songs: songs, size: 13)
            }
            .task(id: song.cover) { cover = songs.model.cover(song) }
        }
    }
}
