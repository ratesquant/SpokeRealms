# SpokeRealms
Choose your realm. Ride your route. Beat your record.

![A cyclist riding past the rising sun](images/title.png)

A free, offline cycling game for one rider. Get on your indoor trainer: your power meter moves the bike.

![A ride past yellow ginkgos and a red barn, with power, speed, cadence, lap times and heart rate on the screen](docs/screenshot.jpg)

Ride through the countryside, or through a glass tunnel under the sea:

![A ride on the track Starfish: a glass tunnel on the seabed between red and purple corals, with a school of yellow fish](docs/screenshot_sea.jpg)

This is an early test version. Tell me what you like, what you miss and what goes wrong.

## Download and play
**[Get the newest version](https://github.com/ratesquant/SpokeRealms/releases)** for Windows (64-bit) or a Mac with Apple Silicon (M1 or newer). You don't need anything else on your computer.

You need a Bluetooth power meter. A heart rate strap is optional. Pair them under **Settings**.

The first start needs an extra step, because the game is not registered with Microsoft or Apple:
- **Windows:** unpack the whole ZIP file and start `SpokeRealms.exe`. If Windows shows a warning, choose **More info**, then **Run anyway**.
- **Mac:** move SpokeRealms to Applications and open it once. Then open **System Settings > Privacy & Security** and click **Open Anyway**.

## Keys during a ride

| Key | |
|---|---|
| 1, 2, 3 | Camera view |
| Space | Brake |
| M | Music off or on, also in the menus |
| Esc | Pause, or leave the ride |
| Alt+Enter (Mac: Option+Enter or Control+Command+F) | Full screen or a window, also in the menus |
| Up, Down | Power +10 or -10 W, only without a power meter in debug mode |

Full screen gives the best view.

## If something goes wrong
Send me the newest file from the log folder. It describes your computer, your sensors and your ride.
- **Windows:** `%APPDATA%\Godot\app_userdata\SpokeRealms\logs`
- **Mac:** `~/Library/Application Support/Godot/app_userdata/SpokeRealms/logs`

# For developers
This is how to run the game from its source code.

## What you need
- [Godot **4.8 stable**](https://godotengine.org/download/archive/4.8-stable/), the standard version (not .NET)
- [Git](https://git-scm.com), to download and update the game

Put Godot next to the game folder, with exactly these names:

```
Games/
├── SpokeRealms/                         this project
├── Godot_v4.8-stable_win64.exe/         Windows: a folder with the two Godot .exe files
└── Godot.app                            Mac
```

Download the game once, from inside that outer folder:

```
git clone https://github.com/ratesquant/SpokeRealms.git
```

## Start the game

| | Windows | Mac |
|---|---|---|
| Update and start | `update.bat` | `update_mac.command` |
| Start without updating | `play.bat` | `play_mac.command` |
| Full screen | `play_fullscreen.bat` | `play_mac_fullscreen.command` |
| Try it without a power meter | `play_debug.bat` | `./play_mac.command --debug-mode` in Terminal |

Double-click the file. The first start takes a minute or two. The version is shown next to the title on the main screen.

On a Mac, always start the game with these files: Bluetooth does not work when it is started from Godot itself.

## Compare power meters
`power_tester` is a separate small program that records several power meters at once, to see how much they differ. Start it with `start_windows.bat` or `start_mac.command` in that folder. See its [README](power_tester/README.md).

## Make a release
Raise the version in `project.godot`, push it, and push a tag with that version, such as `v1.10`. GitHub then builds both ZIP files, tries them and publishes them.
