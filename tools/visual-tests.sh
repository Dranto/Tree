#!/usr/bin/env bash
# Tests visuels : rejoue des parties à l'identique, capture le jeu et l'arbre de vie,
# puis compare chaque capture à son image de référence (godot/tests/visual/reference/).
#
#   tools/visual-tests.sh            # compare ; code de sortie 1 si une capture a changé
#   tools/visual-tests.sh --update   # remplace les références par les captures actuelles
#   SHARD=1/2 tools/visual-tests.sh  # seulement la 1re des 2 parts (jobs parallèles de la CI)
#   tools/visual-tests.sh --report   # refait rapport.html et resume.md depuis out/ (parts réunies)
#
# Résultats dans godot/tests/visual/out/ : captures, images des écarts (*.diff.png)
# et rapport.html (référence, capture et écarts côte à côte).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/godot/tests/visual/out"
SEED=1234
# Les références sont rendues en logiciel (mesa, machine de la CI) : même sur la machine GPU
# (docs/gpu-ovh.md), les tests visuels gardent ce rendu, sinon toutes les captures différeraient.
export GODOT_GPU=0
# Scénarios : « nom » ou « nom:LARGEURxHAUTEUR » (résolution de la fenêtre, 1600x900 par défaut).
# Seul le premier est joué si TEST_ONLY est défini (ex. TEST_ONLY=galerie tools/visual-tests.sh).
SCENARIOS=(depart combat galerie competences boss roncier resolution:1280x720 resolution:1920x1080 resolution:2560x1440 resolution:3440x1440 quetes:1280x720 quetes:1920x1080 quetes:2560x1440 quetes:3440x1440 charte:2560x1440 interactions heros:2560x1440 monde attaque regions marais plateaux carte5:1280x720 carte5:1920x1080 falaises vallee finale foret bord paysages menus:1280x720 menus:3440x1440 cumul manette:1280x800 langue:1280x720 langue:1280x800 langue:3440x1440 anglais:1280x720 anglais:1280x800 anglais:3440x1440 eclat reaction vivant demo:1280x720 demo:1280x800 bestiaire:2560x1440 frontieres cycle cycle_ui:1280x800 cycle_ui:3440x1440 textes:1280x720 textes:3440x1440 textes_en:1280x720 textes_en:3440x1440 barre:1280x800 barre:3440x1440 humus nappe secrets_aube carte_etage:1280x720 carte_etage:1920x1080 graine_offrandes arbre_monde alphabet)

# Durée approximative de chaque scénario (s), pour répartir les parts : chaque scénario va à la part la moins
# chargée, du plus long au plus court. Moyenne de 3 runs de la CI (GitHub Actions, 2-4 déc.) ; les anciens poids
# (24/11) étaient très en retard (combat 68 au lieu de 102, bord 19 au lieu de 89, cycle et frontieres comptés 20) :
# une part montait à 620 s quand les autres finissaient vers 400. Un scénario absent compte 20 s.
# Remettre à jour avec les « durees.txt » des artefacts d'un run (une ligne « scénario résolution durée »).
declare -A WEIGHT=(
  [anglais:1280x720]=32 [anglais:1280x800]=32 [anglais:3440x1440]=59 [attaque]=15 [barre:1280x800]=14
  [barre:3440x1440]=19 [bestiaire:2560x1440]=17 [bord]=89 [boss]=27 [carte5:1280x720]=19 [carte5:1920x1080]=18
  [carte_etage:1280x720]=20 [carte_etage:1920x1080]=20 [charte:2560x1440]=18 [combat]=102 [competences]=29 [cumul]=15
  [cycle]=74 [cycle_ui:1280x800]=24 [cycle_ui:3440x1440]=37 [demo:1280x720]=49 [demo:1280x800]=45 [depart]=32
  [eclat]=15 [falaises]=47 [finale]=35 [foret]=51 [frontieres]=65 [galerie]=37 [heros:2560x1440]=19 [humus]=29
  [interactions]=32 [langue:1280x720]=30 [langue:1280x800]=33 [langue:3440x1440]=76 [manette:1280x800]=22 [marais]=47
  [menus:1280x720]=21 [menus:3440x1440]=42 [monde]=15 [nappe]=31 [paysages]=43 [plateaux]=43 [graine_offrandes]=15 [arbre_monde]=18 [alphabet]=40 [quetes:1280x720]=16
  [quetes:1920x1080]=21 [quetes:2560x1440]=24 [quetes:3440x1440]=23 [reaction]=13 [regions]=36
  [resolution:1280x720]=19 [resolution:1920x1080]=23 [resolution:2560x1440]=31 [resolution:3440x1440]=41 [roncier]=65
  [secrets_aube]=22 [textes:1280x720]=14 [textes:3440x1440]=18 [textes_en:1280x720]=13 [textes_en:3440x1440]=18
  [vallee]=43 [vivant]=17
)

