#!/bin/bash
# Starts the game on a Mac in full screen. Double-click it.
exec /bin/bash "$(cd "$(dirname "$0")" && pwd)/play_mac.command" --fullscreen "$@"
