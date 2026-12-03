#!/usr/bin/env bash
# Planche de tous les sprites de la surface (héros, Flétris et élites, boss et phases, formes guéries, faune,
# lieux, projectiles, décor ; en annexe les vraies formes de la descente) : chaque élément est rendu par les
# vrais dessins du code (godot/tests/planche_sprites/scene.tscn), puis tools/planche-sprites.py les assemble.
#
#   tools/planche-sprites.sh [DOSSIER] [ÉCHELLE]   # par défaut : godot/tests/planche_sprites/out/, ×3
# Sorties : DOSSIER/planche_sprites.png (pleine résolution), DOSSIER/planche_sprites_allegee.jpg,
#   DOSSIER/sections/ (une image par section), DOSSIER/rendus/ (un PNG par élément + manifeste.json).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(realpath -m "${1:-$ROOT/godot/tests/planche_sprites/out}")"
SCALE="${2:-3}"
rm -rf "$OUT/rendus"
mkdir -p "$OUT/rendus"
export LIBGL_ALWAYS_SOFTWARE=1
"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true
"$ROOT/tools/godot.sh" --xvfb --audio-driver Dummy --resolution 1280x720 res://tests/planche_sprites/scene.tscn -- \
  --out="$OUT/rendus" --echelle="$SCALE" 2>&1 | grep -E "SCRIPT ERROR|Parse Error|planche" -A2 || true
[ -f "$OUT/rendus/manifeste.json" ] || { echo "Rendu incomplet (pas de manifeste)" >&2; exit 1; }
python3 "$ROOT/tools/planche-sprites.py" "$OUT/rendus" "$OUT/planche_sprites.png" --allegee="$OUT/planche_sprites_allegee.jpg" --sections="$OUT/sections"
