#!/bin/bash
# For GitHub's computers: downloads Godot and the export templates and checks both.
# get_godot.sh <Windows|macOS> <editor file> <SHA-512 of it>
set -euo pipefail
sum_of() { if command -v sha512sum > /dev/null; then sha512sum "$1"; else shasum -a 512 "$1"; fi | tr -d '\\' | cut -d ' ' -f 1; }
get() {
	curl -fsSL --retry 3 -o "$1" "$GODOT/$1"
	if [ "$(sum_of "$1")" != "$2" ]; then echo "::error::$1 is not the file it should be"; exit 1; fi
}
mkdir -p "$RUNNER_TEMP/godot" && cd "$RUNNER_TEMP/godot"
get "$2" "$3"
get Godot_v4.8-stable_export_templates.tpz "$TEMPLATES_SUM"
unzip -q "$2"
if [ "$1" = Windows ]; then
	templates="$APPDATA/Godot/export_templates/4.8.stable"
	needed="templates/windows_release_x86_64*"
	echo "GODOT_BIN=$PWD/Godot_v4.8-stable_win64_console.exe" >> "$GITHUB_ENV"
else
	templates="$HOME/Library/Application Support/Godot/export_templates/4.8.stable"
	needed="templates/macos.zip"
	echo "GODOT_BIN=$PWD/Godot.app/Contents/MacOS/Godot" >> "$GITHUB_ENV"
fi
mkdir -p "$templates"
unzip -q -j Godot_v4.8-stable_export_templates.tpz "$needed" templates/version.txt -d "$templates"
rm Godot_v4.8-stable_export_templates.tpz
ls -l "$templates"
