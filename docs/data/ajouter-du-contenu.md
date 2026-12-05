# Ajouter du contenu

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

- **Un nœud clé ou modifier une branche** : éditer `branches/<id>.json`. Les nœuds clés sont placés dans l'ordre aux anneaux 4, 8 et 12.
- **Une grappe, une maîtrise, une mutation, un nœud flétri** : ajouter une entrée à `clusters` dans la branche (voir « Grappes écrites à la main »).
- **Une frontière hybride** : un fichier `borders/<a>-<b>.json` entre deux branches voisines (voir « Frontières hybrides »).
- **Une région** : voir « Régions » et « Ajouter une région » dans le README du projet.
- **Une compétence** : son fichier `scripts/skills/<id>.gd` (classe `Skill` : `cast`, `tick` facultatif) et ses réglages dans `skills.json`.
- **Un comportement d'ennemi** : `scripts/enemy_behaviors/<nom>.gd` (classe `EnemyBehavior` : `step`, `draw_attack`, `on_death`), nommé par `behavior` dans `enemies.json`.
- **Le dessin d'une sorte hors de `fletri_art.gd`** : `"art": "<nom>"` dans sa sorte de `enemies.json`, et le fichier `scripts/enemy_art/<nom>.gd` (fonctions statiques `body_color(kind_id)` et `draw(ci, kind_id, pos, r, face, t, o)`). Les Flétris des plateaux sont dans `enemy_art/vent.gd`.
- **Comportements des plateaux de Vent** : `diver` (le Piqueur tourne autour du joueur puis plonge en ligne droite : `orbit`, `windup`, `dive_speed`, `dive_dist`, `charge_damage`, `recover`), `blower` (le Souffleur garde ses distances et souffle en cône : `keep_min`, `keep_max`, `range`, `cone`, `windup`, `blow_damage`, `blow_push`, `blow_time`), `glider` (le Planeur prend de la hauteur quand on l'approche et esquive alors tout coup direct, `EnemyBehavior.dodge` : `reach`, `flee`, plumes `shots`, `spread`, `shot_speed`, `shot_damage`, `shot_life`). `"no_push": true` : la sorte ne recule ni ne se laisse aspirer (le Menhir).
- **Comportements de la forêt pétrifiée (Racine)** : `burrower` (la Mandragore s'enfonce sous terre et file sous le joueur, au plus `burrow_time` s à `burrow_speed`, intouchable par les coups directs, inoffensive au contact (`EnemyBehavior.harmless`) et ignorée par le tir automatique (`EnemyBehavior.hidden`) ; elle marque son cercle (`windup`), jaillit (`burst_radius`, `burst_damage`) et reste sonnée (`recover`) ; `range`, `cooldown`), `slam` (le Tertre lève les poings et frappe le sol autour de lui : `range`, `windup`, `slam_radius`, `slam_damage`, `recover`) ; le Termite suit `chase`, le Scarabée `charger`. `"armor_pierce": 0.6` : part de l'armure du joueur que les coups de la sorte ignorent (`player.take_hit` lit `armor_pierce` sur la source du coup ; un boss la pose le temps d'un coup, comme le pieu de l'Ancien pétrifié). `"no_root": true` : l'enracinement de Racine ne tient pas la sorte (le Tertre ; un boss le déclare dans son script).
- **Une statistique** : l'ajouter dans `stats.json`, puis la lire dans le code avec `Game.stats["nom"]`.
- **Une action ou un évènement** : écrire l'action dans `scripts/effect_actions.gd` et la déclarer dans `Content.ACTIONS` (`scripts/content.gd`) ; pour un évènement, l'ajouter à `Content.EVENTS` et appeler `Game.fire("nom", {...})` à l'endroit voulu.
- **Un état pour les conditions** : le déclarer dans `conditions.json` et le tenir à jour avec `Game.set_state("nom", valeur)`.

Pour une version exportée du jeu, ajouter `*.json` aux fichiers à inclure dans les réglages d'export de Godot.
