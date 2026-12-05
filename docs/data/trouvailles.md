# Trouvailles

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

Petits secrets et contenus facultatifs (plan du 3/12) : une énigme ou un défi qui se résout par un geste de jeu propre à la zone, sans texte ni écran. Socle : `scripts/curiosite.gd` (classe `Curiosite`) ; chaque sorte est un script `scripts/curiosites/<sorte>.gd` qui l'étend.

```json
"curiosites": [{"id": "ronce_haie", "sorte": "haie", "dist": 1650, "side": -0.4, "points": 1, "graft": "greffe_belier"}]
```

| Clé | Rôle |
| --- | --- |
| `id` | Unique dans tout le jeu (drapeaux `curio_<id>` une fois résolue, `curio_<id>_vu` quand le héros est passé à moins de `vu` px, 220 par défaut ; point d'arbre sous la clé `curio_<id>`). |
| `sorte` | Script `res://scripts/curiosites/<sorte>.gd` ; `script` donne un autre chemin (tests). Le reste de l'entrée est libre et lu par la sorte (`data`). |
| `points`, `graft` | Récompense de `solve()` : points d'arbre (1), greffe prévue au sol ; au New Game+, une greffe de cycle des secrets si on l'a déjà (`Game.reward_graft(graft, "secret")`). `vie` : rayon de la vague de vie (150). |
| Surface | Dans `regions/<id>.json` : `dist` et `side` comme les autels ; `libre: false` pour ne pas être écartée des buissons, `rayon` (70) pour la place à libérer ; `clairiere` (px, 0 par défaut) : le décor cuit dégage une clairière de ce rayon autour et un passage y mène (`decor_compose.gd › clearings`), à régénérer avec les références de la région. |
| Étage | Dans `etages.json › etages › <n> › curiosites` : `chambre` (id d'une chambre ou `puits`) et `decalage` `[x, y]`, ou `couloir` `[a, b]` et `t` (0 à 1). Posées par `etage_map.gd › _build_curiosites` à chaque montage d'étage. |
| Nappe (III) | `creux` (`{r, fond, ilot, haut}`) : la loi de la marée (`etage_maree.gd`) creuse une cuvette à cette place et y pose un haut-fond caché avant de cuire son relief ; le décor l'évite (`Maree.keeps_clear`). `maree › grande` (`{toutes, basse}`) : une marée sur `toutes` descend jusqu'à `basse` (grande marée basse). Sortes : `maree_basse` (la cuvette, sa moule et sa perle), `graine_noyee` (`echoue` : chambres où la graine s'échoue, dans l'ordre du tour). |

Une sorte surcharge `setup()` (préparer), `tick(delta, dist)` (son énigme à pas fixe, tant qu'elle n'est pas résolue), `on_solved()` (montrer ce qui change) et `restore()` (partie chargée déjà résolue : état final, sans récompense), dessine dans `_draw()` ou ses propres nœuds, et appelle `solve(at)` quand l'énigme est faite. Les trouvailles posées sont dans le groupe `curiosite` (`id`, `region`, `etage`) ; `main.curiosites` et `etage_map.curiosites` les gardent. Test : `tests/curiosite_test.gd`.

### Masques d'avant

`masques.json` : dix masques fendus de Porte-Graine d'avant (`scripts/masques.gd`, classe `Masques`), un par région de surface, un par étage (I à III) et un au fond. Chacun se ramasse au contact (`scripts/masque_avant.gd`), sans récompense propre, et s'accroche à une pierre du sanctuaire de la Graine à la visite suivante (`scripts/masques_graine.gd`). Dessins : `scripts/creature_art/heros/masques_avant.gd` (un par id, chacun avec un trait de sa zone).

| Clé | Rôle |
| --- | --- |
| `contact` | Distance (px) à laquelle le héros ramasse un masque. |
| `greffe`, `greffe_a` | Greffe qui tombe au pied des pierres quand `greffe_a` masques y sont accrochés (drapeau `masque_greffe`). |
| `porter_a` | Masques accrochés qu'il faut pour en porter un : se tenir devant une pierre (place marquée par l'invite commune) fait porter ses masques l'un après l'autre, puis rend celui du build. Apparence seulement (`hero_look.gd › masque`, `esprit.gd`). |
| `masques[]` | `id` (un dessin de `masques_avant.gd › IDS`), puis en surface `region`, `pres_de` (id d'une trouvaille de la région) et `ecart` [x, y] ; sous terre `etage` (1 à 3, 4 = le fond), `chambre` et `decalage` [x, y], `apres` (drapeau sans lequel il n'apparaît pas : `fond_vaincu`). `pierre` (région du gardien de la pierre, ou `fletrissure`) et `crochet` (0, 1 : deux masques au plus par pierre). |

Drapeaux, tous gardés au New Game+ (`Cycles.KEEP_PREFIXES`) : `masque_<id>` (ramassé), `masque_<id>_pierre` (accroché), `masque_greffe`, `masque_porte` (id du masque porté, vide pour celui du build). Les masques posés sont dans le groupe `masque` (`id`, `etage`, 0 en surface) ; `main.masques` (surface), `etage_map.masques` (étage en cours). `check_data.gd` vérifie le fichier (`Masques.validate()`). Test : `tests/masques_test.gd` ; captures : `tests/masques_captures.gd`.
