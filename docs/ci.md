# CI et fusions

Ce qui tourne sur chaque PR vers `develop`, combien de temps, et comment fusionner vite.

## Ce qui tourne (5/12)

| Workflow | Jobs en parallèle | Durée d'un job | Lancé sur une PR quand |
| --- | --- | --- | --- |
| Tests de logique | 4 parts | ≈ 7 à 9 min | tout sauf la documentation |
| Tests visuels | 5 parts + rapport | ≈ 7 min | tout sauf la documentation, les tests de logique et les outils sans effet sur l'image |
| Arbre de vie | 1 | ≈ 2 min | tout sauf la documentation |
| Banc de performance | 4 (jeu 1600×900, jeu 1280×800, pics + six régions, pics à six régions + finale) | ≈ 4 à 6 min | **étiquette `perf`** et le jeu touché (`godot/` hors `godot/tests/`, sauf `tests/regions/`) |
| Builds | 2 (jeu, démo ; Windows puis Linux) | ≈ 3 min | **étiquette `build`** et le jeu touché (hors `godot/tests/` et `steam/`) |

Sur `develop` (après chaque fusion) et à la main (`workflow_dispatch`), tout tourne, banc et builds
compris. Le 5/12, un push lançait environ 17 jobs pour 8 runners : l'attente avant le démarrage
d'un job montait à 10 min au 90e centile (26 min au pire) dès que deux PR poussaient ensemble. Le
banc et les builds sur étiquette libèrent 6 jobs par push. Poser l'étiquette `perf` sur une PR qui
vise un gain ou un risque de perf ; `build` quand Antoine veut tester le build de la PR.

« Documentation » : `docs/`, tous les `*.md`, `prototype-web/`, `.claude/`.

Avant ce découpage, le banc de performance tenait en un seul job de 14 minutes : c'était lui qui
fixait la durée de la CI. Les tests de logique (5 minutes de tests) et les tests visuels (deux parts
de 6 minutes 30) suivaient. Maintenant chaque job dure environ 4 minutes, installation comprise.

Garde-fous gardés tels quels : seuls les **bancs en paires** (jeu 1600×900 et 1280×800, mesurés
contre la branche visée sur la même machine) font échouer le banc ; chaque banc tourne seul sur sa
machine (deux bancs sur une machine fausseraient les mesures). Les autres bancs sont pour information.

Un nouveau push sur une PR **annule** les runs en cours de l'ancien commit. Sur `develop`, les runs
s'enchaînent sans annulation, mais un run en attente est remplacé par le plus récent.

Limite du compte GitHub : 20 jobs à la fois ; nos runners : 8 (docs/ci-runners.md). Une PR sans étiquette en occupe 11 ; deux PR poussées
au même moment font donc attendre quelques jobs.

## Répartition des parts

- Tests visuels : `SHARD=k/5 tools/visual-tests.sh`, répartition selon `WEIGHT` (durée de chaque
  scénario) dans `tools/visual-tests.sh`. Ajouter le poids d'un nouveau scénario long.
- Tests de logique : `SHARD=k/4 tools/unit-tests.sh`, répartition selon la durée mesurée de chaque
  test dans `tools/test-durees.txt` ; les plus longs sont aussi lancés en premier. Un test absent
  compte 30 s. Mettre le fichier à jour avec `tools/test-durees.sh` (lit les journaux du dernier run
  réussi sur `develop` par `gh api`) quand des tests longs sont ajoutés ou que les parts se déséquilibrent.
  Les contrôles de traduction (`tools/i18n.sh`) tournent dans la part 1.

## Références visuelles sans les refaire en local

Après un rebase ou une fusion de `develop`, les tests visuels signalent souvent des écarts attendus.
Au lieu de `tools/visual-tests.sh --update` en local (10 minutes, et le rendu d'une autre machine
diffère un peu de celui de la CI, si bien que tout est réécrit) :

```
git push                              # la branche de la PR
tools/refs-from-ci.sh --in-ci         # ou --in-ci <branche> ; ≈ 5 minutes
tools/refs-from-ci.sh --pull          # une fois le run fini
git push
```

