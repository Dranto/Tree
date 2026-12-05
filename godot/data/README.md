# Données du jeu

Ce dossier décrit ce que font les nœuds de l'Arbre de vie. Le code (`scripts/skill_tree.gd`) ne décide que de la forme de l'arbre ; les statistiques, les branches, les nœuds clés et les compétences se modifient ici, sans toucher au code.

Après chaque modification, vérifier les données :

```
tools/godot.sh --headless -s res://scripts/check_data.gd
```

La commande signale les fautes de frappe (statistique, opération ou action inconnue), les nœuds qui ne seraient plus reliés à la graine, et renvoie le code 1 en cas d'erreur. Le jeu affiche les mêmes erreurs au lancement.

## Fichiers

| Fichier | Contenu |
| --- | --- |
| `tree.json` | Ordre des branches autour de la graine, progression des valeurs par anneau (`ring_scale`), force des nœuds notables (`notable_factor`), nœud de la graine. |
| `stats.json` | Les statistiques du personnage : libellé, valeur de base, bornes, arrondi. |
| `branches/<id>.json` | Une branche : nom, couleur, effets des petits nœuds, bonus et noms des nœuds notables, nœuds clés, résonance, grappes écrites à la main. |
| `borders/<a>-<b>.json` | Une frontière hybride entre deux branches voisines : grappes à cheval sur la limite des deux secteurs. Voir « Frontières hybrides ». |
| `grafts.json` | Les greffes : objets à poser dans la couronne de greffes (nom, effets, d'où elles viennent, dessin). |
| `crown.json` | La couronne de greffes : emplacements au départ, gagnés par région purifiée, par boss, par étage de la descente fait et à la finale, plafond. Voir « Greffes ». |
| `respec.json` | Oubli de nœuds et builds enregistrés : nombre d'emplacements de build (3 à 5), anneaux où l'oubli est gratuit, coût de l'oubli plus loin (part de la barre d'expérience du niveau en cours, par anneau, plafonnée), gratuité au sanctuaire. Changer de build hors sanctuaire coûte l'oubli des nœuds qui disparaissent. Valeurs indicatives (équilibrage final). |
| `regions/<id>.json` | Une région du monde, tout entière : sol, décor, apparitions, sanctuaires, autels, secret, Cœur, boss, fin. Voir « Régions ». |
| `skills.json` | Réglages des compétences actives (recharge, rayon, dégâts, texte). |
| `builds.json` | Builds types joués par le robot d'équilibrage (`tools/balance.sh`), chacun avec sa branche (`branch`). |
| `conditions.json` | États utilisables dans un `if`, avec leur texte d'affichage. |
| `difficulty.json` | Difficulté (`scripts/difficulty.gd`) : menace des ennemis (`threat` : par niveau, selon la profondeur dans la région, par Cœur purifié, plafond), effet de la menace sur leurs statistiques (`scaling`), courbe d'expérience et durée visée par niveau (`xp`), apparitions (`spawn` : cadence, plafond d'ennemis et salves près de la graine et au fond de la région), modes Facile / Normal / Difficile (`modes`), élites (`elites` : chance près/loin, niveau minimal, nombre en vie, chance d'un second modificateur, multiplicateurs de vie, dégâts, taille et expérience, chance de greffe, sortes exclues, et `affixes` : nom affiché, couleur, poids et réglages de chaque modificateur). Vérifiée par `check_data.gd` ; le rythme se mesure avec `tools/balance.sh --run`. |
| `cycles.json` | Cycles du New Game+ (`scripts/cycles.gd`, autoload `Cycles`, jalon 14) : réglages par cycle (`cycles` › `"1"`, `"2"`, `"3"`…, une clé par système : `threat_floor`, `mix`, `elites` pour les monstres, `bosses` pour les boss exaltés (sous-clés par région), `tint` pour le monde fané, `grafts`, `crown` pour les greffes de cycle). `Cycles.value(clé, défaut)` lit le cycle en cours ; au-delà du dernier cycle décrit, on retombe sur le dernier qui donne la clé, et seules les clés de `per_cycle_after` montent encore d'autant par cycle, jusqu'à `caps`. Le cycle 1 est neutre. `-- --cycle=N` impose un cycle pour essayer. Vérifié par `tests/cycle_test.gd`. |
| `etages.json` | Descente sous les racines (`scripts/etages.gd`, autoload `Etages`, jalon 15) : un bloc par étage (loi, palette, carte, chambres, gardiens, épreuve, ennemis) et `defaut`. Voir « Étages ». Vérifié par `tests/etages_test.gd`. |
| `keywords.json` | Mots-clés colorés des textes (`scripts/rich_text.gd`, jalon 14.5) : huit catégories (dégâts, poison, vie, vitesse, critique, saignement, défense, recharge), chacune avec sa couleur (et une plus tranchée pour les modes d'accessibilité), son glyphe dessiné et ses mots français et anglais (`dégât*` : le `*` accepte la fin du mot), plus les expressions à laisser en texte simple (`ignore` : « Arbre de vie »). Vérifié par `tests/rich_text_test.gd`. |
| `demo.json` | La démo Steam (`scripts/demo.gd`, jalon 12) : régions ouvertes (Ronce), réglages de la ronce qui ferme les autres. Voir « Démo ». |
| `objectives.json` | Les objectifs : principaux (dans l'ordre), facultatifs, chacun rattaché à sa région, et la fin de l'aventure. Voir « Objectifs ». |
| `attack.json` | L'attaque de base du Porte-Graine (`scripts/attack.gd`) : forme de départ, formes (graine, échardes, fouet, ronces vives, spores lobées, dards fongiques) et modificateurs cumulables, réglage des formes en écho. Voir « L'attaque de base ». |
| `synergies.json` | Synergies de l'attaque de base : bonus quand deux formes, familles ou modificateurs se croisent (`scripts/attack.gd`). Voir « L'attaque de base ». |
| `feel.json` | Ressenti du combat (`scripts/fx.gd`), réglages d'image seulement (aucune puissance) : arrêt sur image dosé par coup (`hitstop` : critique, coup lourd, critique sur un boss, morts, mort d'élite, changement de phase et mort d'un boss ; un arrêt « fort » passe outre le délai), secousse (`shake`), seuil d'un coup lourd (`heavy`, part de la vie maximale), recul visible et éclair du coup (`recoil`), éclats et étoile des critiques (`sparks`), traits et voile des morts (`death`). Les options `Settings.shake_strength()`, `flash_strength()` et `hitstop_strength()` multiplient ces valeurs. Vérifié par `tests/feel_test.gd`, qui contrôle aussi que toute attaque annoncée dure au moins `Anim.DUREE["annonce_min"]`. |
| `enemies.json` | Sortes d'ennemis (`kinds` : statistiques, comportement `chase`/`shooter`/`charger`/`nest`/`kite`/`guard`/`bomber`/`puddler`/`splitter`/`lichen` et ses réglages, `region`, `resist` par branche, `poison_resist` : part du poison ignorée, `no_affix` : modificateurs d'élite interdits, `art` : silhouette dessinée par `scripts/enemy_art/<art>.gd` au lieu de `fletri_art.gd`), Flétris ordinaires (`ordinary` : poids, `min_level` niveau d'apparition, `max_alive` nombre maximal en vie) Le comportement `<nom>` est le fichier `scripts/enemy_behaviors/<nom>.gd` (classe `EnemyBehavior`). Les apparitions de chaque région sont dans son fichier (`regions/<id>.json`, `spawn`). Les élites sont réglées dans `difficulty.json`. Les trois premières sortes sont les Flétris d'origine. |

## Sections (une par fichier, dans `docs/data/`)

Chaque format est décrit dans son propre fichier, pour n'ouvrir que celui qui sert.

| Section | Fichier |
| --- | --- |
| Les effets | [`docs/data/effets.md`](../../docs/data/effets.md) |
| Nœuds originaux des parties générées | [`docs/data/noeuds-originaux.md`](../../docs/data/noeuds-originaux.md) |
| Grappes écrites à la main | [`docs/data/grappes.md`](../../docs/data/grappes.md) |
| Frontières hybrides | [`docs/data/frontieres.md`](../../docs/data/frontieres.md) |
| L'attaque de base | [`docs/data/attaque.md`](../../docs/data/attaque.md) |
| Résonance de branche | [`docs/data/resonance.md`](../../docs/data/resonance.md) |
| Greffes | [`docs/data/greffes.md`](../../docs/data/greffes.md) |
| Régions | [`docs/data/regions.md`](../../docs/data/regions.md) |
| Son et ambiance | [`docs/data/son.md`](../../docs/data/son.md) |
| Points et greffes du monde | [`docs/data/points-du-monde.md`](../../docs/data/points-du-monde.md) |
| Trouvailles | [`docs/data/trouvailles.md`](../../docs/data/trouvailles.md) |
| Objectifs | [`docs/data/objectifs.md`](../../docs/data/objectifs.md) |
| Démo | [`docs/data/demo.md`](../../docs/data/demo.md) |
| Finale | [`docs/data/finale.md`](../../docs/data/finale.md) |
| Étages | [`docs/data/etages.md`](../../docs/data/etages.md) |
| Ajouter du contenu | [`docs/data/ajouter-du-contenu.md`](../../docs/data/ajouter-du-contenu.md) |
| Équilibrage des builds | [`docs/data/equilibrage-builds.md`](../../docs/data/equilibrage-builds.md) |
| Traduction | [`docs/data/traduction.md`](../../docs/data/traduction.md) |
| Rejouer un boss (jalon Vitrine, lot R) | [`docs/data/rejouer-boss.md`](../../docs/data/rejouer-boss.md) |
