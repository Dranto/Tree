#!/usr/bin/env bash
## Met à jour tools/test-durees.txt (durée de chaque test de logique) depuis les journaux d'un run de la CI.
#
#   tools/test-durees.sh            # dernier run réussi de « Tests de logique » sur develop
#   tools/test-durees.sh 4752147835 # ce run-là
#
# Lit les journaux des jobs par l'API GitHub (gh api) : les artefacts, eux, sont injoignables depuis
# les sessions cloud. Les lignes « ok <test> (<n> s) » de tools/unit-tests.sh donnent les durées.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="${REPO:-Dranto/Tree}"
run="${1:-}"
if [ -z "$run" ]; then
  run=$(gh api "repos/$REPO/actions/runs?branch=develop&status=success&per_page=50" \
    --jq '[.workflow_runs[] | select(.name == "Tests de logique")][0].id')
fi
sha=$(gh api "repos/$REPO/actions/runs/$run" --jq '.head_sha[0:7]')
tmp=$(mktemp)
for job in $(gh api "repos/$REPO/actions/runs/$run/jobs" --jq '.jobs[].id'); do
  gh api "repos/$REPO/actions/jobs/$job/logs"
done | grep -oE "(ok|ÉCHEC) +[a-z0-9_@]+ \((code [0-9]+, )?[0-9]+ s\)" \
  | sed -E 's/^(ok|ÉCHEC) +([^ ]+) \((code [0-9]+, )?([0-9]+) s\)/\2 \4/' | sort -k1,1 > "$tmp"
n=$(wc -l < "$tmp")
if [ "$n" -lt 20 ]; then
  echo "Seulement $n durées trouvées dans le run $run : fichier inchangé." >&2
  exit 1
fi
{
  echo "# Durée de chaque test de logique (s), relevée sur la CI (runners OVH, 4 tests à la fois)."
  echo "# Sert à répartir les parts (SHARD) et à lancer les plus longs d'abord ; un test absent compte 30 s."
  echo "# Mettre à jour : tools/test-durees.sh [run] (run $run, $(date +%d/%m), develop $sha)."
  cat "$tmp"
} > "$ROOT/tools/test-durees.txt"
rm -f "$tmp"
echo "tools/test-durees.txt : $n tests (run $run, $sha)."
