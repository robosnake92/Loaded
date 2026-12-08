#!/usr/bin/env bash
# Plays the whole game headless with the solver bot and the novice bot. The last line of stdout is
# one JSON object: {"bot_seconds", "cleared", "novice": {"units", "cleared", "attempts"}}.
# Extra arguments go to the script (for example --seed 2). Progress goes to stderr.
set -u -o pipefail
cd "$(dirname "$0")"

GODOT="${GODOT:-godot}"
"$GODOT" --headless --audio-driver Dummy --import >/dev/null 2>&1
"$GODOT" --headless --audio-driver Dummy -s scripts/tools/playtime.gd -- "$@" | grep -E '^\{.*\}$' | tail -n 1
