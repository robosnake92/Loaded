#!/usr/bin/env bash
# Builds a labelled contact sheet from PNGs. Usage: tools/contact_sheet.sh <out.png> [pattern]
set -eu
cd "$(dirname "$0")/.."
out="${1:-.orch/contact_sheet.png}"
pattern="${2:-.orch/shots/*.png}"
mkdir -p "$(dirname "$out")"
# shellcheck disable=SC2086
magick montage $pattern -tile 3x -geometry 640x360+4+4 -label '%t' -background '#101418' -fill '#e8edf2' "$out"
echo "$out"
