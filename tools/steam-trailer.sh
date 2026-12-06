#!/usr/bin/env bash
# Bandes-annonces et GIF de la page Steam (jalon Vitrine, lot B). Chaque plan est joué en direct par le
# vrai jeu (godot/tools/steam/vitrine.gd, --clip=NOM) et filmé par le Movie Maker de Godot en 2560x1440
# (le vertical 9:16 est recadré dedans), puis tools/steam-montage.py monte sur le morceau de la
# Mère-Ronce (ronce.wav, fait par Antoine) : coupes sur les temps, combats en mesure, cartons courts.
#   tools/steam-trailer.sh [--lang=fr|en] [--out=DOSSIER] [--track=ronce.wav] [--only=60-complet,gif,…]
# Sorties (lourdes, hors dépôt) dans DOSSIER : bande-annonce-{60,30,15}-{complet,demo}-<langue>.mp4,
# bande-annonce-{30,15}-*-vertical-<langue>.mp4, gif/*.gif, et la liste des plans de chaque version.
# DOSSIER par défaut : /mnt/project-files/captures/vitrine s'il existe, sinon steam/out.
# WORK=dossier : garde les films (REUSE=1 : ne refilme pas un plan déjà filmé).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LANG_CODE=fr
OUT=""
ONLY=""
TRACK="${TRACK:-/mnt/project-files/audio/boss/ronce.wav}"
for a in "$@"; do
  case "$a" in
    --lang=*) LANG_CODE="${a#--lang=}" ;;
    --out=*) OUT="${a#--out=}" ;;
    --track=*) TRACK="${a#--track=}" ;;
    --only=*) ONLY="$a" ;;
  esac
done
[ -z "$OUT" ] && { [ -d /mnt/project-files ] && OUT=/mnt/project-files/captures/vitrine || OUT="$ROOT/steam/out"; }
[ -f "$TRACK" ] || { echo "Morceau introuvable : $TRACK (--track=…/ronce.wav)"; exit 1; }
mkdir -p "$OUT"
WORK="${WORK:-$(mktemp -d)}/$LANG_CODE"
mkdir -p "$WORK/complet" "$WORK/demo"
# Plans du jeu complet ; ceux de la démo (« -- --demo ») ne sont que ceux qui y changent.
# « nuit » : la seule image du dessous (jeu complet). La vitrine sait aussi filmer murs, maree,
# mesure_harfang et mesure_racine, gardés hors des bandes-annonces pour laisser la descente à découvrir.
CLIPS=(mesure_ronce esquive appel eveil combat coeur arbre mesure_spore mesure_vent mesure_seve mesure_aube mesure_finale
  nuit)
DEMO_CLIPS=(appel arbre)
# Le Movie Maker filme à la taille de la fenêtre du projet (1600x900) : override.cfg, le temps des
# plans, la porte à 2560x1440 et monte la qualité des images (MJPEG).
OVERRIDE="$ROOT/godot/override.cfg"
WANT="$(printf '%s\n' '[display]' 'window/size/window_width_override=2560' 'window/size/window_height_override=1440' \
  '[editor]' 'movie_writer/mjpeg_quality=0.92')"
if [ -e "$OVERRIDE" ]; then
  # Une autre langue qui filme en même temps : le même fichier convient, c'est elle qui le retire.
  [ "$(cat "$OVERRIDE")" = "$WANT" ] || { echo "godot/override.cfg existe déjà : le retirer d'abord"; exit 1; }
else
  printf '%s\n' "$WANT" > "$OVERRIDE"
  trap 'rm -f "$OVERRIDE"' EXIT
fi
export LIBGL_ALWAYS_SOFTWARE=1
"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true
film() {  # film DOSSIER PLAN [arguments de la vitrine]
  local dir="$1" c="$2"
  shift 2
  if [ -s "$dir/$c.avi" ] && [ -n "${REUSE:-}" ]; then
    return
  fi
  echo "== Plan $c ($(basename "$dir"))"
  [ -e "$OVERRIDE" ] || printf '%s\n' "$WANT" > "$OVERRIDE"
  # --movie-fps : l'horloge des morceaux faits main suit les images filmées (boss_track.gd).
  TREE_LANG="$LANG_CODE" XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a -s "-screen 0 2560x1440x24" "$ROOT/tools/godot.sh" \
    --fixed-fps 30 --resolution 2560x1440 --position 0,0 --write-movie "$dir/$c.avi" \
    res://tools/steam/vitrine.tscn -- --clip="$c" --movie-fps=30 "$@" > "$dir/$c.log" 2>&1 || true
  grep -E "SCRIPT ERROR" -A3 "$dir/$c.log" | head -8 || true
  grep -q "VITRINE debut" "$dir/$c.log" || { echo "Plan $c : début introuvable (voir $dir/$c.log)"; exit 1; }
}
for c in "${CLIPS[@]}"; do film "$WORK/complet" "$c"; done
for c in "${DEMO_CLIPS[@]}"; do film "$WORK/demo" "$c" --demo; done
python3 "$ROOT/tools/steam-montage.py" "$WORK/complet" "$WORK/demo" "$TRACK" "$OUT" "$LANG_CODE" $ONLY
echo "Bandes-annonces : $OUT"
