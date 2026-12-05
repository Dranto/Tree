---
name: pr-develop
description: Ouvrir, suivre et fusionner une PR d'Arborescence vers develop (vérifications, étiquettes perf/build/steam, porte visuelle, fusion par lot). À lire avant toute PR.
---
# PR vers develop

1. **Branche** partie de `origin/develop` (jamais de la branche par défaut du dépôt).
2. **Avant de pousser** :
   - `tools/godot.sh --headless --import` (erreurs de script) ;
   - `tools/unit-tests.sh <nom> …` pour les seuls tests touchés (la suite complète tourne en CI) ;
   - nouveau script ou en-tête `##` changé : `python3 tools/index-scripts.py` ;
   - texte affiché ajouté : `tools/i18n.sh` (aucun texte en dur hors traduction) ;
   - changement d'image voulu : skill `refs-visuelles`, références livrées dans la même PR.
3. **PR** vers `develop`, corps en français : ce qui change, ce qui a été vérifié (commandes et
   résultats), écarts d'équilibrage notés sans les corriger. Mettre en tête les lignes
   d'attribution que donne la session, assigner `Dranto` puis demander sa relecture (deux appels
   séparés), puis s'abonner à l'activité de la PR.
4. **Étiquettes** (la CI d'une PR ne lance sans elles que logique, visuels et arbre) :
   - `perf` : la PR vise un gain de perf ou risque d'en coûter (banc en paires contre develop) ;
   - `build` : Antoine veut tester le build de cette PR ;
   - `steam` : forcer la vérification GodotSteam sous Windows.
5. **Porte visuelle** (règle du 5/12) : petit changement visuel = fusion dès CI verte, captures
   avant/après jointes à la PR. Grand changement (décor d'un étage ou d'une région, boss, DA,
   héros) = capture validée par Antoine avant fusion.
6. **Fusion** : seulement si la note du chantier dit « fusion dès CI verte », sinon accord
   d'Antoine. Plusieurs PR prêtes en même temps : `tools/merge-batch.sh N1 N2 …` (une PR de lot,
   fusionnée par commit de fusion). Conflit avec develop : fusionner `origin/develop` dans la
   branche, pas de rebase forcé sur une PR ouverte.
7. **Après la fusion** : verser les leçons durables dans la note de sujet de la mémoire, supprimer
   la note du chantier, corriger sa ligne « En cours » du sommaire.

Détails CI : `docs/ci.md`. Tests instables connus : notes `ci-fiabilite-4-12` et `chasse-bugs-*`.
