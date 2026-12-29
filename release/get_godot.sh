#!/bin/bash
# For GitHub's computers: downloads Godot and the export templates and checks both.
# get_godot.sh <Windows|macOS> <editor file> <SHA-512 of it>
set -Eeuo pipefail
trap 'echo "::error title=get_godot.sh, line $LINENO::$BASH_COMMAND"' ERR
sum_of() { if command -v sha512sum > /dev/null; then sha512sum "$1"; else shasum -a 512 "$1"; fi | tr -d '\\' | cut -d ' ' -f 1; }
get() {
	curl -fsSL --retry 3 -o "$1" "$GODOT/$1"
	if [ "$(sum_of "$1")" != "$2" ]; then echo "::error::$1 is not the file it should be"; exit 1; fi
}
mkdir -p "$RUNNER_TEMP/godot" && cd "$RUNNER_TEMP/godot"
get "$2" "$3"
get Godot_v4.8-stable_export_templates.tpz "$TEMPLATES_SUM"
if [ "$1" = Windows ]; then
	templates="$APPDATA/Godot/export_templates/4.8.stable"
	needed="templates/windows_release_x86_64*"
	unpack() { 7z e -y -bso0 -tzip -o"$1" "$2" "${@:3}"; }  # there is no unzip
	echo "GODOT_BIN=$PWD/Godot_v4.8-stable_win64_console.exe" >> "$GITHUB_ENV"
else
	templates="$HOME/Library/Application Support/Godot/export_templates/4.8.stable"
	needed="templates/macos.zip"
	unpack() { unzip -q -j "$2" "${@:3}" -d "$1"; }
	echo "GODOT_BIN=$PWD/Godot.app/Contents/MacOS/Godot" >> "$GITHUB_ENV"
fi
if [ "$1" = Windows ]; then unpack . "$2"; else unzip -q "$2"; fi
mkdir -p "$templates"
unpack "$templates" Godot_v4.8-stable_export_templates.tpz "$needed" templates/version.txt
rm Godot_v4.8-stable_export_templates.tpz
ls -l "$templates"
