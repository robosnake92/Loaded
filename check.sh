#!/usr/bin/env bash
# Imports the project, then runs the headless test suite. Extra arguments go to the runner
# (for example --slow or --only <name>). Exits non-zero on a failing test or any engine error.
set -u
cd "$(dirname "$0")"

GODOT="${GODOT:-godot}"
BAD_OUTPUT='SCRIPT ERROR|Parse Error|ERROR:|Failed to load script'
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
status=0

# The first import registers new script classes; the second shows real errors.
"$GODOT" --headless --audio-driver Dummy --import >/dev/null 2>&1
"$GODOT" --headless --audio-driver Dummy --import >"$log" 2>&1 || status=1
if grep -E "$BAD_OUTPUT" "$log"; then
	echo "check: import reported errors"
	status=1
fi

"$GODOT" --headless --audio-driver Dummy -s tests/run_all.gd -- "$@" >"$log" 2>&1 || status=1
cat "$log"
if grep -E "$BAD_OUTPUT" "$log" >/dev/null; then
	echo "check: engine errors in test output"
	status=1
fi

if [ "$status" -eq 0 ]; then
	echo "check: OK"
else
	echo "check: FAILED"
fi
exit "$status"
