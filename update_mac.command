#!/bin/bash
# Gets the latest version of the game from GitHub and starts it. Double-click it, or:
# ./update_mac.command [--fullscreen]
# Without internet it starts the version you have. It never overwrites your own changes.
project="$(cd "$(dirname "$0")" && pwd)"
godot="$(dirname "$project")/Godot.app/Contents/MacOS/Godot"
stamp="$project/.godot/imported_version.txt"

# The download can replace this file, so start it again afterwards.
if [ -z "$SPOKEREALMS_PULLED" ]; then
	export SPOKEREALMS_PULLED=1
	echo "Getting the latest version..."
	if ! git -C "$project" pull --ff-only; then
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
	if "$godot" --headless --path "$project" --import; then
		echo "$version" > "$stamp"
	else
		echo
		echo "PREPARING FAILED, see the messages above. The game may miss something."
		sleep 8
	fi
fi

exec /bin/bash "$project/play_mac.command" "$@"
