#!/usr/bin/env bash
# Visuels de la page Steam (jalon 12 H), tous tirés du vrai jeu et dessinés par le code :
#   1. godot/tools/steam/vitrine.tscn met en scène le jeu en milieu de partie et prend
#      les deux illustrations 3840x2160 (sans interface : l'Esprit masqué face à la Mère-Ronce, en
#      large et en hauteur), les portraits des boss (icônes des succès) et les 8 captures 1920x1080
#      de la page (caméra rapprochée, cran « Rapproché » de l'option de zoom) ;
#      (et, rejouée avec « -- --cycle=2 » puis 3, la Flétrissure fanée des succès CYCLE_2/CYCLE_3) ;
#   2. godot/tools/steam/steam_art.tscn en tire les capsules, le logo, l'icône et les succès ;
#   3. tools/steam-masque.py remplace les capsules principale, d'en-tête et petite par celles de la
#      bannière officielle « Le Masque » (portrait du héros pris par la vitrine), et refait steam/key-art/.
# Le nom du jeu vient de project.godot (Loc.game_name) : relancer ce script après un changement de nom.
#   tools/steam-art.sh [fr en]           (langues, « fr en » par défaut)
#   SHOTS=a,b tools/steam-art.sh fr      (seulement ces captures ; « SHOTS=- » : aucune)
#   DEMO=1 tools/steam-art.sh [fr en]    (page de la démo : captures Ronce seule, capsules au ruban « Démo »)
# Sorties : steam/art/<langue>/ (capsules, logo, icône, succes/) et steam/captures/<langue>/ ;
# avec DEMO=1, steam/captures-demo/<langue>/ et steam/art-demo/<langue>/ (capsules et logo de la
# démo ; ses succès sont ceux du jeu complet).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LANGS=("$@")
[ $# -eq 0 ] && LANGS=(fr en)
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export LIBGL_ALWAYS_SOFTWARE=1
"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true
run() {   # run RESOLUTION args…
  local res="$1"; shift
  xvfb-run -a -s "-screen 0 ${res}x24" "$ROOT/tools/godot.sh" --audio-driver Dummy --fixed-fps 60 \
    --resolution "$res" --position 0,0 "$@" 2>&1 | grep -E "VITRINE|CAPSULE|SCRIPT ERROR|^ERROR" | grep -v "leaked at exit" || true
}
# Capsules « Le Masque » (étude des couleurs du 1/12 : variante B) : le portrait du héros, sans texte,
# puis les trois capsules à partir du logo de chaque langue (DIR = steam/art ou steam/art-demo).
masque() {   # masque DIR
  if [ ! -f "$WORK/heros_portrait.png" ]; then
    run 3840x2160 res://tools/steam/vitrine.tscn -- --shots=heros_portrait --out="$WORK"
    [ -f "$WORK/heros_portrait.png" ] || { echo "Portrait du héros absent"; exit 1; }
  fi
  for lang in "${LANGS[@]}"; do
    python3 "$ROOT/tools/steam-masque.py" "$WORK/heros_portrait.png" "$WORK/heros_portrait_fond.png" \
      "$1/$lang/logo_1280x720.png" "$1/$lang" --capsules
  done
}
# Les illustrations ne dépendent pas de la langue (aucun texte).
illustrations() {
  run 3840x2160 res://tools/steam/vitrine.tscn -- --shots=illustration,illustration_v "$@" --out="$WORK"
  [ -f "$WORK/illustration.png" ] && [ -f "$WORK/illustration_v.png" ] || { echo "Illustration absente"; exit 1; }
}
if [ "${DEMO:-0}" = 1 ]; then
  illustrations
  for lang in "${LANGS[@]}"; do
    echo "== démo $lang"
    if [ "${SHOTS:-}" != "-" ]; then
      mkdir -p "$ROOT/steam/captures-demo/$lang"
      args=(--out="$ROOT/steam/captures-demo/$lang" --demo)
      [ -n "${SHOTS:-}" ] && args+=(--shots="$SHOTS")
      TREE_LANG="$lang" run 1920x1080 res://tools/steam/vitrine.tscn -- "${args[@]}"
    fi
    run 1600x900 res://tools/steam/steam_art.tscn -- --illustration="$WORK/illustration.png" \
      --out="$ROOT/steam/art-demo/$lang" --lang="$lang" --demo
  done
  masque "$ROOT/steam/art-demo"
  echo "Démo : $ROOT/steam/captures-demo, $ROOT/steam/art-demo"
  exit 0
fi
# Les portraits des boss non plus.
illustrations
run 3840x2160 res://tools/steam/vitrine.tscn -- --shots=succes --out="$WORK"
# Succès de la descente (FORME_*, DESCENTE) : chaque vraie forme sur le sol de son arène d'étage.
run 3840x2160 res://tools/steam/vitrine.tscn -- --shots=succes_formes --out="$WORK"
[ -f "$WORK/succes_DESCENTE.png" ] || { echo "Portraits des succès de la descente absents"; exit 1; }
# Succès du New Game+ (CYCLE_2, CYCLE_3) : la Flétrissure dans le monde fané de ce cycle.
for n in 2 3; do
  run 3840x2160 res://tools/steam/vitrine.tscn -- --shots=succes_cycle --out="$WORK" --cycle=$n
  [ -f "$WORK/succes_CYCLE_$n.png" ] || { echo "Portrait du succès CYCLE_$n absent"; exit 1; }
done
for lang in "${LANGS[@]}"; do
  echo "== $lang"
  if [ "${SHOTS:-}" != "-" ]; then
    mkdir -p "$ROOT/steam/captures/$lang"
    args=(--out="$ROOT/steam/captures/$lang")
    [ -n "${SHOTS:-}" ] && args+=(--shots="$SHOTS")
    TREE_LANG="$lang" run 1920x1080 res://tools/steam/vitrine.tscn -- "${args[@]}"
  fi
  run 1600x900 res://tools/steam/steam_art.tscn -- --illustration="$WORK/illustration.png" \
    --out="$ROOT/steam/art/$lang" --lang="$lang"
done
masque "$ROOT/steam/art"
python3 "$ROOT/tools/steam-masque.py" "$WORK/heros_portrait.png" "$WORK/heros_portrait_fond.png" \
  "$ROOT/steam/art/${LANGS[0]}/logo_1280x720.png" "$ROOT/steam/key-art"
echo "Visuels : $ROOT/steam/art, $ROOT/steam/captures, $ROOT/steam/key-art"
