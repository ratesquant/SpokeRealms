#!/bin/bash
# Starts the game on a Mac. Double-click it, or: ./play_mac.command [--fullscreen]
#
# macOS closes every program that uses Bluetooth without saying why in its Info.plist, and
# Godot.app does not say it. So this makes ../SpokeRealms.app, a copy of ../Godot.app with
# that text, and opens it like Finder does. (Started from a terminal, macOS would look at
# the terminal program instead.) The copy is made again when Godot.app is replaced.
set -e
project="$(cd "$(dirname "$0")" && pwd)"
godot="$(dirname "$project")/Godot.app"
app="$(dirname "$project")/SpokeRealms.app"
version_of() { /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$1/Contents/Info.plist" 2>/dev/null; }

if [ ! -d "$godot" ]; then
	echo "Godot is missing. Put it here: $godot"
	exit 1
fi
if [ ! -d "$app" ] || [ "$(version_of "$app")" != "$(version_of "$godot")" ]; then
	echo "Making $app ..."
	new="$(mktemp -d "$(dirname "$project")/.spokerealms.XXXXXX")"
	trap 'rm -rf "$new"' EXIT
	cp -R "$godot" "$new/SpokeRealms.app"
	info="$new/SpokeRealms.app/Contents/Info.plist"
	set_text() { /usr/libexec/PlistBuddy -c "Delete :$1" "$info" 2>/dev/null || true
		/usr/libexec/PlistBuddy -c "Add :$1 string $2" "$info"; }
	set_text CFBundleIdentifier "local.spokerealms"
	set_text CFBundleName "SpokeRealms"
	set_text CFBundleDisplayName "SpokeRealms"
	set_text NSBluetoothAlwaysUsageDescription "SpokeRealms connects to your power meter and heart rate strap."
	# Godot files keep opening in Godot.
	for key in CFBundleDocumentTypes UTExportedTypeDeclarations UTImportedTypeDeclarations; do
		/usr/libexec/PlistBuddy -c "Delete :$key" "$info" 2>/dev/null || true
	done
	codesign --force --deep --sign - "$new/SpokeRealms.app"
	if [ -d "$app" ]; then mv "$app" "$new/old.app"; fi
	mv "$new/SpokeRealms.app" "$app"
fi
# A fresh copy of the project has to be imported once before it can run.
if [ ! -f "$project/.godot/global_script_class_cache.cfg" ]; then
	echo "Preparing the project for first use..."
	"$godot/Contents/MacOS/Godot" --headless --path "$project" --import
fi
open -n --env SPOKEREALMS_BLUETOOTH=1 "$app" --args --path "$project" "$@"
