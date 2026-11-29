#!/usr/bin/env bash
# Bruitages des combats de boss, avant/après (29/11 : plus bas, sur la tonique et la quinte du morceau, aux
# instruments du boss) : le robot combat chaque boss deux fois sur la même graine, avec l'ancien comportement
# (« avant », -- --sfx-boss=0 : la gamme du morceau seule, comme quand il dominait le mélange) puis le nouveau,
# et tools/bruitages-boss.py rend 30 s de chaque combat sur la boucle du morceau, pour l'écoute.
#
#   tools/bruitages-boss.sh                       # ronce spore vent seve aube finale, graine 1
#   REGIONS="ronce vent" OUT=/tmp/b tools/bruitages-boss.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REGIONS=${REGIONS:-ronce spore vent seve aube finale}
SEED=${SEED:-1}
OUT=${OUT:-$ROOT/godot/autotest/bruitages-boss}
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"  # Godot part de godot/ : un chemin relatif ne pointerait plus au bon endroit
"$ROOT/tools/import.sh"
for r in $REGIONS; do
  for m in avant apres; do
    extra=()
    [ "$m" = avant ] && extra=(--sfx-boss=0)
    timeout 900 "$ROOT/tools/godot.sh" --headless --fixed-fps 60 -- --autotest=boss "--region=$r" "--seed=$SEED" \
      "--sfx-log=$OUT/$r-$m.csv" "${extra[@]}" > "$OUT/$r-$m.log" 2>&1 &
  done
done
wait
for r in $REGIONS; do
  python3 "$ROOT/tools/bruitages-boss.py" "$OUT/$r-avant.csv" "$OUT/$r-apres.csv" \
    --music "$ROOT/godot/assets/music/hand/$r.json" --out "$OUT/$r" --from 8 --to 38
done
