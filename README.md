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

- **22 widgets** for countdowns, habits, number goals, milestones, GitHub activity, music, weather, focus and moods
- **Weather, moon and focus timer**: the weather of your city, the phase of the moon, and focus rounds with rests that count toward a goal
- **Nimbus**: a fluffy 3D cloud that lives on your screen as if your Mac were its room. It walks on windows and widgets, climbs the sides of windows and the screen, hangs from the top, rides windows you drag, hides behind windows, walks across displays, arrives through a door or a portal when you switch desktops, curls up under a blanket when the Mac sleeps and wakes when you are back, reads during focus, cheers for habits and commits, dances to music, and sleeps on the screen saver and lock screen
- **Year in Pixels**: one coloured square for each day's mood, set with one click from the widget
- **Now Playing** for every player: Apple Music, Spotify, YouTube Music, videos and podcasts, in an app or in the browser
- **Widget Studio** to change fonts, colours and photo backgrounds with a live preview
- **Lock screen** with your widgets where you want them, music buttons and falling snow
- **Screen saver** with the same snow pictures
- **Themes** with falling snow and five matching wallpapers
- **GitHub** commits and contributions next to your own goals (optional)
- **Menu bar panel** to check in habits and update numbers quickly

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

For the GitHub widgets, open **Vibe > GitHub** and click **Connect GitHub**. For songs, switch on **Vibe > Songs**. For the weather, search for your city in **Vibe > Weather**. To name your pet, open **Vibe > Pet**.

For the lock screen, open **Vibe > Lock Screen**, choose your widgets and drag them to their places. They appear whenever your Mac is locked and the app is running.

## Widgets

| Widget | Sizes | Shows |
|---|---|---|
| **Today** | S, M | Next deadline and habits done |
| **Goal Heatmap** | S, M, L | One square for every day to your goal |
| **Goal 1, 2, 3** | S | Days left to a date |
| **Goal list** | M, L | Your nearest goals |
| **Weekly Deadlines** | M, L | What is due in the next seven days |
| **Study Days** | S, M | Days you plan to study before a deadline |
| **Number goal** | S, M | Progress to a number and the pace you need |
| **Habit streak** | S, M | Streak, with a click to check in |
| **Weekly Target** | S, M | Check-ins this week, with a click to check in |
| **Habit Heatmap** | S, M, L | Your habits over the last weeks |
| **Habit Calendar** | M, L | One habit in this month |
| **Days Since** | S, M | Days since a milestone |
| **Year and month** | S, M | How much of the year and month has passed |
| **GitHub Commits** | S, M | Commits today and this week, next to your goals |
| **GitHub Contributions** | S, M, L | Your contributions as on your profile |
| **Now Playing** | S, M, L | Cover, title and buttons for what is playing |
| **Weather** | S, M | Your city's weather now, in the next hours and the next days |
| **Moon** | S | The phase of the moon and the next full or new moon |
| **Focus** | S, M | A focus timer with rests, with buttons on the desktop |
| **Year in Pixels** | M, L | Your mood for each day of the month or year, with buttons for today |

## Update

The app looks for a new version once a day and tells you when there is one. In the menu bar panel you can turn off the notification and still see it in the app.

| Installed with | Command |
|---|---|
| Homebrew | `brew update && brew upgrade mac-widgets && mac-widgets` |
| Git, in the `Mac-Widgets` folder | `git pull && ./scripts/build.sh` |

## Privacy

- Your goals stay on your Mac, in `~/Library/Application Support/MAC Widgets`. Copy this folder to back them up.
- Once a day, the app asks GitHub for the newest version number and sends nothing about you. You can switch this off in the menu bar panel.
- If you connect GitHub, the app reads how many contributions you made each day. It never asks for access to your repositories. Your sign-in is kept in the macOS Keychain.
- If you switch on songs, the app sees what is playing. It keeps only the current title and cover, on your Mac, and deletes them when you switch it off.
- If you choose a city for the weather, the app sends only its position to Open-Meteo, about once an hour, and nothing before. [Weather data by Open-Meteo.com](https://open-meteo.com/) under CC BY 4.0, location data based on [GeoNames](https://www.geonames.org/).
- Your moods stay on your Mac and are never sent anywhere.
- Nimbus sees where windows and widgets are and how long ago you used the Mac. It never sees what you type or what is on your screen, and needs no permission.
- Only if you switch on "Sees the Dock and text cursor" in Vibe > Pet does macOS ask for Accessibility. Nimbus then reads where the Dock's icons and your text cursor are, never any text or titles. Switch it off, and nothing is read.
- The lock screen shows no widgets until you choose some, because everybody near your Mac can read them.

## Troubleshooting

<details>
<summary><b>The widgets are not in the gallery</b></summary>

Open the app once and wait a moment. If they are still missing, log out and back in.
</details>

<details>
<summary><b>A widget says "Reconnect GitHub"</b></summary>

After an update, macOS protects your saved sign-in from the new version. Click the widget, then **Allow access**, and choose **Always Allow**.
</details>

<details>
<summary><b>My commits are lower than expected</b></summary>

GitHub shares private work only as a total. In **Vibe > GitHub**, let your goal count **All contributions**. New commits can take up to 24 hours to appear.
</details>

<details>
<summary><b>Now Playing stays empty</b></summary>

Check that **Vibe > Songs** is on and that the app is running. The widget shows what you also see under **Now Playing** in Control Center.
</details>

<details>
<summary><b>My widgets are not on the lock screen</b></summary>

Check that the app is running and that **Vibe > Lock Screen > Show all this while my Mac is locked** is on. To have the app always running, switch on **Open at login** there. Apple offers no lock screen widgets on the Mac, so a new version of macOS can break this until the app is updated.
</details>

<details>
<summary><b>The snow does not move</b></summary>

It rests on battery to save power. Switch on **Move on battery too** in **Vibe > Themes** or **Vibe > Lock Screen**.
</details>

<details>
<summary><b>The build says that the macOS 26 SDK is missing</b></summary>

Update the Command Line Tools in **System Settings > General > Software Update**.
</details>

## Uninstall

If you use the screen saver, first click **Remove** in **Vibe > Lock Screen**. If you chose a snow picture there, choose your own wallpaper again in **System Settings > Wallpaper**.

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

Bug reports and pull requests are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains how to build and change the app, and [CHANGELOG.md](CHANGELOG.md) lists what is new.

## License

[MIT](LICENSE) © 2026 Prem Raichura
