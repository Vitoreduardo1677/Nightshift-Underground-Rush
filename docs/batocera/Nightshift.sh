#!/bin/bash
# Launcher do Nightshift: Underground Rush para o Batocera (sistema "ports").
# Copie este arquivo para /userdata/roms/ports/Nightshift.sh e a build para
# /userdata/roms/ports/nightshift/ ; depois: chmod +x nos dois.

GAMEDIR="$(dirname "$(readlink -f "$0")")/nightshift"

if [ ! -x "$GAMEDIR/nightshift_underground_rush.x86_64" ]; then
    echo "Nightshift: binario nao encontrado em $GAMEDIR" >&2
    exit 1
fi

cd "$GAMEDIR" || exit 1
exec ./nightshift_underground_rush.x86_64 --fullscreen "$@"