# SHARD=k/n : garde les scénarios de la part k sur n.
if [ -n "${SHARD:-}" ]; then
  k="${SHARD%/*}"; n="${SHARD#*/}"
  declare -a load
  for ((i = 1; i <= n; i++)); do load[$i]=0; done
  mine=()
  while read -r w entry; do
    best=1
    for ((i = 2; i <= n; i++)); do [ "${load[$i]}" -lt "${load[$best]}" ] && best=$i; done
    # « boss » suit « combat » dans la même part : les décors cuits sont écrits sur disque par le premier
    # scénario qui en a besoin, et les références de boss (coeur_fletri, coeur_siege) ont été prises avec ce
    # cache déjà rempli (cuit à neuf, le rendu diffère de 0,056 % des pixels, au-dessus du seuil de 0,05 %).
    [ "$entry" = boss ] && [ -n "${combat_part:-}" ] && best=$combat_part
    [ "$entry" = combat ] && combat_part=$best
    load[$best]=$((load[$best] + w))
    [ "$best" = "$k" ] && mine+=("$entry")
  done < <(for e in "${SCENARIOS[@]}"; do echo "${WEIGHT[$e]:-20} $e"; done | sort -k1,1nr -k2,2 -s)
  # Ordre d'origine gardé.
  keep=()
  for e in "${SCENARIOS[@]}"; do
    for m in "${mine[@]}"; do [ "$m" = "$e" ] && keep+=("$e"); done
  done
  SCENARIOS=("${keep[@]}")
  echo "Part $SHARD : ${SCENARIOS[*]} (~${load[$k]} s prévues)"
fi

EXTRA=()
REPORT_ONLY=0
if [ "${1:-}" = "--update" ]; then
  EXTRA=(--update)
elif [ "${1:-}" = "--report" ]; then
  REPORT_ONLY=1
fi

if [ "$REPORT_ONLY" = 1 ]; then
  [ -f "$OUT/results.txt" ] || { echo "Rien à réunir : $OUT/results.txt absent"; exit 1; }
  TOTAL=$(awk '{s+=$3} END{print s+0}' "$OUT/durees.txt" 2>/dev/null)
  status=$(awk '$2 != "ok" && $2 != "maj" {bad=1} END{print bad+0}' "$OUT/results.txt")
fi

if [ "$REPORT_ONLY" = 0 ]; then
rm -rf "$OUT"
mkdir -p "$OUT"
touch "$OUT/.gdignore"   # Godot n'importe pas les captures comme ressources

# Rendu logiciel (llvmpipe) partout, pour que la machine de dev et la CI donnent les mêmes pixels.
export LIBGL_ALWAYS_SOFTWARE=1
# Langue du jeu forcée (Settings.forced_locale) : les tests vérifient le texte français, quelle que soit
# la langue de la machine ou celle choisie dans les options du développeur.
export TREE_LANG="${TREE_LANG:-fr}"
# Importe le projet (ressources, cache de scripts) avant de lancer les scénarios.
# Le journal d'import est gardé dans out/import.log : un import qui plante (vu en CI : segfault,
# polices non importées, toutes les captures avec du texte en écart) est signalé et refait une fois.
"$ROOT/tools/import.sh" "$OUT/import.log" || echo "Import encore en échec : captures probablement fausses."

