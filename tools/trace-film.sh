#!/usr/bin/env bash
# Film « tracé » (chantier P7) : chaque gardien de la descente se dessine trait par trait, puis sa pose
# s'anime (godot/tools/steam/trace.gd, par la vitrine). Images 2560x1440, une vidéo MP4 par gardien.
#   tools/trace-film.sh [DOSSIER] [mycelium,nymphe,rhizome,harfang_terre,buveur,socle,racine_fletrissure]
# DOSSIER par défaut : /mnt/project-files/captures/trace s'il existe, sinon steam/out/trace.
# Images dans DOSSIER/images/<id>/NNNN.png (KEEP=1 pour les garder), vidéo DOSSIER/<id>.mp4.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${1:-}"
[ -z "$DEST" ] && { [ -d /mnt/project-files ] && DEST=/mnt/project-files/captures/trace || DEST="$ROOT/steam/out/trace"; }
DEST="$(realpath -m "$DEST")"
IDS="${2:-tous}"
WORK="$(mktemp -d)"
mkdir -p "$DEST"
export LIBGL_ALWAYS_SOFTWARE=1
"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true
XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a -s "-screen 0 2560x1440x24" "$ROOT/tools/godot.sh" \
  --audio-driver Dummy --fixed-fps 30 --resolution 2560x1440 --position 0,0 \
  res://tools/steam/vitrine.tscn -- --trace="$IDS" --out="$WORK" 2>&1 | grep -E "SCRIPT ERROR|TRACE" -A2 || true
for d in "$WORK"/*/; do
  id="$(basename "$d")"
  [ -f "$d/0000.png" ] || continue
  ffmpeg -loglevel error -y -framerate 30 -i "$d/%04d.png" -c:v libx264 -preset slow -crf 16 -pix_fmt yuv420p \
    -movflags +faststart "$DEST/$id.mp4"
  if [ -n "${KEEP:-}" ]; then
    mkdir -p "$DEST/images" && rm -rf "$DEST/images/$id" && cp -r "$d" "$DEST/images/$id"
  fi
  echo "Film : $DEST/$id.mp4"
done
rm -rf "$WORK"
