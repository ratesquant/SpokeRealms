# PowerTester

Compares Bluetooth power meters. It connects to every power meter and indoor bike it finds,
shows their power and cadence, and records them in a CSV file with one line per second.

## Start

- **Windows**: double-click `start_windows.bat`. It expects the folder `Godot_v4.8-stable_win64.exe` next to the SpokeRealms folder, like the game.
- **Mac**: double-click `start_mac.command`. It needs Godot 4.8 (`Godot.app`) next to the SpokeRealms folder, like the game, or in Applications. macOS asks once whether PowerTester may use Bluetooth.

To try it without power meters: `start_windows.bat -- --demo` or `./start_mac.command -- --demo`.

## Compare power meters

1. Close other programs that use the power meters (SpokeRealms, Zwift, phone apps). Many indoor bikes accept only one connection.
2. Calibrate the pedals (zero offset) in their own app, if they have that.
3. Start PowerTester and turn the pedals until every power meter shows a value.
4. Press **Record** and ride 3 to 5 minutes. Hold a few different powers, for example one minute each at 100, 150, 200 and 250 W, because the error can differ with power.
   For a bike that estimates power from cadence and resistance, also hold the same power at different cadences, for example 60, 80, 100 and 110 rpm.
5. Press **Stop** or **Exit**. Both save. The files are in the folder `recordings`.

The averages on the screen count only the seconds in which every power meter had a signal.

## CSV file

`time_s`, `clock`, then for each power meter `power_w` and `cadence_rpm`: the average over that
second. Empty means no signal. It is also saved every 10 seconds during the recording.

## If something does not work

Every step of a connection is in Godot's log: on Windows
`%APPDATA%\Godot\app_userdata\PowerTester\logs\godot.log`, on a Mac
`~/Library/Application Support/Godot/app_userdata/PowerTester/logs/godot.log`.

Uses Godot and the GDBLE plugin (MIT, `addons/gdble/LICENSE`).
Test: `Godot --headless --path . --script res://tests/test_power_tester.gd`
