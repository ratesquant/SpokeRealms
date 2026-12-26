# SpokeRealms

## What this is
A free, single-player, offline cycling game. The rider's power moves a bike along a fixed rail. The user picks a track and rides it (like choosing a course in a racing game). No open world: only one track is loaded at a time. It must be light on the computer.

- Engine: Godot 4, Mobile renderer, GDScript. An empty project already exists.
- Targets: Windows first, then macOS and iPad. Support mouse and touch.
- Frame cap: 60 fps.
- Later (not now): Bluetooth power meter (service 0x1818, characteristic 0x2A63) and heart rate strap (0x180D, 0x2A37).

## Scope of this first test version
One circular track, keyboard power, a track selection screen, a track details screen and saved ride history.

## Screens
1. **Track selection**: tabs across the top ("Flat", "Rolling", "Climbs"). Each tab shows a grid of hexagon track tiles. For now there is one track, under "Rolling". Other tabs say "Coming soon".
2. **Track details** (opens on clicking a tile): name, length, max grade, total climb, elevation profile, best lap, best standing-start lap, ride history, "Ride" and "Back" buttons.
3. **Ride**: 3D view with a follow camera. HUD shows power (W), speed (mph), grade (%), current lap time, last lap, best lap, lap number, distance (miles). "End ride" button (Esc) saves and returns to details.

## Visual style
- Hexagons with a **flat side on top** (flat-topped) for tiles, buttons and HUD panels.
- Teal is dominant. Suggested colors (adjustable):
  - Teal `#0F8B8D` (backgrounds, main panels)
  - Yellow `#F2C14E` (highlights, best times)
  - Orange `#F07D2E` (primary buttons, selection)
  - Light gray `#E6E8EA` (text on dark, cards)
  - Dark gray `#2B2F33` (text on light, road)
- Simple low-poly scenery. A box is fine for the bike at first. Use MultiMeshInstance3D for repeated objects.

## Controls
- Up / Down: power +10 / -10 W (holding repeats). Range 0 to 1000 W, starts at 0.
- Space (hold): brake, 200 N.
- Esc: end ride.

## Track
- Closed circle, rail length L = 1609.344 m (1 mile), one sine period per lap.
- `s` = distance along the rail within the lap, `sin_slope = dz/ds`.
- `sin_slope(s) = 0.05 * cos(2*PI*s/L)` (max grade 5%)
- `height(s) = (0.05*L/(2*PI)) * sin(2*PI*s/L)` (about +/-12.8 m, 25.6 m climb per lap)
- Plan view is a circle of radius about 256 m. Physics uses `s` only, never positions measured from the mesh. Place the bike with `progress_ratio = s / L`.
- Store track definitions as data so more tracks can be added without new code.

## Physics
Point mass on a rail. State: total distance `s` and speed `v`.

```
m = 87.61159   c_roll = 0.0025   c_drag = 0.3086613   # c_drag is CdA, m^2
rho = 1.225    g = 9.81          F_max = 300          # N

sin_a = sin_slope(fmod(s, L))
cos_a = sqrt(1 - sin_a^2)
drive = min(F_max, power / max(v, 1e-6))
dv/dt = (drive - 0.5*rho*c_drag*v^2 - brake) / m - g*(sin_a + c_roll*cos_a)
ds/dt = v
```

- Fixed-step RK4 at 120 Hz (set physics ticks per second to 120).
- Clamp `v >= 0`, including in the RK4 intermediate stages. The bike never rolls backwards.
- Keep physics in its own script with no scene dependencies, using 64-bit floats (not Vector2/Vector3).
- Interpolate the bike's visual position between physics ticks.

## Laps and statistics
- A lap ends each time `s` passes a multiple of L. Interpolate within the tick for the lap time.
- Lap 1 is a standing start and has its own best time. "Best lap" covers lap 2 onward.
- Per ride, save: date, duration, distance, average power, average speed, lap times.
- Save per track as JSON under `user://`. Show distance in miles and speed in mph; use SI units internally.

## Code structure
- Power input sits behind a small interface (`get_power()`, `is_connected_to_sensor()`), with a keyboard implementation now and Bluetooth later.
- Separate scripts for physics, track data, statistics storage and each screen.

## Acceptance test
Write a headless test of the physics. At a constant 200 W, no brake, from rest:
- Lap 1: 200.83 s
- Lap 2 and lap 3: 197.08 s each

Pass if within 0.1 s.

## How to work
Build in these steps. After each, stop, tell me what to check, and suggest a Git commit.
1. Physics script and headless test.
2. Track, bike, follow camera, keyboard power, basic HUD.
3. Lap timing and saving.
4. Selection and details screens with the hexagon theme.
5. Simple scenery and polish.
