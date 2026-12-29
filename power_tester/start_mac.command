#!/bin/bash
# Starts PowerTester on a Mac. Double-click it, or: ./start_mac.command -- --demo (made-up
# power meters). It needs Godot.app next to the SpokeRealms folder or in Applications.
#
# macOS closes every program that uses Bluetooth without saying why in its Info.plist, and
# Godot.app does not say it. So this makes PowerTester.app next to the SpokeRealms folder, a
# copy of Godot.app with that text, and opens it like Finder does. The copy is made again when Godot.app is replaced.
set -e
project="$(cd "$(dirname "$0")" && pwd)"
outside="$(cd "$project/../.." && pwd)"
app="$outside/PowerTester.app"
version_of() { /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$1/Contents/Info.plist" 2>/dev/null; }

godot=""
for place in "$outside" /Applications "$HOME/Applications" "$HOME/Downloads"; do
	if [ -x "$place/Godot.app/Contents/MacOS/Godot" ]; then
		godot="$place/Godot.app"
		break
	fi
done
if [ -z "$godot" ]; then
	echo "Godot is missing. Put it here: $outside/Godot.app"
	exit 1
fi
if [ ! -d "$app" ] || [ "$(version_of "$app")" != "$(version_of "$godot")" ]; then
	echo "Making $app ..."
	new="$(mktemp -d "$outside/.powertester.XXXXXX")"
	trap 'rm -rf "$new"' EXIT
	cp -R "$godot" "$new/PowerTester.app"
	info="$new/PowerTester.app/Contents/Info.plist"
	set_text() { /usr/libexec/PlistBuddy -c "Delete :$1" "$info" 2>/dev/null || true
		/usr/libexec/PlistBuddy -c "Add :$1 string $2" "$info"; }
	set_text CFBundleIdentifier "local.powertester"
	set_text CFBundleName "PowerTester"
	set_text CFBundleDisplayName "PowerTester"
	set_text NSBluetoothAlwaysUsageDescription "PowerTester connects to your power meters."
	# Godot files keep opening in Godot.
	for key in CFBundleDocumentTypes UTExportedTypeDeclarations UTImportedTypeDeclarations; do
		/usr/libexec/PlistBuddy -c "Delete :$key" "$info" 2>/dev/null || true
	done
	codesign --force --deep --sign - "$new/PowerTester.app"
	if [ -d "$app" ]; then mv "$app" "$new/old.app"; fi
	mv "$new/PowerTester.app" "$app"
fi
# A fresh copy has to be imported once before it can run.
if [ ! -f "$project/.godot/global_script_class_cache.cfg" ]; then
	echo "Preparing for first use..."
	"$godot/Contents/MacOS/Godot" --headless --path "$project" --import
fi
open -n --env POWERTESTER_BLUETOOTH=1 "$app" --args --path "$project" "$@"
