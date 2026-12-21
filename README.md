<div align="center">

<img src="Support/MACWidgets.png" width="112" alt="MAC Widgets logo">

# MAC Widgets

**Goals, habits, music, weather and GitHub activity on your Mac desktop.**

[![Version](https://img.shields.io/github/v/tag/prem-raichura/Mac-Widgets?label=version&sort=semver)](https://github.com/prem-raichura/Mac-Widgets/releases)
![macOS 26 or later](https://img.shields.io/badge/macOS-26%2B-lightgrey)
[![MIT license](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Support/AppDark.png">
  <img src="Support/AppLight.png" width="800" alt="The Today screen: 36 days left to a launch, with habits, number goals and the next deadlines below">
</picture>

</div>

A free and native macOS app. No account needed, no ads, no tracking.

## Features

- **23 widgets** for countdowns, habits, number goals, milestones, GitHub activity, music, weather, focus and moods
- **Greeting** says hi with your name, the date, a small clock with the time, the weather and your next goal, as one sentence
- **Nimbus** is a fluffy 3D cloud with moods and a personality you choose. It climbs windows, sits on widgets, changes shape, types along with you and sleeps on the lock screen. Try Playful or Explorer to see it chase the pointer.
- **App reactions** include a notebook for notes and a brush for design. In code editors and terminals, Nimbus waits for you to type before bringing out its keyboard. Nimbus stays quiet for calls and video. It hides when Keynote or PowerPoint is in front, even while editing. Other full-screen apps keep the usual desktop entrance.
- **Now Playing** for every player, in an app or in the browser
- **Weather, moon and focus timer**, and **Year in Pixels** for your moods
- **Widget Studio** for fonts, colours and photo backgrounds; widgets are written in the Caveat handwriting face unless you pick another, and most can read as one sentence with Layout › Sentence
- **Themes** with falling blossoms, rain, leaves or snow, twinkling stars, northern lights and sunset
- **Lock screen and screen saver** with your widgets, music buttons and falling snow
- **GitHub** commits and contributions next to your goals (optional)

| | |
|:-:|:-:|
| <img src="Support/Vibe.png" alt="The Vibe area with live GitHub widgets and falling snow"> | <picture><source media="(prefers-color-scheme: dark)" srcset="Support/StudioDark.png"><img src="Support/StudioLight.png" alt="Widgets with different fonts, colours and backgrounds"></picture> |
| **Vibe** with the snow theme | **Widget Studio** styles |
| <picture><source media="(prefers-color-scheme: dark)" srcset="Support/GitHubDark.png"><img src="Support/GitHubLight.png" alt="GitHub Commits with a bar for each day, and GitHub Contributions as a heatmap"></picture> | <img src="Support/Wallpapers.png" alt="Five wallpapers: Dusk, Starry night, Dawn, Northern lights and Forest"> |
| **GitHub** widgets | **Wallpapers** |
| <img src="Support/LockScreen.png" alt="The lock screen: widgets and a music player on both sides of the clock"> | <img src="Support/NowPlaying.png" alt="Now Playing in three sizes, with covers, titles and buttons"> |
| **Lock screen** | **Now Playing** |

## Install

You need macOS 26 or later and Apple's Command Line Tools (`xcode-select --install`). The app is built on your Mac, which takes about a minute.

**Homebrew**

```sh
brew tap prem-raichura/mac-widgets https://github.com/prem-raichura/Mac-Widgets
brew install prem-raichura/mac-widgets/mac-widgets && mac-widgets
```

**Git**

```sh
git clone https://github.com/prem-raichura/Mac-Widgets.git && cd Mac-Widgets && ./scripts/build.sh
```

## Get started

1. Open **MAC Widgets** and click **+** to add a goal or a habit.
2. Right-click the desktop, choose **Edit Widgets** and search for **MAC Widgets**.
3. Drag the widgets you like onto the desktop.

GitHub, songs, weather, Nimbus and the lock screen are set up in **Vibe**.

## Themes

Open **Vibe › Themes** and choose a picture. **Sky** offers twinkling Stars, moving Northern lights and a Sunset with drifting clouds. Adjust **Brightness** to change the strength of the moving lights and clouds. Widgets show a still picture, as does the wallpaper with Reduce Motion on.

**Automatic seasons** follows the calendar. In the Northern Hemisphere, blossoms start in March, rain in June, leaves in September and snow in December. Choose Southern to shift the calendar by six months. Switching Automatic off keeps the current season. Choosing a Sky picture also turns off Automatic and keeps your seasonal backdrop saved for later. The app uses the month and your choice of hemisphere without looking up your location.

**Retro** offers Vinyl, Cassette and Pixel; while one shows, the Now Playing cover matches it: a record label, a cassette label or big pixels.

**Festivals** (off until you switch them on) shows Christmas, New Year, Diwali, Holi, Ganesh Chaturthi, Navratri and Raksha Bandhan on their days, then returns to your own theme. Tick only the festivals you want. Dates that move every year are built in to 2035, for New Delhi.

Choose where the theme appears. Widgets keep their custom styles. The screen saver uses the last built-in picture chosen in **Vibe › Lock Screen**, initially Starry night. Turn on **In the screen saver** to use your theme instead. **As wallpaper** covers your wallpaper while the app runs and leaves the original in place.

## Nimbus

Open **Vibe › Pet** to try a movement in the gallery. Use the arrows to browse all 93 activities or pause on a pose. With Reduce Motion on, the preview shows a still pose. Trying a movement leaves the desktop pet where it is.

- **Character** and **World** control movement frequency, expression, gravity, displays and favourite resting places.
- **Reactions** lets you turn typing, pointer play and app reactions on or off separately. Quiet mode pauses automatic reactions. Click sounds are optional and off by default.
- **Power** lets you set sleep hours and turn on battery saving. Nimbus automatically limits drawing to 30 frames per second and hides particles when the Mac is hot, in Low Power Mode or running on 20% battery or less. The glasses and keyboard still appear when you type.

## Update

The app tells you when a new version is out.

```sh
brew update && brew upgrade mac-widgets && mac-widgets   # Homebrew
git pull && ./scripts/build.sh                            # Git, in the Mac-Widgets folder
```

## Privacy

- Everything stays on your Mac, in `~/Library/Application Support/MAC Widgets`. No account, no tracking.
- Only what you switch on is sent anywhere: GitHub contribution counts, and your city's position to [Open-Meteo](https://open-meteo.com/) for the weather. Once a day the app asks GitHub for the newest version number.
- Nimbus uses window positions and the pointer location. For typing, it checks the time since the last key press and the change in macOS’s total key-press count. This lets it respond even when the timer misses a press. It never reads which keys you press, typed text, window titles or screen contents.
- When you switch apps, Nimbus uses the app’s category and bundle identifier to choose a reaction. Typing speed and app activity stay in memory. No typing or app history is saved.
- **Privacy mode** pauses typing checks, pointer play, app reactions, Dock and text cursor lookups, and use of favourite places. Presentation hiding still works. To clear saved resting places, choose **Forget favourite places**.
- The optional **See the Dock and text cursor** switch in **Vibe › Pet** asks for Accessibility access to find Dock icons and the text cursor. With it off, Nimbus looks toward the front window while you type. No Input Monitoring permission is needed.

## Troubleshooting

<details>
<summary><b>The widgets are not in the gallery</b></summary>

Open the app once and wait a moment. If they are still missing, log out and back in.
</details>

<details>
<summary><b>A widget says "Reconnect GitHub"</b></summary>

Click the widget, then **Allow access**, and choose **Always Allow**.
</details>

<details>
<summary><b>Now Playing stays empty</b></summary>

Check that **Vibe > Songs** is on and the app is running.
</details>

<details>
<summary><b>My widgets are not on the lock screen</b></summary>

Check that the app is running and **Vibe > Lock Screen > Show all this while my Mac is locked** is on.
</details>

## Uninstall

If you use the screen saver, first click **Remove** in **Vibe > Lock Screen**.

```sh
# Installed with Homebrew
pkill -x "MAC Widgets"; brew uninstall mac-widgets && brew untap prem-raichura/mac-widgets; rm -rf "/Applications/MAC Widgets.app"

# Installed with Git
pkill -x "MAC Widgets"; rm -rf "/Applications/MAC Widgets.app" "$HOME/Library/Caches/MACWidgets"
```

Your goals stay on your Mac. To delete them and the GitHub sign-in too, which cannot be undone:

```sh
rm -rf "$HOME/Library/Application Support/MAC Widgets"; security delete-generic-password -s "MAC Widgets GitHub"
```

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE) © 2026 Prem Raichura

The Caveat typeface is © The Caveat Project Authors, under the [SIL Open Font License 1.1](Support/Fonts/Caveat-OFL.txt).
