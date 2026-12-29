#!/bin/bash
# For GitHub's computers: exports the game and packs it into a ZIP file with its texts.
# build.sh <Windows|macOS> <name of the package>
set -Eeuo pipefail
trap 'echo "::error title=build.sh, line $LINENO::$BASH_COMMAND"' ERR
folder="SpokeRealms $VERSION"
mkdir -p "build/$folder" build/export
touch build/.gdignore
# Godot keeps converted tracks and does not notice when only their script has changed.
rm -rf .godot/exported
if [ "$1" = macOS ]; then
	# Apple Silicon needs its own texture format. It is not in project.godot, because it
	# would make every import on every computer take longer.
	sed -i '' 's|^\[rendering\]$|[rendering]\
\
textures/vram_compression/import_etc2_astc=true|' project.godot
	grep -q import_etc2_astc project.godot
fi
"$GODOT_BIN" --headless --path . --import
"$GODOT_BIN" --headless --path . --script res://tools/make_licenses.gd -- "build/$folder/Licenses.txt"
zip_name="SpokeRealms-$VERSION-$2.zip"
if [ "$1" = Windows ]; then
	"$GODOT_BIN" --headless --path . --export-release Windows "build/$folder/SpokeRealms.exe"
	cp "release/Read me first - Windows.txt" "build/$folder/Read me first.txt"
	(cd build && 7z a -tzip -mx=9 "$zip_name" "$folder" > /dev/null)
else
	"$GODOT_BIN" --headless --path . --export-release macOS build/export/game.zip
	ditto -x -k build/export/game.zip "build/$folder"
	cp "release/Read me first - Mac.txt" "build/$folder/Read me first.txt"
	# ditto keeps the signature and the right to run.
	ditto -c -k --keepParent "build/$folder" "build/$zip_name"
fi
# Everything the tracks say must also be in the exported game.
values() { "$GODOT_BIN" --headless "$@" --script "$PWD/tools/list_track_values.gd" 2> /dev/null | tr -d '\r' | grep '^VALUE'; }
values --path . > build/export/project.txt
values --main-pack "$(find "$PWD/build/$folder" -name "*.pck")" > build/export/game.txt
if ! diff build/export/project.txt build/export/game.txt; then
	echo "::error title=$1::the exported game has other values in its tracks"
	exit 1
fi
echo "$(wc -l < build/export/game.txt) track values are the same"
rm -rf build/export
ls -lR "build/$folder" | head -60
echo "::notice title=$1 package::$zip_name, $(($(wc -c < "build/$zip_name") / 1000000)) MB"
