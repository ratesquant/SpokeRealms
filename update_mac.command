#!/bin/bash
# Gets the latest version of the game from GitHub and starts it. Double-click it, or:
# ./update_mac.command [--fullscreen]
# Without internet it starts the version you have. It never overwrites your own changes.
# What git and Godot say goes to logs/update_download.log and logs/update_import.log, and is shown
# only if something fails. (Godot names a few harmless errors of the Bluetooth plugin every time.)
project="$(cd "$(dirname "$0")" && pwd)"
godot="$(dirname "$project")/Godot.app/Contents/MacOS/Godot"
stamp="$project/.godot/imported_version.txt"
logs="$project/logs"
mkdir -p "$logs"
touch "$logs/.gdignore"  # Godot must not import what is in there

# The download can replace this file, so start it again afterwards.
if [ -z "$SPOKEREALMS_PULLED" ]; then
	export SPOKEREALMS_PULLED=1
	echo "Getting the latest version..."
	if ! git -C "$project" pull --ff-only > "$logs/update_download.log" 2>&1; then
		cat "$logs/update_download.log"
		echo
		echo "COULD NOT UPDATE, see the message above. Starting the version you have."
		sleep 8
	fi
	exec /bin/bash "$project/$(basename "$0")" "$@"
fi

# New pictures, sounds and scripts have to be imported before the game can use them.
# play_mac.command explains what to do if Godot is missing.
version="$(git -C "$project" rev-parse HEAD)"
if [ -x "$godot" ] && { [ -z "$version" ] || [ "$version" != "$(cat "$stamp" 2>/dev/null)" ]; }; then
	echo "Preparing new files, this can take a minute or two..."
	if "$godot" --headless --path "$project" --import > "$logs/update_import.log" 2>&1; then
		echo "$version" > "$stamp"
	else
		grep "ERROR" "$logs/update_import.log"
		echo
		echo "PREPARING FAILED. The game may miss something. All messages: $logs/update_import.log"
		sleep 8
	fi
fi

exec /bin/bash "$project/play_mac.command" "$@"
