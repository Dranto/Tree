#!/usr/bin/env bash
# Film du départ avec le son (objectif à l'arrivée, tests/visual/appel_film.gd) : les pierres des
# gardiens à la graine et l'appel de la Mère-Ronce, puis le tour des six stèles des gardiens (aperçu de chaque morceau).
# Movie Maker de Godot (image et son calés). Sortie : DOSSIER/appel_depart.mp4.
#   tools/appel-film.sh DOSSIER [LARGEURxHAUTEUR]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$(realpath -m "${1:?dossier de sortie}")"
RES="${2:-1280x720}"
mkdir -p "$DEST"
export LIBGL_ALWAYS_SOFTWARE=1
"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true
raw="$DEST/appel_depart_brut.avi"
XDG_DATA_HOME="$(mktemp -d)" "$ROOT/tools/godot.sh" --xvfb --resolution "$RES" --position 0,0 --fixed-fps 30 \
  --write-movie "$raw" res://tests/visual/appel_film.tscn -- --movie-fps=30 2>&1 \
  | grep --line-buffered -E "ERROR|FILM" | tee "$DEST/appel_depart_reperes.txt" || true
ffmpeg -loglevel error -y -i "$raw" -c:v libx264 -crf 26 -preset medium -pix_fmt yuv420p -c:a aac -b:a 160k "$DEST/appel_depart.mp4"
rm -f "$raw"
echo "Film : $DEST/appel_depart.mp4"
