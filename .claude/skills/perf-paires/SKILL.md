---
name: perf-paires
description: Mesurer la performance d'une branche d'Arborescence en paires contre develop (bench.sh BASE_DIR, scènes, budgets), lire les chiffres et les écrire dans la PR.
---
# Perf mesurée en paires

Règle du projet : une perf se mesure **en paires** contre la branche visée, sur la même machine.
Les bancs à budget fixe sont informatifs (la vitesse des machines varie de ±15 %).

1. Copie de la base à côté : `git worktree add ../base origin/develop` (puis
   `tools/godot.sh --headless --import` dans chaque copie).
2. Banc en paires alternées : `BASE_DIR=../base RUNS=3 tools/bench.sh`. Scènes :
   `SCENE=coeur|boss|finale|etage1|etage2|etage3`, `REGIONS=six`, `RESOLUTION=1280x800` (voir
   l'en-tête de `tools/bench.sh`). Lancer en
   arrière-plan : quelques minutes par paire.
3. Écrire dans la PR un tableau base / branche (moyenne et 99e centile, nombre de paires) et le
   gain en %. Moins de 3 % d'écart = bruit.
4. Poser l'étiquette `perf` sur la PR : la CI rejoue le banc en paires contre develop.
5. Profil détaillé : `tools/perf-profile.sh` ; vraie machine : kit
   `/mnt/project-files/perf/banc-vraie-machine/` (Antoine lance le build qu'il a téléchargé).

Où le temps part déjà : note mémoire `perf-etude-1-12`, `perf-etages-5-12`, et
`docs/performances.md` (40 Ko : `grep -n '^## '` puis lire la section).