START=$SECONDS
status=0
for entry in "${SCENARIOS[@]}"; do
  scenario="${entry%%:*}"
  res=1600x900
  [[ "$entry" == *:* ]] && res="${entry#*:}"
  [ -n "${TEST_ONLY:-}" ] && [ "$TEST_ONLY" != "$scenario" ] && continue
  echo "== Scénario $scenario ($res)"
  t0=$SECONDS
  # --fixed-fps : chaque image avance de 1/60 s quelle que soit la vitesse de la machine.
  "$ROOT/tools/godot.sh" --xvfb --audio-driver Dummy --fixed-fps 60 --resolution "$res" --position 0,0 \
    res://tests/visual/runner.tscn -- --scenario="$scenario" --seed="$SEED" "${EXTRA[@]}" \
    2>&1 | grep -E "VISUEL|ERROR|SCRIPT ERROR" | sed 's/^/   /'
  code=${PIPESTATUS[0]}
  [ "$code" -ne 0 ] && status=1
  echo "$scenario $res $((SECONDS - t0))" >> "$OUT/durees.txt"
done
TOTAL=$((SECONDS - START))
echo "Durée totale : ${TOTAL} s"
fi

# Rapport HTML : une ligne par capture, avec la référence, la capture et les écarts.
{
  echo '<!doctype html><meta charset="utf-8"><title>Tests visuels</title>'
  echo '<style>body{font:14px sans-serif;background:#111;color:#ddd;margin:16px}'
  echo 'h2{margin:24px 0 8px}.ok{color:#7fd36b}.ko{color:#ff6b6b}'
  echo '.row{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}'
  echo 'img{width:100%;border:1px solid #333}figure{margin:0}figcaption{opacity:.7}</style>'
  echo '<h1>Tests visuels</h1>'
  while read -r name result ratio; do
    cls=ok; [ "$result" = ok ] || [ "$result" = maj ] || cls=ko
    pct=$(awk -v r="$ratio" 'BEGIN{printf "%.3f", r*100}')
    echo "<h2>$name : <span class=$cls>$result</span> ($pct % de pixels différents)</h2><div class=row>"
    echo "<figure><img src=\"../reference/$name.png\"><figcaption>Référence</figcaption></figure>"
    echo "<figure><img src=\"$name.png\"><figcaption>Capture</figcaption></figure>"
    if [ -f "$OUT/$name.diff.png" ]; then
      echo "<figure><img src=\"$name.diff.png\"><figcaption>Écarts (en rouge)</figcaption></figure>"
    fi
    echo "</div>"
  done < "$OUT/results.txt"
  echo "<h2>Contrôles sans image (textes hors écran, libellés qui se recouvrent)</h2>"
  if [ -s "$OUT/audit.txt" ]; then
    echo "<table border=1 cellpadding=4><tr><th>Statut</th><th>Défaut</th></tr>"
    while IFS='|' read -r st res screen kind rest; do
      echo "<tr><td>$st</td><td>$res $screen : $kind $rest</td></tr>"
    done < "$OUT/audit.txt"
    echo "</table>"
  else
    echo "<p class=ok>Aucun défaut.</p>"
  fi
  echo "<p>Durée totale : ${TOTAL} s</p>"
} > "$OUT/rapport.html" 2>/dev/null

# Résumé Markdown (résumé du job GitHub Actions).
{
  echo "## Tests visuels"
  echo
  echo "| Capture | Résultat | Pixels différents |"
  echo "| --- | --- | --- |"
  while read -r name result ratio; do
    echo "| $name | $result | $(awk -v r="$ratio" 'BEGIN{printf "%.3f %%", r*100}') |"
  done < "$OUT/results.txt"
  echo
  echo "### Contrôles sans image"
  if [ -s "$OUT/audit.txt" ]; then
    while IFS='|' read -r st res screen kind msg; do echo "- **$st** ($res, $screen) $msg"; done < "$OUT/audit.txt"
  else
    echo "Aucun défaut."
  fi
  echo
  echo "Durée totale : ${TOTAL} s"
} > "$OUT/resume.md" 2>/dev/null

echo
if [ "${1:-}" = "--update" ]; then
  echo "Références mises à jour dans godot/tests/visual/reference/ : vérifie-les avant de committer."
elif [ "$status" -ne 0 ]; then
  echo "ÉCHEC : des captures ont changé. Rapport : godot/tests/visual/out/rapport.html"
  echo "Si le changement est voulu : tools/visual-tests.sh --update, puis committer les références."
else
  echo "OK : toutes les captures correspondent aux références."
fi
exit "$status"