La CI rejoue les tests visuels de la branche, copie les captures changées dans
`godot/tests/visual/reference/` et commite le tout sur une branche à part, `ci-refs/<branche>`.
`--pull` reprend ce commit sur la branche courante (seulement si le code n'a pas bougé depuis) ; le
push qui suit relance toute la CI normalement. Regarder les images avant de pousser : le rapport
(`rapport.html`) est dans l'artefact « tests-visuels » du run.

Le commit n'est pas poussé directement sur la branche de la PR : poussé par le jeton de la CI, il y
laissait des runs « en attente d'approbation » au lieu de la CI (vu le 26/11). Une session cloud
ne peut pas supprimer `ci-refs/<branche>` ensuite : la branche reste, et le run suivant l'écrase.

Là où le stockage des artefacts de GitHub est joignable (poste d'Antoine), `tools/refs-from-ci.sh`
sans option copie les captures changées du dernier run du commit courant, à committer soi-même.

Jobs Linux sur nos propres machines (variable `CI_RUNS_ON`) : `docs/ci-runners.md`.

## Artefacts (2/12)

Le stockage des artefacts est gratuit en dépôt public, facturé en privé (≈ 68 Go produits par jour
et 836 Go gardés le 2/12, surtout des captures). D'où :

- **Tests visuels** : une part réussie ne publie que ses listes (`*.txt`, `*.md`, gardées 1 jour) ;
  les captures ne sont publiées que si la part échoue ou sur demande de références (3 jours).
  L'artefact « tests-visuels » (`rapport.html`) n'existe que si une part a échoué, ou sur lancement
  manuel. `tools/refs-from-ci.sh` n'a besoin que des captures changées, donc d'une part en échec.
- **Builds** : gardés 5 jours sur une PR, 14 jours sur `develop`.
- **Tests de logique** : journaux gardés 5 jours.
- **Steam sous Windows** (machine Windows de GitHub) : sur `develop`, à la main, ou sur une PR qui
  touche à GodotSteam ou à l'export (`steam-fetch.sh`, `export.sh`, `steam_bridge.gd`,
  `steam.json`, `export_presets.cfg`, `project.godot`, `build.yml`) ; l'étiquette `steam` le force.

## Fusionner par lots

Quand plusieurs PR attendent, les fusionner une par une force chacune à se remettre à jour, refaire
ses références et repasser la CI. Un lot ne fait tout cela qu'une fois :

```
git checkout -B <branche-du-lot>      # branche neuve
tools/merge-batch.sh 152 153 154      # repart de origin/develop et fusionne les PR dans l'ordre
git push -u origin <branche-du-lot>
```

1. Ouvrir la PR du lot vers `develop`, titre « Lot : #152, #153, #154 ».
2. Si les tests visuels montrent des écarts attendus : `tools/refs-from-ci.sh --in-ci`, puis `--pull` et `git push`.
3. CI verte : fusionner la PR du lot **par un commit de fusion** (pas de squash ni de rebase). GitHub
   marque alors chaque PR du lot comme fusionnée, puisque ses commits sont dans `develop`.

Un conflit qui ne touche que des références visuelles est résolu en gardant la version de la PR (la
CI les refait à l'étape 2). Tout autre conflit laisse la PR de côté : le script la signale, elle se
rebase à part ou entre dans le lot suivant. Une PR qui reçoit un commit après la création du lot
reste ouverte : la remettre dans un lot ou la fusionner à part.

Pas de file de fusion GitHub (merge queue) : elle n'existe que pour les dépôts d'une organisation.

## Rendus lourds sur la machine GPU

Films, bande-annonce, grandes captures et robot d'aventure peuvent tourner sur une instance GPU
d'OVH allumée à la demande (workflow « Rendus GPU », `tools/gpu-run.sh`) : voir
[gpu-ovh.md](gpu-ovh.md). Les tests visuels et les bancs des PR restent sur les machines de GitHub.

## Un push qui ne lance aucune CI (4/12)

Vu après `refs-from-ci.sh --pull` + `git push` (PR N, T, V1) : aucun workflow sur le nouveau commit. Les 11 PR
dont le dernier commit est un « Références visuelles prises dans la CI » ont pourtant toutes leurs 5 runs
(contrôlé le 4/12) : le cas n'est pas systématique, et je n'ai pas pu le reproduire. Causes connues de GitHub,
par ordre de probabilité :

1. **La PR est en conflit avec `develop`** : GitHub ne lance alors aucun workflow `pull_request`. Un push de
   références juste après un rebase d'un autre chantier sur les mêmes PNG y mène. Vérifier :
   `gh api repos/Dranto/Tree/pulls/<n> --jq .mergeable_state` (`dirty` = conflit). Remède : fusionner `develop`
   dans la branche, pousser.
2. Webhook en retard ou panne de GitHub Actions (status.github.com) : attendre quelques minutes.
3. Commit contenant `[skip ci]` ou `[ci skip]` dans son message : ne jamais l'écrire.

Si rien de cela, lancer à la main sur la branche (tous les workflows ont `workflow_dispatch`) :

```
for w in tests tree-tests visual-tests build; do gh api -X POST repos/Dranto/Tree/actions/workflows/$w.yml/dispatches -f ref=<branche>; done
```

Les runs manuels s'attachent au commit de tête et s'affichent dans la PR. Pas de commit vide, pas de fermeture
et réouverture de la PR pour « réveiller » la CI.

## Durée des parts visuelles (4/12)

Chaque part « visual (k) » échoue si la somme de ses scénarios dépasse 600 s (`visual-tests.yml`). Les parts
variaient de 390 à 622 s sur des runs verts de develop, parce que les poids de répartition (`WEIGHT` dans
`tools/visual-tests.sh`) dataient du 24/11 : `combat` pesait 68 au lieu de 102, `bord` 19 au lieu de 89, `cycle` et
`frontieres` comptaient 20. Les poids sont refaits d'après trois runs ; la répartition prévue est maintenant de
396 à 409 s par part. Après un gros ajout de scénarios, remettre les poids à jour avec les `durees.txt` des
artefacts `tests-visuels-part-*` (le budget de 600 s reste le garde-fou).

**Piège rencontré (4/12) : les décors cuits sont mis en cache sur disque** (`user://decor`, `user://sprites`) par le
premier scénario qui en a besoin. Les références de `boss` (`coeur_fletri`, `coeur_siege`) ont été prises avec ce
cache déjà rempli par `combat` ; cuites à neuf, elles diffèrent de 0,056 % des pixels (seuil 0,05 %). Le
rééquilibrage des parts avait mis `boss` après `galerie` : échec déterministe. `tools/visual-tests.sh` garde
donc `boss` dans la même part que `combat`, après lui. Reproduit en local : vider `~/.local/share/godot/app_userdata/<projet>/decor`
puis `TEST_ONLY=boss tools/visual-tests.sh` (écart), relancer (exact). Autre scénario qui échoue après un
redécoupage avec de petits écarts : suspecter la même chose.
