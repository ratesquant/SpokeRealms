# SpokeRealms

## What this is
A free, single-player, offline cycling game. The rider's power moves a bike along a fixed rail. The user picks a track and rides it (like choosing a course in a racing game). No open world: only one track is loaded at a time. It must be light on the computer.

- Engine: Godot 4.8, Mobile renderer, GDScript.
- Targets: Windows first, then macOS and iPad.
- Frame cap: 60 fps. Reference PC (the slowest we support): Core i7 930, fanless NVIDIA GT 1030, 2560x1440 screen. It must hold 60 fps.
- Bluetooth: heart rate strap (service 0x180D, characteristic 0x2A37) and power meter (0x1818, 0x2A63) are in the game.

## Scope of this first test version
Three circular one-mile tracks, power from a power meter (from the keyboard in debug mode), track selection, track details and settings screens, and saved ride history. Added since: tracks of any shape made from GPS files.

## Status
All five steps of the first test version are built, and the GPS converter. Sound is being added in three steps: bike sounds and volume (done), countryside with cows and other passing sounds (done), then music (done). After that, in the order the user gave: connect sensors (heart rate and power, done); power curve on the end-of-ride screen (done); then a "Ride Stats" screen on the main screen (done).

## Version
`config/version` in `project.godot`, started at 1.00 on 28 December 2026. Raise it by 0.01 in every push to `main` that changes the game (1.01, 1.02, ...), so the user can see on the Mac that the newest version is running. It is shown next to the title on the main screen and in the first line of the log. Name it in the report after a push.

## Release
- ZIP files for Windows (x86_64) and Mac (Apple Silicon only) at https://github.com/ratesquant/SpokeRealms/releases, for friends of the user, so marked as a pre-release. The repository is public since 29 December 2026: never commit anything private.
- To publish: push the version to `main`, then the tag `v<version>`. `.github/workflows/release.yml` builds both packages on GitHub's computers, tries them and publishes them with `release/notes.md`. A push to the branch `release-test` does the same without publishing. Publish only when the user asks.
- `export_presets.cfg` holds the export settings: tests, tools, PowerTester, logs and `tracks/local/` stay out, `tips.txt` goes in, and the Mac app has the Bluetooth text. `release/build.sh` turns on the texture format for Apple Silicon only while building.
- The Mac app has an ad-hoc signature and is not notarized, so each user must allow it once under Privacy & Security. Notarization needs Apple's paid membership, which also covers the App Store. The Windows program is not signed either.
- Godot 4.8 loses saved lists in an exported game if the script declares them as `: PackedStringArray = []` (any packed array). Write `:= PackedStringArray()`. The project itself never shows this. `release/build.sh` compares every value of every track with `tools/list_track_values.gd`. Godot keeps converted files in `.godot/exported/`, also after their script has changed, so delete that folder before an export.
- To test an exported game: `--export-pack Windows <file.pck>` with tests left in, then `--main-pack <file.pck> --script res://tests/<name>.gd` from an empty folder.
- `docs/screenshot.jpg` in the README is made by `tools/make_screenshot.gd` with made-up sensors. Take it again when Flat Mile changes.
- Wanted later, not now: a check for a newer version at the start, which asks the user.

## Running and testing
- `play.bat` starts the game in a window, `play_fullscreen.bat` in full screen at the resolution of the monitor. It expects the Godot folder next to this one; the path is at the top of the file.
- `play_debug.bat` starts it in **debug mode**, the option `--debug-mode` (also for `play.bat`, `play_mac.command` and the update scripts; `main.debug_mode` in tests). Only then can the keyboard set the power, and only without a paired power meter; keyboard rides are then shown and count for the records. Not to be confused with Godot's own `--debug`.
- `update.bat` (Windows) and `update_mac.command` (Mac) pull the latest version, import if needed and start the game through `play.bat` or `play_mac.command`; options such as `--fullscreen` are passed on. Without internet, or with own changes in the way, they start the version that is there. The commit imported last is in `.godot/imported_version.txt`. Pulling can replace the script while it runs, so it starts itself again after the pull.
- `convert_gpx.bat <file.gpx> "<track name>" [--mood summer|autumn|evening] [--loop yes|no|turn] [--start <min>] [--with <file.gpx>] [--smooth <m>] [--smooth-height <m>] [--from <min>] [--to <min>] [--skip <min>-<min>] [--laps average [--turn clockwise|counterclockwise]] [--public yes]` makes a track from a GPS file. Dropping a GPX file on it asks for the name.
- Run each test with `Godot_v4.8-stable_win64_console.exe --headless --path <project> --script res://tests/<name>.gd`. Exit code 0 means pass. `test_track`, `test_ground`, `test_scenery`, `test_details`, `test_trees` and `test_chalk` go through whole tracks; add `-- <track id>` to test one track, and run tracks at the same time (at most four), because Skyuka Climb alone takes up to 2.5 minutes. Give each run a time limit: a test that stops on a script error does not quit by itself.
  - `test_physics`: lap times, no rolling back, braking
  - `test_track`: every track (20% limit, slope matches height, starting on the steepest point, visible rail, junctions), keyboard power
  - `test_ride_stats`: laps, averages, saved files, settings, units
  - `test_screens`: goes through every screen, including leaving a ride, Ride Stats, and no keyboard power without debug mode
  - `test_camera`: rider framing and level horizon
  - `test_profile`: road profile scaling, progress and lap reset, power graph scale
  - `test_clouds`: cloud image has no seam and matches the cloud amount
  - `test_trees`: realistic trees stand beside the road, branches stay at least 3.3 m above it, triangle counts
  - `test_ground`: hills leave the road alone, bridge clears the camera, tufts and fences stay off the road
  - `test_scenery`: scenery stays off the road and never moves between rides, stretches and chosen places are in order and free, bike size, leg movement, skin of the rider stays whole
  - `test_gpx`: GPS converter with made-up noisy data (loop closing, one way, hairpins, no heights, too steep, no names kept), one lap from several, cutting out a stop, a road used twice, turning circle, two recordings of one ride, fade at the jump to the start
  - `test_sound`: bike sound files, volume and pitch by speed, freewheel, silence while paused
  - `test_nature_sound`: rides a lap and checks which animals, bells, birds, trees and bridge are heard, and from where
  - `test_music`: files, no gap where Pure Raceway repeats, what plays on which screen, pause
  - `test_sensors`: sensor data, pairing, reconnecting, remembered strap, with made-up sensors (`tests/made_up_sensors.gd`)
  - `test_details`: animals have a breed and levels of detail, lamps, hay, sheep, flowers, stones and leaves are in their places, no fog at the start line, birds fly up and come back
  - `test_chalk`: small chalk drawings lie on the asphalt inside a lane, about two per mile, away from junctions, the bridge and the message, and all are seen before one comes back; the chalk message is near the top, takes turns and is seen once per ride; balloons are away from the road. Takes track names like `test_track`
  - `test_finish`: bell and confetti once per lap at the right place, not at the start, cannons beside the road, paper in the air when the rider gets there. Takes track names like `test_track`
  - `test_leave_early`: leaving a ride and closing the game while a section of a long track is being built; ends itself if the game freezes
  - `test_power_curve`: power curve, FTP estimate, best of earlier rides, file with a line per second
  - `test_log`: log file with made-up sensors, a warning and a freeze
