#!/usr/bin/env bash
# GIF du moment de la mort du héros (hero_fall.gd) : rejoue tests/mort_film.gd image par image (temps
# fixé, rendu logiciel) et assemble un GIF par chute (départ, Spore, Spore et Ronce).
#   tools/mort-film.sh [DOSSIER_SORTIE]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/godot/tests/visual/out/mort_film}"
rm -rf "$OUT/images"; mkdir -p "$OUT/images"
export LIBGL_ALWAYS_SOFTWARE=1
"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true
xvfb-run -a -s "-screen 0 1280x720x24" "$HOME/.cache/godot/${GODOT_VERSION:-4.7-stable}/Godot_v${GODOT_VERSION:-4.7-stable}_linux.x86_64" \
  --path "$ROOT/godot" --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 --position 0,0 \
  -s res://tests/mort_film.gd -- --out="$OUT/images" 2>&1 | grep -E "mort_film|SCRIPT ERROR" || true
for s in depart spore hybride; do
  [ -d "$OUT/images/$s" ] || continue
  ffmpeg -loglevel error -y -framerate 60 -i "$OUT/images/$s/%03d.png" \
    -vf "scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=192[p];[b][p]paletteuse=dither=sierra2_4a" \
    -loop 0 "$OUT/$s.gif"
  echo "GIF : $OUT/$s.gif"
done
