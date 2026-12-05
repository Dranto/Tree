---
name: robot-long
description: Lancer les robots longs d'Arborescence (aventure.sh, zone.sh, balance.sh --run, mesure d'équilibrage) en arrière-plan, suivre leurs journaux et ranger les résultats.
---
# Robots longs

Trop longs pour la CI ordinaire (20 à 40 min par passage) : toujours **en arrière-plan** dans le
conteneur (choix d'Antoine : dans le cloud, tout de suite), sans tenir le tour avec une boucle.

| Besoin | Commande | Journaux |
| --- | --- | --- |
| Aventure complète (2 variantes) | `tools/aventure.sh` | `godot/autotest/aventure/` |
| Essai rapide jusqu'à une région | `tools/aventure.sh --jusqua=spore` | idem |
| Cycle 2 du NG+ | `tools/aventure.sh --cycle=2` | idem |
| Descente seule | `tools/aventure.sh --etage=1` | idem |
| Démo | `tools/aventure.sh --demo --niveau-max=22` | idem |
| Une région, plusieurs graines | `tools/zone.sh --region=<id>` | `godot/autotest/zone/` |
| Équilibrage des builds | `tools/balance.sh` ; partie complète `tools/balance.sh --run` | `godot/autotest/balance-run/` |
| Mesure d'équilibrage | `tools/mesure-equilibre.sh` | voir son en-tête |

- Lire la fin d'un journal (résumé) plutôt que tout le fichier ; `grep -n "BLOQU\|ÉCHEC"`.
- Garder les journaux utiles dans `/mnt/project-files/builds/<chantier>/robot/` (le conteneur est
  effacé) et les lier dans la PR.
- Équilibrage : noter les écarts, ne rien corriger sans demande d'Antoine.