- `logs/` is for logs and rides that the user copies there for review. Git ignores it, and the empty `.gdignore` in it stops Godot from importing the CSV files as translations.
- After adding a script with `class_name`, run Godot once with `--headless --import` so the class is found. Commit the `.uid` files.
- Tests must never touch real ride history: give `RideStorage`, `GameSettings` and `BleSensors` a temporary path. Tests that open `main.tscn` must also set `sensors.path`, or they connect to the real strap.

## Mac
Started on 27 December 2026 on a MacBook Air (Intel i3-1000NG4, Iris Plus, macOS 15.8.5). The game itself is tested and played on an M4 Mac mini.

- Setup: Apple's Command Line Tools for git, and the GitHub CLI (`gh auth login`) because the repository is private. Godot 4.8 stable goes next to the project folder, as `../Godot.app`: use the `macos.arm64` build on the Mac mini, `macos.x86_64` on an Intel Mac.
- In a fresh copy, import once: `../Godot.app/Contents/MacOS/Godot --headless --path . --import` (1.5 minutes on the MacBook).
- Start the game: double-click `play_mac.command`, or `play_mac_fullscreen.command` for full screen. There is no Mac version of `convert_gpx.bat` yet.
- Bluetooth works only when started that way. macOS kills any program that uses Bluetooth without `NSBluetoothAlwaysUsageDescription` in its Info.plist, and Godot.app has none ("Godot quit unexpectedly", namespace TCC in the crash report). What counts is the program that started it, so starting from a terminal or from Claude does not help. `play_mac.command` makes `../SpokeRealms.app`, a copy of Godot.app with that text, and opens it like Finder does. Started any other way, `BleSensors` shows a message instead of using Bluetooth. An exported Mac version needs the same text in its export settings.
- All 16 tests pass on the MacBook, with the five long ones split by track (36 runs). Three at a time took 7.5 minutes. They are headless, so they say nothing about graphics.
- **Do not start the 3D ride on the Intel MacBook with the normal Mobile renderer.** The menus worked, but a compute shader did not compile ("AIR builtin function was called but no definition was found"; the project has none, so it is one of Godot's), the ride took 47 s to load, and then the graphics driver (`AppleIntelICLGraphics`) hung when the test was killed while drawing. That froze the display and the Mac restarted.
- `--rendering-method gl_compatibility` on that MacBook: the menu runs at 60 fps in a 960x600 window. The ride has not been tested with it.
- Testing with a real window: let the script end with `quit()`, never kill the game while it draws, and start with a small window. Do not wait for `RenderingServer.frame_post_draw` without a time limit: a test hung there, probably because macOS does not draw a window that is covered.
- The Mac libraries of GDBLE 0.6.0 are in `addons/gdble/` and load on the Mac mini. Checked with the user's Assioma PRO pedals: connected in 3 s, one value about every second.

Mac mini (M4, macOS 27.3.1, Metal), 27 December 2026:
- Normal renderer, no shader errors. Full screen at 3840x2160: 60 fps on all five tracks. With the cap off 143 to 152 fps, Skyuka Climb 115 to 120. The bike was held at a fixed high speed, and of the long tracks only the first 600 m were ridden.
- Rides load in 0.5 to 1 s. The first ride of a new app stood still for about 10 s (once in `Godot.app`, once in `SpokeRealms.app`, there also 1 s later on), and not on the next start, probably because macOS keeps compiled shaders per app. A later ride (version 1.00) had one frame of 3.8 s at the start. Since then `LoadingCover` hides these frames (see Tracks); not checked on the Mac yet.
- All tests take about 1.5 minutes, four at a time.

First long ride, 28 December 2026: Flat Mile, 40 minutes, 24.2 km, Assioma pedals and Polar H10, full screen at 3840x2160. 60 fps all the time, no second without power, cadence or heart rate, no reconnects. Only the start stood still for 3.8 s, with the rider still at 0 m (probably shaders, as above). (Coasting was seen on 29 December, see below.)

Version 1.10 on 29 December 2026 (Rolling Mile 3.2 km, Climb Mile 1.7 km, same screen): 59 to 60 fps in every second, graphics card 9 to 11 ms, no gaps in power, cadence or heart rate. Coasting works: on the downhill of Climb Mile power and cadence went to 0 and came back. The start took 0.9 s, with one frame of 1.3 s behind the loading text.

## Screens
1. **Track selection** (first screen): tabs across the top ("Flat", "Rolling", "Climbs"). Each tab shows hexagon track tiles on a hex grid. Tracks: "Flat Mile", "Rolling Mile", "Climb Mile", "University Loop" and "Morning Ride" (under Rolling) and "Skyuka Climb" (under Climbs). A tab without tracks says "Coming soon". Back returns to the last tab. "Ride Stats", "Settings" and "Exit" buttons at the top right; Exit closes the game and is hidden on iPad.
2. **Settings**: units (miles and mph, or km and km/h) and average power (include or leave out zero power), sound effects (off, low, normal, loud; choosing one plays a sample), music (the same four), and the power meter and heart rate strap: the paired one with its state and value, and a button "Pair" or "Change" that lists the straps found (`SensorPicker`). Saved right away.
3. **Track details** (opens on clicking a tile): name, length, max grade, total climb, elevation profile, best lap, best standing-start lap, ride history, "Ride" and "Back" buttons. Without a paired power meter "Ride" is off and a line says to pair one (not in debug mode).
4. **Ride**: 3D view with a follow camera. HUD shows power (W), speed, grade (%), distance, average power, cadence ("--" without a power meter), lap number, current lap time, last lap, best lap, road profile with distance to go in the lap, power history with current power, heart rate history with current heart rate (only with a paired strap), and FPS (only in debug mode). The best first lap is only on the details screen. **No buttons during the ride.** Esc pauses and asks whether to leave. Leaving saves the ride and shows the summary. Closing the window also saves.
5. **Ride summary** (`RideSummaryScreen`, after a saved ride): time, distance, averages, laps, power curve with the best of earlier rides as a second line, and the best 5 s, 1, 5 and 20 min (yellow if better than all earlier rides), and the FTP estimate. "Continue" goes to details.
6. **Ride Stats** (`RideStatsScreen`): number of rides, distance and time on all tracks, max power (1 s), best 20 min, FTP estimate with the ride it comes from, a list of all rides, and the power curve of the chosen ride with the best of all rides.

## Visual style
- Hexagons with a **flat side on top** (flat-topped) for track tiles and HUD panels, drawn by `HexStyleBox`. Both stand on a hex grid with an 8 px gap (`HexGrid`). The rectangles of neighboring tiles overlap, so `TrackTile` accepts clicks only inside its hexagon.
- Buttons and menu panels are rectangles with slightly rounded corners and a soft shadow (`RoundedStyleBox`). Colors and button looks are in `HexTheme`.
- Teal is dominant. Suggested colors (adjustable):
  - Teal `#0F8B8D` (backgrounds)
  - Dark teal `#0A5C5E` (panels and secondary buttons, so light text is easy to read)
  - Yellow `#F2C14E` (highlights, best times)
  - Orange `#F07D2E` (primary buttons, selection)
  - Light gray `#E6E8EA` (text on dark, cards)
  - Dark gray `#2B2F33` (text on light, road)
- Ride HUD: semi-transparent dark gray regular hexagons on a hex grid with a gap, in both top corners so the road stays clear. Bold numbers exactly in the middle, with the unit in small text below (`HudCell`). The power and heart rate graphs have a larger number without a unit; their icon says what it is. Icons (`HudIcon`, drawn in code) stand at the top: yellow lightning for power, red heart, stopwatch for the lap time, yellow cup for the best lap, a slope for the grade, speedometer for speed, road for distance, turning arrow for cadence, checkered flag for the lap number.
- Road profile hexagon (`ProfileCell`): teal behind the rider, gray ahead, a thin orange line from the road down to the bottom at the rider, with a small triangle standing on it (no large point: it hid the road ahead); gray again at the start of each lap. Its height is `sqrt(max grade / 20%)` of the space, so flat roads look flat and steep tracks look taller, whatever the climb in meters.
- Power history hexagon (`PowerCell`): the last 10 minutes in 60 slots of average power, newest on the right, zeros included. Drawn by `HistoryGraph` as a thin orange line with the area below filled. Height is `sqrt(power / 1000 W)`, capped at 1000 W, so 150 to 250 W stays readable and sprints still fit. The length is `power_history_s` in `user://settings.json`; it has no menu yet. The plain power number is kept too until we decide which is better.
- Heart rate hexagon (`HeartCell`), below the power with the same time scale: red (`#F2545B`), fixed scale from 50 to 190 bpm, so the same height always means the same effort. A lost connection leaves a gap.
- Power is always shown in watts.
- HUD font: DejaVu Sans Bold 2.37 in `fonts/`, a free look-alike of Verdana (which is not free to ship). Its digits all have the same width, so numbers do not jitter. `fonts/DejaVu-LICENSE.txt` must be included with every copy of the game.
- Simple low-poly models (marker posts, tents, flags, the plain pines), built in code with `LowPoly`: flat-shaded, vertex-colored, one mesh and one draw call per object type. Use MultiMeshInstance3D for repeated objects.
- Scenery (`scenery.gd`): trees, rocks and houses, placed randomly but always the same for a track. Each track sets the amounts in its `.tres` file. Trees, fences, grass, flowers, small stones, lamps, marker posts and houses may stand close to the road; everything else keeps at least 8 m from the centre line.
- Realistic trees (`Trees`) on all three tracks: the goal is a realistic roadside, replacing the low-poly style step by step. In a track's `.tres` file, `roadside_tree_spacing` turns them on (0 = none), `roadside_tree` picks the species, and `realistic_pines` replaces the low-poly pines with firs (now on all three tracks). Trunks start 1.9 m from the asphalt; each tree turns or steps back until its branches are about 3.4 m or more above the road.
  - `island` (Rolling Mile, Poly Haven `island_tree_02`), `broad` (Flat Mile, `island_tree_01`) and `fir` (Climb Mile, `fir_sapling_medium`, 3 shapes), all CC0, made light by `tools/convert_poly_haven_trees.gd`. Their crowns consist of copies of a few branches. Each branch is photographed from two sides, and every copy becomes a card with that picture in exactly the same place; the trunk is simplified. `island` and `broad` are one tree and its mirror image, and share one picture because they have the same branches. Firs reach down to the ground, so they stand beside the road, not over it.
  - `leafy` (not used now): 4 shapes grown by `tools/make_trees.gd` with space colonization (`tools/tree_grower.gd`); `tools/make_leaf_twig.gd` makes the twig picture. Lighter, but lumpier up close.
  - `crape_myrtle` (on Flat Mile, in the stretches Village, Rose garden, Lilac and Finish): small trees with several stems, grown by `tools/make_flowering_trees.gd` (`crape_myrtle_grower.gd` extends `tree_grower.gd`), bark drawn by `tools/make_smooth_bark.gd`. `tree_colors` of a `TrackZone` picks the colors of the flowers (`Trees.BLOSSOMS`: red, white, purple, pink); about a third of the places get two or three colors planted 1.3 m apart, which look like one tree. The user wants some of the old large trees to stay. `tools/make_crape_myrtle_twigs.gd` photographs a CC0 scan of a real flower cluster and leaf twig (ffish.asia / floraZia, kept in `D:\Github\SpokeRealms_sources\trees`) and composes both halves of `crape_myrtle_twigs.png` from many small photographs: one cluster is only about 15 cm. In the flower half blue is how bright a petal is, and `shaders/blossom_leaves.gdshader` gives it the color of the tree; guessing the petals from their red left pink spots in white trees. `tools/scan_photographer.gd` holds what such tools share. Give them a copy of the scan with textures of at most 4096 pixels, because the GT 1030 cannot hold the originals. Next in line, also from CC0 scans by the same maker on Sketchfab (the user downloads them): yellow ginkgo for Rolling Mile (downloaded), then holly with berries.
  - `magnolia` (on Flat Mile, in White hedges and Buttercups): Japanese magnolias, which bloom on bare branches in spring; `magnolia_grower.gd` extends the crape myrtle. `tools/make_magnolia_twigs.gd` puts blossoms of a scan at the ends of drawn branches. `shaders/photo_blossoms.gdshader` keeps the colors of the photograph (`natural`: deep pink outside, pale inside), or changes them to `white` or `light_pink` but leaves a little pink. The first version cost 16.3 ms at the slowest place, because most of each picture was empty and empty parts cost time too: fewer pictures with larger blossoms brought it to 14.1 ms and look as full.
  - Changing the trees in one stretch moves all trees after it, because they share one row of random numbers. So count and measure the whole lap again.
  - In exactly the same places crape myrtles are cheaper than `broad` (13.3 instead of 14.1 ms, slowest place 15.9 instead of 18.2), but there are more of them. With 47 crape myrtles and 35 magnolias Flat Mile takes 12.3 ms on average and at most 15.5 ms in all three views (12.1 and 13.8 with only `broad`; 64 and 47 of them gave 16.6 ms; GT 1030, 2560x1440, 29 December 2026). Always measure the old version in the same minute: after heavy work the PC is up to 1.7 ms slower for a while.
  - Each tree has three meshes: near, mid from 30 m, far from 90 m. Near, mid and far triangles: `island` 5,600, 1,350, 310; `broad` 4,400, 1,030, 270; `fir` up to 2,900, 1,200, 280.
  - Leaves cost the most, because they cover pixels several times over. Their light is calculated per corner, and shadows do not fall on them. Shared wind in `tree_sway.gdshaderinc`.
  - Poly Haven trees cannot be used as downloaded: the glTF and FBX files hold only full detail (0.4 to 17 million triangles). 24 of `island_tree_02` ran at 20 fps. To convert another one, first check that its crown is made of exact copies (same texture coordinates in the same order). `jacaranda_tree` is not suitable: about 8,700 tiny twigs.
- Houses (`HouseMesh`): cottage, two-storey farmhouse with a stone annex, and stone barn, built in code with textures for plaster, stone and roof tiles, 300 to 700 triangles each. The front faces the road and the stone base goes 2.6 m into the ground for slopes. `roadside_house_count` of the `house_count` houses stand in groups of two or three with their front wall 6.6 to 9 m from the centre line, only where the ground is nearly level along the front (on Climb Mile that leaves the flat parts). Trees keep 11 m away; fences leave the door free.
- Other buildings (`HouseMesh.KINDS`): seven more houses, church, windmill with turning sails and red barn, CC0 models by Mint (`models/buildings/SOURCE.txt`), changed by `tools/convert_buildings.gd`: real size, front to -Z, 5,000 to 10,000 triangles, sails cut loose. Their side and back walls are often plain, so the front must face the road. The converter needs the downloaded files, kept in `D:\Github\SpokeRealms_sources\buildings`. In the evening their windows are lit too (`shaders/building.gdshader`): `HouseMesh.WINDOWS` holds the places of the windows on the front, because glass and wall are one picture.
- Landmarks and stretches: because the track and the camera are fixed, places are chosen by hand in a track's `.tres` file. `places` (`TrackPlace`) are buildings and support tents at a share of the lap (they come on top of `house_count`). `zones` (`TrackZone`) are stretches with their own look: share of the trees that stays, grass, kinds of flowers (also fields planted in rows), shrubs, flags, falling leaves, fireflies, `tree_kind` (another species), `shrub_rows` (a vineyard: rows that point away from the road) and `pumpkin_count` (`Pumpkins`). `trees` above 1 fills the gaps between trees. The goal is that a rider remembers and recognizes places. Flat Mile has 15 stretches and 21 places (village with church, sunflowers, lavender with a manor, windmill, feed zone, farm). Rolling Mile has 15 and 19 (pumpkin field with a red barn, golden and red hedges, windmill in the heather on the hill, old wood, vineyard with a winery, asters, village market, bridge, leaf storm, manor). Climb Mile has 15 and 20 (village at dusk, purple bridge, fireflies in the meadow, alpine roses, gentians, dark wood, flags to the summit, church on the summit, old oaks with falling leaves, farm, lavender at dusk, manor); most of its detail is on the slow climb. The tracks from GPS files have none yet.
- Use the stretches to spread the load: measure the frame time at 64 places of the lap, thin out the trees where a frame takes longest, and put cheap things (houses, shrubs, flowers, tents) where there is time left. Aim for at most about 15.5 ms. Flat Mile, 28 December 2026, view 1: 12.1 to 15.3 ms, worst frames 15.9 ms at the bridge, where view 3 takes 16.2 ms. Rolling Mile and Climb Mile, all three views: 11.7 to 16.1 ms, 14.0 on average, slowest frames 16.4 and 16.7 ms, so they are full. Before the stretches Flat Mile was 11.4 to 15.2 ms, less even, and Rolling Mile went up to 16.5 ms. To see what makes a place slow, hide one kind of scenery at a time there: crowns cost 1 to 4 ms, shrubs 0.5 to 1 (a vineyard 2), everything else 0.5 or less.
- Shrubs (`Shrubs`): 28 cards with a twig, in green with white, pink or purple blossom (`tools/make_shrub_twigs.gd`), or in autumn colors (`golden`, `rust`: the green picture, colored in the shader). Vines have 14 cards and no shadow. Much cheaper than a tree, because they cover few pixels. The shader keeps the color of the blossoms at a distance; without that they turn brown.
- Tents and flags (`EventProps`): in the colors of the game, no names on them.
- Fireflies (`Fireflies`): 260 lights in a box around the camera, like the falling leaves; they follow the slope of the road.
- Light: the ambient light is mostly a neutral gray, with less than half from the sky. A colored lower half of the sky tints every shaded wall (it was green, and made white walls turquoise).
- Hills (`Hills`): Perlin noise shapes the ground from 9 m beside the centre line outward, and never the road or the rail. `hill_height` in a track's `.tres` file sets the height. Ground outside the loop also blends the track's own height to level land.
- Bridge (`Bridge`): one old stone overpass per track, at `bridge_at` (share of the lap, negative = none). `TrackView` raises the ground on both sides to its deck. Trees and houses keep away from it. Put it where the grade is small, because it is built level.
- Grass: `grass.gdshaderinc` is shared by the ground and the road edge, so they match. Texture Grass004 (ambientCG) in two sizes, with drier and greener areas from the cloud noise image.
- Close to the road (`Roadside`), for a sense of speed: about 14,000 grass tufts, visible to 60 m, flowers in patches (`flower_count`), small stones (`roadside_stone_count`) and stretches of wooden fence 4.6 m from the centre line. Flower kinds are in `TrackZone.FLOWERS`, in the order of the picture; the first four are the wild flowers outside the stretches. The tuft picture is made by `tools/make_grass_tuft.gd`, the flowers by `tools/make_flowers.gd`. Fences have their own random seed, so changing the amount of grass does not move them.
- Each test track has its own mood, set in its `.tres` file: Flat Mile is a clear summer day (flowers, hay bales, sheep), Rolling Mile is autumn (`autumn`, `falling_leaves`), Climb Mile is evening (`evening`: low sun, lit street lamps and windows).
- Chalk drawings (`ChalkDrawings`): 30 small pastel pictures, as if children made them (flower, cupcake, bike, cat, rainbow, hopscotch and so on), at most two per mile (`chalk_spacing` in a track, the default for all), about one every 90 s. The places are always the same for a track, spaced evenly between two passes of the chalk message. Every place shows the next picture each time the rider comes by, so all are seen before one comes back, also in the next ride (`next_drawing` in `user://settings.json`, saved with the ride). They are in the left lane, because the rider hides the right one, and more than twice as long as wide, or they look flat from the bike. Only the one ahead exists, as one small mesh. `tools/make_chalk_drawings.gd` draws them all into one picture; to add one, add its name to `NAMES` and a function with that name to the tool.
  - They replaced patches, worn spots, stains and tire marks (version 1.11 only): the user found these well made, but drawings more cheerful. Do not bring blemishes back.
- `RoadChalk` holds what drawings and messages share: the free places (not at junctions, under the bridge, near the start line or in bends tighter than 40 m), the look, and `lay`, which makes a mesh that follows the asphalt exactly: the road is flat between two samples, so there is a row of points at each of them. The shader moves it 0.4% towards the camera so the road never hides it. In the evening chalk gets some light of its own, or the low sun on the asphalt outshines it.
- Chalk messages (`ChalkMessage`): one per ride, so it stays special. It is near the end of the highest climb of the lap (15% of its height below the top, at most 20 m), or at 80% of the lap on a flat track, and gone once the rider has passed it. The seven messages take turns (`next_message` in `user://settings.json`), and those about climbing are left out on flat tracks. `tools/make_chalk.gd` draws them with letters of our own; the shader leaves chalk out between the stones of the asphalt. The letters are stretched along the road, or they cannot be read from the bike.
  - Short phrases have no copyright in the USA (Copyright Office, Circular 33), but they can be trademarks. Left out for that reason, although the user suggested them: "Grip it and rip it" (registered for the golfer John Daly, who has written to others about it) and "Live to ride, ride to live" (a motto of Harley-Davidson on its products, and registered by others). "Don't buy upgrades, ride up grades" is used: no trademark was found, and it is generally credited to Eddy Merckx, whose name is not on the road. Check a new phrase the same way.
- Hot air balloons (`Balloons`): one per 230 m of road (`balloon_spacing`), 220 to 540 m ahead of a place on the road and at least 150 m from any road, in 8 pairs of colors and 5 patterns drawn by the shader, with nothing written on them. They drift slowly and glow from the burner in the evening. One draw call for the whole track.
- A chalk drawing costs less than 0.1 ms while it is near, and up to 0.3 ms in view 3 (GT 1030, 2560x1440, 29 December 2026). Message and balloons (with the marks of version 1.11) cost about 0.01 ms per frame, 0.1 to 0.2 ms at the message and 0.9 ms there in view 3, where a frame takes 12 ms (GT 1030, 2560x1440, 29 December 2026, with and without them in the same run).
- Rocks (`RockMesh`): 4 shapes, 1,280 triangles, or 80 for roadside stones. Fences and bales use `PropMesh` (textured boxes and posts).
- Leaves (`AutumnLeaves`): 900 falling around the camera, and patches of 6 lying on the road and grass near trees. `autumn` also colors the crowns and thins them (`BARE` in `trees.gd`), which is what keeps Rolling Mile above 60 fps.
- Light and fog (`Daylight`, `RoadFog`): a thin haze everywhere, plus `fog_banks` that the rider passes through, never at the start line. The Mobile renderer has no volumetric fog, so a bank is ordinary fog that gets thicker plus a few drifting mist sheets.
- Street lamps (`StreetLamps`): every 26 m in the evening, only near houses by day. The Mobile renderer allows few lights per object and the road is one mesh, so the light on the road is a drawn glow; one real light follows the rider and lights only the rider.
- Birds (`Birds`): `bird_groups` sit by the road and fly up across it when the rider comes within 13 m, and are back for the next lap; `bird_flocks` circle in the sky.
- Fields (`Countryside`): `hay_bale_count`, `sheep_count`, `cow_count`. Cows stand 12 to 24 m from the centre line. Animals are realistic CC0 models by Mint (AI-generated, `models/animals/SOURCE.txt`): Simmental and Holstein cows, a Charolais bull in every third herd, white and black-faced sheep; one breed per herd. `tools/convert_animals.gd` gives them their real size, makes the grazing pose by bending the neck, and saves 10,000 triangles with lighter levels that Godot picks by size on the screen. All animals of a track together cost about 0.04 ms. Power lines were removed in version 1.15: the user found them sad.
- The ground and road are drawn last (`TrackView.DRAW_LAST`), so hidden parts cost nothing: saves about 0.4 ms.
- Anything moving in a shader must repeat a whole number of times per hour, because shader `TIME` restarts every hour. Flat pictures seen at a shallow angle (fallen leaves) need a mipmap bias and stronger alpha, or they vanish.
- In headless tests a MultiMesh does not give back its transforms. Keep the places in an array (`placed`, `fence`, `tufts`) for tests to read.
- `BikeModel`: bike and rider, at most 1.56 m high and 1.72 m long, because the camera framing depends on it. The rider and most of the frame are CC0 models by Mint (`models/rider/SOURCE.txt`), changed by `tools/convert_rider.gd`: a leaner body with longer legs, our own joints and skin weights (the elbows of the free skeleton were 10 cm too low), and a painted team kit in orange, teal and white. **No brand names or logos** on kit or bike. Wheels, cranks, chain, bottles and the lower part of the frame are built in code with `SmoothMesh`, because the bike model was one solid piece.
  - The rider (19,588 triangles) is one mesh on a `Skeleton3D` whose bones all stand on their own, so `BikeModel` puts each one in place directly: `LEAN` sets the back, the arms reach to `WRIST`, the legs follow the pedals and stop when power is zero. Half bones at shoulders, elbows, hips and knees make half the turn, which keeps the bends round. Near the middle line both legs share the skin, or it is pulled apart while pedaling.
  - Costs about 0.14 ms more per frame than the earlier rider built in code (28 December 2026, both measured in turns, view 1): Flat Mile 73.5 fps, Rolling Mile 71.4, Climb Mile 75.7.
  - Colors of the kit are in `kit`, `_jersey` and `_helmet` of the converter, by place on the standing body; roughness is in the alpha of the picture (`shaders/painted.gdshader`). The converter needs the downloaded files, kept in `D:\Github\SpokeRealms_sources\rider` (the rider with a skeleton is free only once per visitor); add `draft` for a quick try with small pictures.
- Road (`RoadSurface`, `shaders/road.gdshader`): each track picks a texture with `road_texture` in its `.tres` file. Flat Mile uses `asphalt_pit_lane` (new, dark; Poly Haven), Rolling Mile uses `asphalt_031` (older, visible stones, the default; ambientCG), Climb Mile uses `asphalt_020l` (clean gray; ambientCG). To add one, put its maps in `textures/road/<name>/`, then list it in `RoadSurface.TEXTURES` and in the `road_texture` choices of `TrackData`. The shader mixes two turned copies so it does not visibly repeat, and draws the lines, wheel tracks, gravel edge and fade into the grass. Every pattern repeats a whole number of times per lap, so the start line has no seam. Keep it that way.
- Clouds (`Clouds`, `shaders/clouds.gdshader`): low puffy and high thin layers drifting at different speeds, drawn from one Perlin noise image made in advance by `tools/make_cloud_noise.gd`. Each track sets `cloud_amount` (0 to 1, share of the sky covered) in its `.tres` file: Flat 0.25, Rolling 0.4, Climb 0.6. They are on a dome around the camera, not in the sky shader, because a moving sky makes Godot recalculate the ambient light every frame. Drift is a whole number of images per hour, because shader `TIME` restarts every hour. Clouds do not cast shadows on the ground.
- Use only CC0 or similarly free assets, and put a `SOURCE.txt` or license file next to each.
- Textures import as VRAM compressed with mipmaps. For the iPad export, also turn on ETC2/ASTC import in the project settings.
- Icon (`icon.svg`): a hexagon wheel, with the sun as the hub and its rays as the spokes. Title image (`images/title.png`) in the same style, shown while Godot starts and in the README; `tools/make_title_image.gd` makes it from `images/title_background.svg` and the rider of the game, so run it again after changing the rider.
- Start and finish line (`StartMarker`): a semi-transparent hexagon that stands on one corner on the road and turns around that point, once every 8 s, with the spokes and sun of the icon. The rider goes through it.
- Finish of a lap (`FinishShow`, on every track): a bell 100 m before the line; at the line a fanfare and three pairs of confetti cannons 15, 27 and 39 m past it, under strings of pennants (`EventProps.garland`). Never at the start of a ride. The pairs fire 0, 1 and 2 s after the line, made for 9 m/s (20 mph, the user's usual speed): cannons at the line itself would be behind the camera before the paper opens. On a one-way track the cannons are at the start, where the rider goes on.
  - `shaders/confetti.gdshader` calculates every piece from the time since the shot, so paper costs nothing while none flies; after 14 s it is gone. It is drawn for the first 10 frames of a ride, too small to see, so its shaders are ready behind the loading text. At the finish it costs about 0.25 ms per frame together with the pennants, slowest frame 13.9 ms (GT 1030, 2560x1440, 29 December 2026, Flat Mile and Climb Mile, all views).
- Performance on the GT 1030 at 2560x1440 with the cap off, over a whole lap, all three views: Flat Mile 77 to 78 fps (worst frame 16.2 ms), Climb Mile and Rolling Mile about 71 since they have stretches (16.7 and 16.4 ms). GPS tracks 74 to 80 fps while sections load, with 3 to 7 single frames in 40 s between 17 and 24 ms. The limit for 60 fps is 16.7 ms, so this is as full as a track can be; the ground for any road shape costs about 1 ms more than the old rings. Trees close to the road are the main cost (about 4 of 12 ms, 6 ms where a crown fills the screen); shadows about 1 ms (2048 shadow map), clouds 0.4, fog 0.25, firs 0.25, rocks 0.1, and all other small details together about 0.5. So small details are nearly free, and more big crowns are not. Measure one track at a time with nothing else running, and repeat a surprising result.
- The asphalt is a large part of a frame, mostly because of its noise. `road.gdshaderinc` leaves out the noise for worn paint and gravel where there is no paint or edge, with exactly the same picture. That saved about 0.7 ms on average on Morning Ride (12.9 ms instead of 13.6, 29 December 2026; slowest places 16.1 ms in view 1 and 16.7 ms in view 3). The other tracks were not measured again, so the numbers above are from before.

## Sound
- `BikeSound` plays three layers. Tires: volume proportional to speed, full at 14 m/s. Wind: grows with the square of the speed, full at 20 m/s. Freewheel: only while power is zero, 24 clicks per wheel turn.
- The freewheel has 7 loops, each with twice as many clicks per second as the one before, so the pitch of a loop never changes by more than about 1.4 times.
- Pausing fades the sound out. `BikeSound` keeps running while the game is paused, to do this.
- `GameSound` holds the audio buses (`default_bus_layout.tres`) and the volume choices. Every new effect must use the bus `GameSound.EFFECTS`. A limiter on the Master bus prevents distortion.
- `Music` belongs to `main.gd`, so it goes on between menu screens. Menus: Sunset Plains. Riding: `music` in a track's `.tres` file, Pure Raceway by default (twice the 160 BPM part, once the 175 BPM part), Midnight Cruiser on Rolling Mile and on converted tracks with the autumn mood. It starts with the clock and fades out when paused. It has its own bus and volume setting, and is 7 to 12 dB quieter than the other sounds.
- Music that repeats without a gap must be OGG or WAV, because MP3 adds a pause. Pieces are listed in `Music.RIDING`. After adding a sound file, run Godot once with `--headless --import`, because `play.bat` does not import. Git ignores WAV files in `sounds/music/` because of their size; Windows can convert them to MP3 with its own `MediaTranscoder`; sources are in `sounds/music/SOURCE.txt`.
- `NatureSound`: birdsong (softer in the evening) and wind in the grass everywhere. From their own places: mooing and bleating (one animal within 65 m every 2.5 to 7 s), herd bells at the nearest herd, wings when a group of birds flies up, and a whoosh at trees near the road and at both walls of the bridge.
- The whoosh starts 0.3 s before the rider is beside the object, so it is loudest there. Above 5 m/s only, and at most one tree every 0.35 s.
- No Doppler effect: at riding speed it is only about 3%, and the jump to the start of a one-way track would make a false note.
- `tools/make_sounds.gd` makes the files in `sounds/bike/` and `sounds/nature/` from BigSoundBank recordings (CC0) and generated noise. Loops need `edit/loop_mode=2` in their `.import` file.
- Sound costs no measurable frame time, and 12 cows about 0.05 ms.
- Frame rates of the same scene can differ by about 7 fps between runs, so compare two versions within one run. Mountain Road gave 66 to 71 fps, with short stretches just above 16.7 ms, also without cows.
- `sounds/finish/` (bell, fanfare, cannon) is calculated by `tools/make_finish_sounds.gd`, without recordings. The fanfare is our own short tune. Well-known ones such as the "Charge" of stadiums may be protected.
- Sounds that belong to a place must be mono, on an `AudioStreamPlayer3D`, so they move from ear to ear.

## Sensors
- `BleSensors` belongs to `main.gd`, so the connection stays between screens and while paused. It uses the GDBLE 0.6.0 plugin (MIT, `addons/gdble/`, libraries for Windows and Mac; no iPad version exists).
- One sensor of each kind is paired. It is saved in `user://sensors.json`, connects by itself at every start, and again when it is lost. Bluetooth is not used at all until something is paired or "Pair" is pressed.
- `SensorData` reads the public data formats, also of power meters with cadence.
- Power meter: if one is paired when a ride starts, `SensorPowerSource` gives the power for the whole ride, also while there is no signal (0 W, "--" on the HUD) and in debug mode, so a ride never mixes measured and keyboard power. To ride with the keyboard, unpair it and use debug mode. Cadence comes from the same meter.
- Checked with the user's Polar H10: one value per second, connected about 6 s after the start, also while a phone uses it.
- GDBLE cannot register `disconnect()` and `is_connected()` of `BleDevice`, because Godot's `Object` has them. This gives two harmless errors at every start. Use `disconnect_device()` of the manager.
- A separate small test program is in `D:\Github\SensorTest`, with a version for the Mac.

## PowerTester
- `power_tester/` is a separate Godot project (own `project.godot`, version and launch files) to compare power meters: it connects to all it finds, shows power and cadence, and writes one line per second to `power_tester/recordings/` (ignored by Git). Godot skips it when it imports the game, because it has its own `project.godot`. Changing it does not raise the version of the game.
- It has its own copy of `addons/gdble/`. Git stores the same file only once; update both together.
- First use: the user's Bowflex C6 ("IC Bike", power estimated from cadence and resistance, much too high at high cadence according to the user) against the Assioma pedals, for a post on the Zwift forum. Later also a Zwift bike with a real power meter.
- It also reads the fitness machine format (0x1826, 0x2AD2), which the game does not, because the C6 is reported to send power only that way.
- Test: `Godot --headless --path power_tester --script res://tests/test_power_tester.gd`. Without power meters: `start_windows.bat -- --demo`.

## Log
- `GameLog` writes `user://logs/game_<date>.log` (on a Mac `~/Library/Application Support/Godot/app_userdata/SpokeRealms/logs/`, on Windows `%APPDATA%\Godot\app_userdata\SpokeRealms\logs\`) and keeps the newest 10. Read the newest one first when something goes wrong. A file that does not end with "closed normally" is from a crash or a force quit.
- Use `GameLog.write(area, text)`. It does nothing unless the game itself was started, so tests are quiet; a test that wants a log sets `log_folder` of `main.tscn` to a temporary folder. Errors and warnings of Godot and the plugins are added by themselves.
- `LogMonitor` writes the computer, graphics and window details at the start. During a ride, every 10 s: frame rate, graphics card time, memory, ride, and the state and values of paired sensors. Frames over 50 ms are listed one by one. Slow frames behind the "Loading" text are in the line "ride is smooth after", with the number of shader pipelines compiled. Another thread writes "NOT RESPONDING" when the game stands still for 5 s.
- `BleSensors` logs every step and error of a connection, and the first value of each sensor with its bytes. Other people's devices are left out, except cycling sensors found in a search.

## Controls
- Power comes only from the power meter. The keyboard can set it only in debug mode, for testing. Touch is for menus: selecting a track, starting and ending a ride. Ending a ride by touch still needs a design, since the ride has no buttons.
- Up / Down (debug mode only): power +10 / -10 W (holding repeats). Range 0 to 1000 W, starts at 0.
- Space (hold): brake, 200 N.
- 1 / 2 / 3: camera view (a touch menu may come later).
- Esc: pause and ask to leave the ride. Esc again resumes.

## Camera
- Views: 1 = behind and above the rider (default), 2 = much closer, 3 = first person. In 1 and 2 the whole rider is visible, below the middle of the screen.
- The horizon stays level so the rider can see grades. A camera that tilts fully with the road makes every hill look flat.
- Beyond a 6% grade the camera follows half of the extra slope (`LEVEL_UP_TO` and `STEEP_FOLLOW` in `follow_camera.gd`).
- Roadside objects stand truly vertical, not square to the road, as a level reference.

## Units
- All calculations, simulation code and saved data use SI units (m, s, m/s, W, N). Saved field names carry the unit, for example `distance_m`.
- Miles, mph, feet, km and km/h exist only for display. Convert only through `Units` (`scripts/units.gd`), at the moment of showing a value.

## Tracks
- The three test tracks are closed circles in plan view, radius about 256 m, rail length L = 1609.344 m (1 mile). Tracks from GPS files have any shape and length.
- A track with `is_loop = false` is one way: at the finish the rider goes back to the start at the same speed, behind a short fade to black (`Ride.fade_at`). Each run counts as a lap.
- `s` = distance along the rail within the lap, `sin_slope = dz/ds`.
- Physics uses `s` only, never positions measured from the mesh. Place the bike with `progress_ratio = s / L`.
- **Grade** means rise / horizontal distance (20% = 20 m up per 100 m horizontal). Always show grades this way. It is the tangent, not `sin_slope`: 20% is `sin_slope` 0.196, and 7% is 4.0 degrees. Zwift does not publish its formula, but its numbers fit the same definition. Convert with `TrackData.grade_from_sin` and `sin_from_grade`.
- **No track may exceed a 20% grade** (`TrackData.MAX_GRADE`). `TrackLibrary` refuses steeper tracks. This is a comfort limit: with F_max = 300 N the bike can start from rest on up to about 41%, but at 20% and 200 W it climbs at only 1.3 m/s.
- Shapes are scripts that extend `TrackData`; a track is a `.tres` file using one of them, so more tracks of the same shape need no new code.
  - `SineTrack`: `sin_slope(s) = A * cos(2*PI*s/L)`, `height(s) = (A*L/(2*PI)) * sin(2*PI*s/L)`. Rolling Mile has A = 0.05 (about +/-12.8 m, 25.6 m climb per lap); Flat Mile has A = 0.
  - `GaussianTrack`: `height(s) = H * exp(-(s - L/2)^2 / (2*w^2))`, steepest at distance w from the top. Climb Mile has a 20% steepest grade and w = 180 m, so H = 58.2 m.

### Tracks from GPS files
- `GpxConverter` (`tools/gpx_converter.gd`) makes a `RouteTrack`: points about 2 m apart, and heights as a cubic B-spline, so height and slope are exactly smooth. Names, times and the place on Earth in the file are never used.
- Files without heights are refused, and so are routes that stay steeper than 20% after smoothing heights over up to 400 m.
- Finish and start within 300 m are joined with a spline into a loop; otherwise the track is one way.
- Positions: strong smoothing (24 m) where the road runs evenly, light (8 m) at real bends, then the line is followed by a "bike" that cannot turn tighter than 9 m. Without the strong smoothing, GPS noise leaves false bends of 10 m radius.
- `--laps average` (`GpxLaps`) makes one lap from a recording of several, in one or both directions, and leaves out the way to the loop, detours and a height that is frozen at the start. The position is the median per direction, then the middle of both directions, so the line is the middle of the road. Heights come from differences between neighbouring places, so sensor drift does no harm. A sensor that reacts late shows as a shift between the directions, and is corrected (20 m on University Loop).
- University Loop: the user's own recording (7.8 laps clockwise, 2.0 back), made with `convert_gpx.bat gps_tracks\SUNY_Ride.gpx "University Loop" --laps average --turn counterclockwise --mood autumn --public yes`. 4.85 km (3.01 miles), 44 m of climb per lap, steepest 8.9%. Tests of the scenery check every section of long tracks.
- `--from`, `--to` and `--skip` use only part of a ride, in minutes after its first point, stops included. After a skipped part the heights go on from where they were, because sensors drift during a stop.
- Road used twice: if a one-way track runs back over the same road for more than 300 m, `GpxConverter` gives both directions exactly the same line and heights, and lets the ride end at the start line. `RoadLine.is_repeated` marks the second pass: it is not drawn, nothing is placed beside it, and `nearest` always gives the first pass. A one-way track can have one such stretch, `--loop turn` any number.
- Skyuka Climb: the user's own recording, made with `convert_gpx.bat gps_tracks\Skyuka_Mountain_Saluda_NC_.gpx "Skyuka Climb" --from 39 --to 165 --skip 89.2-124.12 --loop no --public yes`. The skipped part is a photo stop and a kilometre down and back up. 19.6 km (12.2 miles), 624 m of climb, steepest 15.7%, first and last 1.8 km on the same road. One way, because a loop would need a U-turn at the bottom.
- `--loop turn`: the ride comes back to its start on the same road. The end of that road becomes a turning circle (12 m radius, counterclockwise) whose far side is where the ride turned, so the track is a loop. Shared road counts from 150 m. `--start <min>` sets the start line on a loop.
- `--with <file.gpx>`: another recording of the same ride. Matched by the clock, it moves the line sideways to the middle of both; heights come from the first file only.
- Junctions (`Junction`, found by `RoadLine`): where two parts of the road join, part or cross at about the same height, both strips are left out and one piece of asphalt is drawn. Its edge is the outline of both roads with every corner between them replaced by a spline over 7 m to each side. Purely visual: the rail stays as it is, and the asphalt has its height on both centre lines. Its mesh has three materials: asphalt of one road, both where they fade into each other, and grass. Drawing both costs twice as much, so that strip is kept narrow (with both everywhere, a frame took 28 ms). Small triangles only at curved edges. `Junction.prepare` runs on other processor cores while the track is built; Morning Ride (four junctions) takes about 1.2 s longer to build on the GT 1030 PC. Dashes and wheel tracks stop where a rider could be on either road. The look itself is in `road.gdshaderinc`, shared with the road. Use `RoadLine.visible_distance` (or `TrackView.is_free`) to place things beside the road, so nothing stands on the wider corners. Four on Morning Ride, one on Skyuka Climb.
- Morning Ride: the user's own recording, made with `convert_gpx.bat gps_tracks\morning_ride\Afternoon_Mountain_Bike_Ride_Strava.gpx "Morning Ride" --with gps_tracks\morning_ride\activity_25537061334.gpx --from 1.1 --to 6.217 --start 2.283 --loop turn --smooth 5 --public yes`. 2.22 km (1.38 miles), 16 m of climb, steepest 4.0%. Two loops joined by road that is ridden both ways, turning circle in the west. No bridge, because no place is level and free enough. Only the loop itself is used; keep the way to and from it out. Two zones with fewer trees and `fog_banks = 0` were set by hand afterwards in the `.tres` file (converting again loses them): with them the slowest places take 16.0 ms in view 1 and 16.5 ms in view 3 (GT 1030, 2560x1440), without them 17.5 ms.
- Which file to use, from three recordings of that ride: Strava on an iPhone is best (a point every second, heights equal on the way out and back, so probably from a map). Garmin watch: second best and useful with `--with` (a different GPS, but up to 70 m between points, heights up to 3 m different at one place). Polar app on the same iPhone: not used (all heights 0, a third of the points repeated, sideways jumps, and no new information next to Strava).
- Tracks are saved in `tracks/local/`, or in `tracks/` with `--public yes`. Git ignores that folder and `gps_tracks/`, because GPS files from the web often may not be passed on: cyclingdestination.cc, for example, states no license (checked December 2026). Move a track to `tracks/` only if we may publish it. Tests load only `tracks/`.
- `RoadLine`: the road as evenly spaced samples, with a fast search for the nearest road. Use it (or `TrackView.along_road`, `road_distance`, `is_free`) for all placing; never assume a circle.
- `Terrain`: the ground for any road, in square tiles that get finer near the road, plus a strip that joins the asphalt. Between two roads the ground is a mix of their heights.
- Tracks longer than 2 km are built in sections of about 500 m (`TrackSection`) by another processor core, shortly before the rider arrives (`SectionLoader`). While it runs, nothing else may change the terrain data. New scenery must stay inside its own section and use `part.key` in its random seed.
- Never only wait for a task that makes meshes: it hands them to the `RenderingServer`, which can need the main thread, so both wait forever. `SectionLoader.finish` calls `RenderingServer.force_sync()` while it waits. Before that, leaving or closing a long track while a section was being built froze the game.
- Loading: about 3 s, and 7 s for a 47 km route, with "Loading" on the screen.
- `LoadingCover` stays over a new ride until 8 frames in a row take at most 40 ms, or 5 s after the first drawn frame. Meanwhile `Ride.is_covered` holds the bike and the clock; keys and Esc work, and power counts from the moment the cover is gone. It only measures time between frames and never waits for a drawn one.
- Tips on the loading screen: `tips.txt` in the project folder, one per line, at most 70 characters, `#` for notes. `LoadingTips` shows the next one at each ride; `next_tip` in `user://settings.json` remembers it between starts. With a tip the cover stays at least 3 s (`LoadingCover.LEAST_TIME`), because the Mac mini loads in less than 1 s. Change a tip when what it describes changes. An exported version needs `*.txt` in its export filter.
- Why: Godot compiles about 50 to 65 shader pipelines while the first frame is drawn. On the GT 1030 (28 December 2026) that frame took 930 ms with empty caches, 250 to 300 ms with the caches of the driver, and 50 ms for a second ride in the same game, when nothing had to be compiled. Later in the lap and in the other views at most 5 more are compiled, in the background, without a slow frame, so nothing has to be drawn in advance. The cover costs 0.15 to 0.2 s.
- Known limit: on very steep hairpin roads the banks between the roads are nearly cliffs.

## Physics
Point mass on a rail. State: total distance `s` and speed `v`.

```
m = 80         c_roll = 0.0025   c_drag = 0.3         # c_drag is CdA (drag area), m^2
rho = 1.225    g = 9.81          F_max = 300          # N

sin_a = sin_slope(fmod(s, L))
cos_a = sqrt(1 - sin_a^2)
drive = min(F_max, power / max(v, 1e-6))
dv/dt = (drive - 0.5*rho*c_drag*v^2 - brake) / m - g*(sin_a + c_roll*cos_a)
ds/dt = v
```

- The mass is rider and bike together, and it is the same for everyone on purpose: lap times must be reproducible and depend only on power. Do not add a weight setting. (Weight may matter again in multiplayer.)
- These are rounded values. The originals, fitted to the author's GPS ride data, were m = 87.61159 and CdA = 0.3086613; `artifacts/bike_physics.hpp` still has them.
- If a physics value changes, recalculate the acceptance times independently of the game code.
- Fixed-step RK4 at 120 Hz (set physics ticks per second to 120).
- Clamp `v >= 0`, including in the RK4 intermediate stages. The bike never rolls backwards.
- Keep physics in its own script with no scene dependencies, using 64-bit floats (not Vector2/Vector3).
- Interpolate the bike's visual position between physics ticks.

## Laps and statistics
- The clock starts at the first non-zero power after the track loads, then keeps running while coasting or stopped.
- A lap ends each time `s` passes a multiple of L. Interpolate within the tick for the lap time. Unfinished laps are not lap times.
- Lap 1 is a standing start and has its own best time. "Best lap" covers lap 2 onward.
- Average power can include or leave out zero power. Power below `ZERO_POWER_THRESHOLD` (0.01 W, in `ride_stats.gd`) counts as zero; adjust it once we know how noisy real power meters are. Save both averages with every ride.
- Average speed includes stopped time after the clock starts.
- Per ride, save: date, duration, distance, both average powers, average speed, lap times, and average and highest heart rate if a strap was connected (only over the time the heart rate was known). Rides that never moved are not saved.
- `RideRecorder` writes `user://rides/<track id>_<date>.csv` during the ride, one line per second: `time_s, distance_m, speed_mps, power_w` (average of that second)`, heart_rate_bpm, cadence_rpm, grade_percent, fps`. Unknown values are empty; power is empty while the meter has no signal, and counts as 0 in the curve. Each line is on disk at once. The ride in the JSON file names it in `seconds_file`.
- `PowerCurve`: highest average power for fixed lengths from 1 s to 4 h, from the seconds above. Saved with the ride as `power_curve_w`, with `power_source` (`power_meter` or `keyboard`). The best of earlier rides is over all tracks, and only over rides with the same source, so keyboard power never counts as a record. Rides saved before this was added have no curve.
- **Only rides with a power meter count**: history, best laps, max power, power curves and FTP leave out keyboard rides, except in debug mode (`RideStorage.with_keyboard_rides`). Rides without a `power_source` are from before power meters, so they are keyboard rides. They always stay in the files: `add_ride` reads the file without the filter.
- FTP (functional threshold power) is about the highest power a rider can hold for an hour. `PowerCurve.ftp` uses the usual estimate: 95% of the best 20-minute average (the highest one, not a 95th percentile), over all rides. It is not saved, because it follows from the power curve. The real share differs per rider, roughly 86 to 96%, so call it an estimate.
- Save per track as JSON in `user://rides/<track id>.json`; settings are in `user://settings.json`.

## Code structure
- Power input sits behind a small interface (`PowerSource`: `get_power()`, `is_connected_to_sensor()`), with one implementation for the keyboard and one for the power meter. `SensorPowerSource` takes the power from `BleSensors`.
- Separate scripts for physics, track data, statistics, storage and each screen. `main.gd` switches screens and keeps only one loaded.
- Tracks are `.tres` files in `tracks/`. Never change a track's `id` once rides are saved, because it names the history file.

## Acceptance test
Write a headless test of the physics. On Rolling Mile at a constant 200 W, no brake, from rest:
- Lap 1: 194.55 s
- Lap 2 and lap 3: 190.62 s each

Pass if within 0.1 s.

## How to work
Build in these steps. After each, stop, tell me what to check, and suggest a Git commit.
1. Physics script and headless test.
2. Track, bike, follow camera, keyboard power, basic HUD.
3. Lap timing and saving.
4. Selection and details screens with the hexagon theme.
5. Simple scenery and polish.
