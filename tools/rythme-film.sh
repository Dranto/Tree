#!/usr/bin/env bash
# Films muets des combats de boss pour voir le rythme à l'image (jalon Vitrine V1,
# tests/visual/rythme_film.gd) : Movie Maker de Godot (image et son calés), coupé au début du combat,
# son retiré (Steam lit les vidéos en muet). Un .mp4 par boss : DOSSIER/rythme_<boss>.mp4.
#   tools/rythme-film.sh DOSSIER [ronce,spore,…] [LARGEURxHAUTEUR] [SON=1 : garder le son]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$(realpath -m "${1:?dossier de sortie}")"
BOSSES="${2:-ronce,spore,vent,seve,aube,racine,finale}"
RES="${3:-1280x720}"
mkdir -p "$DEST"
export LIBGL_ALWAYS_SOFTWARE=1
"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true
for b in ${BOSSES//,/ }; do
  raw="$DEST/rythme_${b}_brut.avi"
  XDG_DATA_HOME="$(mktemp -d)" "$ROOT/tools/godot.sh" --xvfb --resolution "$RES" --position 0,0 --fixed-fps 30 \
    --write-movie "$raw" res://tests/visual/rythme_film.tscn -- --movie-fps=30 --region="$b" 2>&1 \
    | grep --line-buffered -E "ERROR|FILM" | tee "$DEST/rythme_${b}_reperes.txt" || true
  start="$(grep -m1 "debut_combat" "$DEST/rythme_${b}_reperes.txt" | sed -E 's/.*vidéo +([0-9.]+) s.*/\1/')"
  start="$(awk -v s="${start:-0}" 'BEGIN { s -= 2; if (s < 0) s = 0; print s }')"
  audio=(-an)
  [ "${SON:-0}" = 1 ] && audio=(-c:a aac -b:a 160k)
  ffmpeg -loglevel error -y -ss "$start" -i "$raw" -c:v libx264 -crf 27 -preset medium -pix_fmt yuv420p "${audio[@]}" "$DEST/rythme_$b.mp4"
  rm -f "$raw"
  echo "Film : $DEST/rythme_$b.mp4 (depuis $start s)"
done
