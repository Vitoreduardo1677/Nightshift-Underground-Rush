#!/bin/bash
# NIGHTSHIFT: UNDERGROUND RUSH - Batocera port launcher
# Copy this file and the "nightshift" folder into /userdata/roms/ports/
BASE="$(cd "$(dirname "$0")" && pwd)"
GAMEDIR="$BASE/nightshift"
cd "$GAMEDIR" || exit 1
chmod +x ./NIGHTSHIFT.x86_64 2>/dev/null
export SDL_VIDEO_MINIMIZE_ON_FOCUS_LOSS=0
exec ./NIGHTSHIFT.x86_64 --fullscreen
