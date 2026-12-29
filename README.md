# SpokeRealms
Choose your realm. Ride your route. Beat your record.

![A cyclist riding past the rising sun](images/title.png)

A free, offline cycling game for one rider. Your power meter moves the bike.

## What you need
- [Godot **4.8 stable**](https://godotengine.org/download/archive/4.8-stable/), the standard version (not .NET)
- [Git](https://git-scm.com), to download and update the game
- A Bluetooth power meter. A heart rate strap is optional. Pair them under **Settings**.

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

## Keys during a ride

| Key | |
|---|---|
| 1, 2, 3 | Camera view |
| Space | Brake |
| Esc | Pause, or leave the ride |
| Up, Down | Power +10 or -10 W, only without a power meter in debug mode |
