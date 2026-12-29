#!/bin/bash
# For GitHub's computers: unpacks the ZIP file like a player does, starts the game without a
# window, and reads its log. Problems are shown as notes that everyone can read on GitHub.
# try.sh <Windows|macOS>
set -Eeuo pipefail
trap 'echo "::error title=try.sh, line $LINENO::$BASH_COMMAND"' ERR
stop() { echo "::error title=$system::$1"; exit 1; }
system="$1"
place="$RUNNER_TEMP/player" && mkdir -p "$place"
if [ "$system" = Windows ]; then
	7z x -o"$place" build/*.zip > /dev/null
	game="$place/SpokeRealms $VERSION/SpokeRealms.exe"
	data="$APPDATA/Godot/app_userdata/SpokeRealms"
	ls "$place/SpokeRealms $VERSION" | grep -qi gdble || stop "the Bluetooth library is missing"
else
	ditto -x -k build/*.zip "$place"
	app="$place/SpokeRealms $VERSION/SpokeRealms.app"
	game="$app/Contents/MacOS/SpokeRealms"
	data="$HOME/Library/Application Support/Godot/app_userdata/SpokeRealms"
	codesign --verify --deep --strict --verbose=2 "$app" || stop "the signature is not right"
	codesign -d --entitlements - "$app"
	/usr/libexec/PlistBuddy -c "Print :NSBluetoothAlwaysUsageDescription" "$app/Contents/Info.plist" || stop "no Bluetooth text"
	/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$app/Contents/Info.plist"
	file "$game"
	find "$app" -name "*gdble*" | grep -q . || stop "the Bluetooth library is missing"
fi
rm -rf "$data/logs"
"$game" --headless --quit-after 600 > out.txt 2>&1 & pid=$!
for i in $(seq 90); do kill -0 $pid 2> /dev/null || break; sleep 1; done
if kill -0 $pid 2> /dev/null; then kill -9 $pid; cat out.txt; stop "the game did not end by itself"; fi
wait $pid || { cat out.txt; stop "the game ended with an error"; }
cat out.txt
log=$(ls "$data"/logs/game_*.log | tail -1)
cat "$log"
grep -q "version $VERSION" "$log" || stop "the log does not show version $VERSION"
grep -q "release build" "$log" || stop "not a release build"
grep -q "closed normally" "$log" || stop "the game did not close normally"
# Two known messages of the Bluetooth library are harmless, see addons/gdble/SOURCE.txt. After
# "closed normally" Godot reports the music that was still playing, which is harmless too.
problems=$(sed '/closed normally/q' out.txt | grep -E "ERROR|WARNING" | grep -v "already has member" || true)
if [ -n "$problems" ]; then stop "$(echo "$problems" | head -3 | tr '\n' ' ')"; fi
echo "::notice title=$system::the game starts and closes normally: $(grep -m1 "version $VERSION" "$log")"
