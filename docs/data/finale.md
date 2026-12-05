# Finale

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

`finale.json` décrit le combat final et la fin de l'aventure. Il se joue avec n'importe quel nombre de régions : la finale s'ouvre quand `Regions.all_purified` est vrai.

```json
"boss": {"script": "res://scripts/boss_finale.gd", "name": "La Flétrissure", "bar_color": "cendre",
         "phases": ["…", "…", "…"], "arena": {"radius": 520, "radius_min": 370, "radius_collapse": 380, "life_color": "seve/clair"},
         "reward": {"points": 3}},
```

- **Ouverture** (`finale_arena.gd`, `main.finale`) : toutes les régions purifiées, le drapeau `finale_ouverte` est posé ; une brèche s'ouvre au pied de la graine (`descent_point()`, 150 px au sud du sanctuaire de la Graine). S'y tenir une seconde fait descendre le joueur **sous la graine** : l'arène est un creux hors du carré du monde (`CAVE`), où rien ne naît et qu'aucun Flétri du monde ne suit. Le puits de lumière où l'on arrive fait remonter (hors combat) ; s'avancer vers le centre réveille le boss.
- **Combat** : comme une arène de région (`finale_arena.gd` étend `boss_arena.gd`) : barre, phases (`phases`, trois). En phase 3, la Flétrissure prend sa seconde forme (invulnérable le temps de la transformation) et le creux s'effondre : il ne reste qu'une île de `radius_collapse` au-dessus du gouffre (`radius_min` sert seulement au resserrement des arènes de région). Mourir ramène au dernier sanctuaire, la sève attend près de la brèche (`entrance()`), le boss se rendort ; `stat_finale_essais` compte les combats perdus. Une partie sauvegardée sous la graine reprend au pied de la graine.
- **Victoire** : `finale_vaincue`, `reward › points` (une seule fois, clé `finale_boss`), `stat_finale_fin` (temps de jeu) ; le creux refleurit, puis la fin jouée dans le monde (`world_ending.gd`, `quest_ui.world_ending`), sans écran ni pause : le joueur remonte au pied de la graine, des vagues de vie partent de la graine vers tout le monde et le nom du jeu (`Loc.game_name`, « Arborescence ») pousse en grand dans l'herbe au pied de la graine : c'est tout le générique, sans autres noms ni remerciements. Elle pose `fin_aventure_vue` et ne revient plus ; le nom reste écrit.
- **Boss** (`boss_finale.gd`, sur `BossBase`) : un trait de chaque région, deux nouveaux par phase : épines (Ronce) et spores (Spore), puis sève (siphon qui la soigne) et vent (rafale qui repousse), puis lumière (rayons) et racines (ligne qui jaillit jusqu'au joueur) ; des rejetons dès la phase 2. Robot : `tools/godot.sh --headless --fixed-fps 60 -- --autotest=boss --region=finale` (build de test au niveau 20, points dans la première branche).
- **Musique** (crochets de la tâche H) : `data/audio.json › regions › finale` (sons `boss`, et `music` pour le combat) et `› generique` (`music` du générique). Sans `music`, la musique du monde.
- **Sauvegarde** : format 5. Une sauvegarde plus ancienne qui avait vu l'ancienne fin (`fin_aventure_vue` sans `finale_vaincue`) perd ce drapeau : la finale s'ouvre au chargement.

`check_data.gd` contrôle le fichier (script BossBase, trois phases, couleurs, textes).

Depuis le jalon 15, la victoire n'ouvre plus la fin à la surface : la Flétrissure s'enfonce et le sol s'ouvre sous la graine (le puits, voir « Étages ») ; la fin se joue au fond. Une partie qui avait déjà vu la fin à la surface (`fin_aventure_vue` sans `fin_au_fond`) garde son nom et son fruit au pied de la graine.
