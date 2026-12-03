# CI sur nos propres machines (runners auto-hébergés)

Pour passer le dépôt en privé sans payer les minutes de GitHub (≈ 190 000 par mois le 2/12, étude :
https://claude.ai/artifact/34Uj44qsmpfrxEXhtP8nRT), les jobs Linux de la CI peuvent tourner sur une
machine à nous. GitHub, les PR, les checks et les outils des sessions (`merge-batch.sh`,
`refs-from-ci.sh --in-ci`) ne changent pas.

## Bascule par une variable

Les jobs Linux des workflows (banc, builds, tests de logique, arbre de vie, tests visuels) prennent
leur machine dans la variable de dépôt `CI_RUNS_ON` (Settings > Secrets and variables > Actions >
Variables) :

| `CI_RUNS_ON` | Où tournent les jobs |
| --- | --- |
| absente | machines de GitHub (`ubuntu-24.04`), comme avant |
| `["self-hosted","ci"]` | nos runners (étiquette `ci`) |

Revenir en arrière = supprimer la variable.

Les **tests visuels** ont leur propre variable, `CI_VISUAL_RUNS_ON` (même valeur) : le rendu logiciel
diffère un peu d'un processeur à l'autre, donc les références ne valent que pour une sorte de machine.
Ne la poser qu'en même temps que la fusion des références prises sur nos runners
(`tools/refs-from-ci.sh --in-ci` lancé avec la variable posée sur une branche, puis `--pull`).
Le 3/12, poser les deux ensemble avec seulement 4 runners a fait attendre les PR plus de 30 minutes.

Les deux jobs « steam windows » restent sur une machine Windows de GitHub, et `gpu-rendus.yml` garde son propre choix de machine.

## Installer une machine (≈ 15 minutes)

1. Une machine Ubuntu 24.04, au moins 16 cœurs logiques et 32 Go (une instance Public Cloud d'OVH
   pour l'essai, puis un serveur dédié type Rise-S).
2. En root sur la machine :

   ```sh
   git clone --depth 1 --branch develop https://github.com/Dranto/Tree /opt/Tree
   sudo /opt/Tree/tools/ci-runner/setup.sh                       # paquets, utilisateurs, Godot
   sudo RUNNER_TOKEN=XXXX /opt/Tree/tools/ci-runner/setup.sh     # inscrit les runners
   ```

   Le jeton vient de Settings > Actions > Runners > New self-hosted runner (valable une heure, à usage
   unique pour tous les runners de la machine). Une fois le dépôt privé, cloner avec un accès.
3. Les runners apparaissent dans Settings > Actions > Runners (`<machine>-1`, `-2`…). Lancer un run
   à la main sur une branche, avec la variable posée, et comparer durées et résultats.

`setup.sh` crée un runner par tranche de 4 cœurs (`CORES_PAR_RUNNER`), ou `RUNNERS` runners qui se
partagent les tranches (le 3/12 : 8 runners sur les 16 cœurs de la c3-32, deux par tranche), chacun avec son
utilisateur Unix (son `HOME`, donc son `user://` et ses caches) et sa tranche de cœurs
(`CPUAffinity`, donc `nproc` = 4 : un test de logique ne lance pas 16 Godot d'un coup). À deux par
tranche, un banc peut partager ses cœurs avec un autre job : les bancs en paires (base et PR alternées
sur la même tranche, marge de 8 %) restent valables, mais un faux rouge devient un peu plus probable ;
s'ils se multiplient, réserver des runners aux bancs (étiquette à part). Les dossiers de travail de plus de
3 jours sont effacés chaque nuit.

## Points à surveiller au premier essai

- **Tests visuels** : le rendu logiciel (llvmpipe) peut différer d'un processeur à l'autre. Si des
  captures changent seulement à cause de la machine, reprendre les références sur nos runners
  (`tools/refs-from-ci.sh --in-ci`), une fois, avec la variable posée.
- **Banc de performance** : les budgets fixes (`COEUR_BUDGET_MS`…) ont été réglés sur les machines
  de GitHub ; seuls les bancs en paires font échouer le job, ils restent valables.
- **File d'attente** : une PR lance jusqu'à 14 jobs. Avec 4 runners, ils passent par vagues ; voir
  les durées réelles avant de dimensionner le serveur dédié.
- **Sécurité** : en dépôt public, n'importe quelle PR venant d'un fork pourrait lancer du code sur
  nos runners. Ne poser la variable qu'au moment du passage en privé, ou n'accepter aucune PR de fork
  (Settings > Actions > General > « Require approval for all outside collaborators »).
