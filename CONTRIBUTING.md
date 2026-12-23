# Contributing to MAC Widgets

Thank you for helping. For a larger change, please [open an issue](https://github.com/prem-raichura/Mac-Widgets/issues) first.

## Build

You need macOS 26 or later and Apple's Command Line Tools. Xcode is not needed.

```sh
scripts/build.sh --no-install   # build and sign, leaves the app in ~/Library/Caches/MACWidgets/stage
scripts/build.sh                # build, install in /Applications and open
```

Use these scripts instead of `swift build`. They choose the macOS 26 SDK, because the one for macOS 27 needs Xcode and fails with `SwiftUIMacros.StateMacro could not be found`.

| Folder | Contents |
|---|---|
| `Sources/MACWidgetsCore` | Dates, goals, habits, settings, saving, and the drawing that the app and the widgets share |
| `Sources/MACWidgetsCards` | The widgets as SwiftUI views, also used in the app, on the lock screen and in the screen saver, and the look and controls of the app's own pages |
| `Sources/MACWidgetsScenes` | The moving part of the themes, for the app and the screen saver |
| `Sources/MACWidgetsSaver` | The screen saver that macOS loads. The app contains it and copies it to `~/Library/Screen Savers` |
| `Sources/MACWidgetsApp` | The window, the menu bar panel, the lock screen, the GitHub connection, the weather, the focus timer, Nimbus on the screen (`PetController.swift`, `PetPanel.swift`), the moods and the update check. `Network.swift` is the only way online. `LockScreen.swift` uses functions of macOS that Apple does not document, and shows nothing when they are missing |
| `Sources/MediaBridge` | A small library that tells the app what is playing. macOS allows this only to its own `perl`, so the app runs it there. `scripts/build.sh` compiles it |
| `Sources/MACWidgetsExtension` | WidgetKit configurations and timelines |
| `Support` | Logo, pictures, the Caveat typeface, property lists and the widgets' permissions |
| `Formula` | The Homebrew formula |

The app writes `data.json`, `github.json`, `song.json`, `weather.json` and `link-key` in `~/Library/Application Support/MAC Widgets`. `link-key` is the secret that lets widget buttons change something. The widgets read them in a sandbox without network access.

## Rules

- No third-party packages, and nothing that needs Xcode, such as App Intents or `#Preview`.
- Widget names and descriptions are plain strings. With text put together at run time, macOS stops all widgets of the app.
- Keep `data.json` readable for older files. New fields need a default value, and a value that cannot be read must not reset the others.
- In widgets, use the colours in `Palette.swift`: `.planner` for progress and `.quiet` for supporting text. In the app, use `Color.token`, `designType` and `glass` from `DesignSystem.swift`.
- Never log a GitHub token or save it outside the Keychain.

## Before you open a pull request

1. Run `scripts/build.sh` and try your change in the app and on the desktop, in light and dark mode.
2. Add a line under `## Unreleased` in `CHANGELOG.md`.

To see the update notice, start the app as an older version:

```sh
open -a "MAC Widgets" --args -pretendVersion 1.0.0
```

## Your own version of the app

The GitHub connection uses a public client ID, `GitHubClient.appID`. If you publish your own version, please use your own ID: on GitHub, open **Settings > Developer settings > OAuth Apps**, create an app and switch on **Device Flow**. It needs no client secret. Change the address of the repository too: search the files for `prem-raichura`.

## Releases

Versions follow [Semantic Versioning](https://semver.org). The number is in `VERSION` and nowhere else.

1. Run `scripts/release.sh patch`, `minor` or `major`. It builds the app, closes the list in `CHANGELOG.md`, and commits and tags the version.
2. Run `scripts/release.sh publish`. It pushes the code and the tag, and creates the release page. The app tells its users about the version from this page.

Do not publish with `git push` alone. Homebrew needs the tag.
