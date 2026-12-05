#!/usr/bin/env bash
# Prépare un morceau fait main en couches (écran titre, étages) : une piste par couche coupée aux mesures,
# queue repliée sur la boucle, godot/assets/music/hand/<id>/<couche>.ogg et <id>.json.
#   tools/couches.sh titre --bpm 84 --intro 4 --boucle 16 socle=socle.wav ronce=ronce.wav …
# Détails : tools/couches.py.
set -euo pipefail
exec python3 "$(cd "$(dirname "$0")" && pwd)/couches.py" "$@"
