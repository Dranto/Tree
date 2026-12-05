# L'attaque de base

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

L'attaque de base part toute seule à sa cadence. Elle a une **forme** et des **modificateurs**, donnés par les nœuds (`attack_form`, `attack_mod`), les choix des maîtrises et les greffes. Rien n'est sauvegardé en plus : l'attaque est recalculée depuis les nœuds appris (`Game.attack()`, `scripts/attack.gd`). Sans aucun effet, c'est la forme `start` (`graine`), avec exactement les chiffres de l'ancien tir.

```json
{
  "start": "graine",
  "forms": {"fouet": {"name": "Fouet", "desc": "…", "kind": "melee", "tags": ["corps_a_corps"], "branch": "ronce",
                      "element": "epine", "priority": 2, "damage": 1.5, "rate": 0.8, "range": 135, "arc": 1.9, "knockback": 12}},
  "mods": {"fourche": {"name": "Fourche", "text": "… +{v} branche(s).", "stack": "sum", "forms": ["graine", "echarde", "ronce_vive"], "angle": 0.42, "factor": 0.6}}
}
```

**Champs d'une forme**

| Champ | Rôle |
| --- | --- |
| `name`, `desc` | Nom et phrase de l'infobulle. |
| `kind` | `projectile` (éventail de projectiles), `melee` (coup en arc autour du joueur) ou `beam` (rayon instantané qui traverse tout jusqu'à la portée : `width` sa largeur, `spread` l'écart entre rayons, la statistique `projectiles` leur nombre). |
| `crit` | Chance de critique ajoutée aux coups de la forme (le rayon d'aube vise juste). |
| `tags` | Familles du coup : chacune multiplie les dégâts par sa statistique (`projectile_damage`, `melee_damage`, `area_damage`), comme pour les compétences. `trap_tags` : familles du piège d'une ronce vive. |
| `branch` | Branche du coup (`ronce`, `spore`) : résistance des ennemis de sa région, bonus « se battre chez soi ». |
| `element` | Élément de la charte pour le dessin (`seve`, `epine`, `saignement`…). |
| `priority` | Règle de priorité entre formes, voir plus bas. |
| `damage`, `rate`, `range` | Facteur des dégâts de base, facteur de la vitesse d'attaque (`fire_rate`), portée en pixels. |
| `speed`, `spread`, `pierce`, `size` | Projectiles : vitesse, écart entre projectiles de l'éventail (la statistique `projectiles` en donne le nombre), perforation ajoutée à `pierce`, facteur de `projectile_size`. |
| `burst`, `burst_gap`, `jitter` | Rafale : nombre de tirs par attaque, écart entre eux (s), petit écart d'angle d'un tir à l'autre. |
| `arc`, `knockback` | Corps à corps : ouverture de l'arc (radians), recul. |
| `lob`, `burst_radius`, `cloud_radius`, `cloud_duration`, `cloud_damage`, `cloud_tick`, `cloud_max` | Spores lobées : la spore vole en cloche jusqu'à la cible (au plus la portée), sans rien toucher en vol ; à l'arrivée elle blesse tout dans `burst_radius` (× `area`, × `taille`) et laisse un petit nuage (`cloud_damage` : part des dégâts du coup par seconde). |
| `trap_radius`, `trap_duration`, `trap_damage`, `trap_tick`, `trap_root`, `trap_max` | Ronce vive : le piège planté là où la graine tombe (rayon × `area`, durée, dégâts par seconde en part des dégâts de base, à-coups, immobilisation à l'entrée, nombre de pièges à la fois). |

**Formes cumulées (échos).** Toutes les formes acquises tirent. La **forme principale** est choisie par la règle de priorité : la `priority` la plus haute l'emporte (celle de l'effet si elle est écrite, `{"attack_form": "fouet", "priority": 5}`, sinon celle de la forme dans `attack.json` : la graine vaut 0, les autres 2) ; à égalité, le nœud le plus loin de la graine (anneau le plus grand) ; à égalité encore, la dernière source dans l'ordre du moteur. Elle tire à la cadence du joueur, vers sa cible, et fixe la portée de l'attaque automatique. Chaque **autre forme acquise tire en écho** (`Game.attack()["echoes"]`) : avec ses propres chiffres et à sa propre cadence (`rate` × `fire_rate`), vers la cible du joueur si elle est à sa portée, sinon vers l'ennemi le plus proche à sa portée ; sans ennemi à sa portée, elle attend. `"echo": {"damage": 1.0, "offset": 0.5}` dans `attack.json` : part des dégâts des échos (1 = plein bonus ; `echo_damage` sur une forme passe devant) et décalage de leur premier tir (part de leur recharge). La graine de départ disparaît dès qu'une forme est acquise. Les modificateurs agissent sur toutes les formes où ils s'appliquent (`forms`).

**Modificateurs.** `{"attack_mod": "<nom>", "value": v}`. Tous se cumulent selon leur `stack` : `sum` additionne les valeurs, `min` garde la plus petite (une attaque sur N), `max` la plus grande. Tous les modificateurs agissent sur toutes les formes (aucun n'a plus de `forms`, qui reste possible pour limiter un futur modificateur ; l'infobulle signale alors un modificateur sans effet sur toutes les formes actives). Ceux qui étaient pensés pour une sorte de forme prennent une forme commune au **premier ennemi touché** par un tir (`attack.gd › first_hit`) : `fourche` lance des éclats en éventail depuis l'impact (coup au corps à corps, spore lobée) ou des rayons obliques (rayon) ; `ricochet` et `saut` font passer le coup d'ennemi en ennemi (chaîne, `reach` et `factor` du modificateur) quand la forme n'est pas un projectile qui s'arrête ; `trainee` pose une touffe d'épines au point d'impact (un projectile en sème aussi en vol) ; `refraction` fait partir des rayons obliques de l'impact ; `secousse` soulève le sol au point d'impact. Ce qui en naît ne refait pas ces effets (pas de boucle). `melee_arc_per_projectile` (0,25) : au corps à corps, chaque projectile en plus (statistique `projectiles`) ouvre l'arc de 25 %. Dans `text`, `{v}` est la valeur, `{p}` la valeur en pourcentage, `{n}` le N d'« une sur N », `{f}` le facteur.

| Modificateur | `value` | Effet |
| --- | --- | --- |
| `fourche` | branches en plus | Au premier coup, le projectile se divise (`angle`, dégâts × `factor`). |
| `ricochet` | rebonds | Quand il ne perfore plus, le projectile rebondit vers l'ennemi le plus proche (`reach`, dégâts × `factor` à chaque rebond). |
| `eclat` | facteur de dégâts | Un ennemi tué par l'attaque éclate en `count` épines. |
| `saignement` | part des dégâts par seconde | Chaque coup fait saigner (`duration` × durée du saignement). Vaut aussi pour les ennemis qui traversent une ronce vive. |
| `enracine` | chance | Chance d'enraciner l'ennemi touché (`duration` × durée d'immobilisation), plafonnée à `cap`. |
| `trainee` | part des dégâts par seconde | Le projectile sème une touffe d'épines au sol tous les `every` pixels. |
| `renforcee` | N | Une attaque sur N est renforcée : dégâts × `factor` (le plus grand `factor` écrit sur les effets, sinon celui d'`attack.json`), taille × `size`, `extra` projectiles en plus, arc plus large. |
| `taille`, `portee` | +x % | Taille des projectiles, du piège et de l'arc ; portée (durée de vol, allonge du fouet). |
| `repetition` | coups en plus | L'attaque repart après `delay` secondes (le fouet frappe deux fois). |
| `volee` | N | Une attaque sur N part en couronne tout autour du joueur (`count` directions). |
| `poison` | part des dégâts par seconde | Chaque coup empoisonne (`duration`). |
| `saut` | sauts | Quand il ne perfore plus, le projectile saute vers l'ennemi empoisonné le plus proche (`reach`, dégâts × `factor`), avant tout ricochet. |
| `bouffee` | part des dégâts par seconde | Un ennemi tué par l'attaque libère un petit nuage de spores (`radius`, `duration`, `max`). |
| `elan` | +x % | Tant que le joueur bouge (ou vient de bouger), l'attaque fait x % de dégâts en plus (Vent). |
| `repousse` | pixels | Chaque coup repousse l'ennemi touché, à l'opposé du joueur (Vent). |
| `eblouit` | chance | Chance d'éblouir l'ennemi touché (`duration` s, `crit` de chance de critique en plus contre lui), plafonnée à `cap` (Aube). |
| `refraction` | rayons | Rayon d'aube seulement : au premier ennemi touché, le rayon se brise en rayons obliques (`angle`, longueur × `length`, dégâts × `factor`). |
| `incandescence` | +x % | Les coups critiques de l'attaque font x % de dégâts en plus (Aube). |
| `sangsue` | part des dégâts | Chaque coup de l'attaque rend cette part de ses dégâts au joueur (Sève). |
| `rosee` | part de la vie maximale | Un ennemi tué par l'attaque rend cette part de la vie maximale, au plus `per_second` fois par seconde (Sève). |

Forme d'Aube : `rayon` (Rayon d'aube, `kind` `beam` : `attack.gd › beam_line` frappe chaque ennemi traversé une fois, du plus proche au plus loin ; la lance d'aube, le prisme et l'action `ray` s'en servent aussi). Dessins dans `scripts/aube_fx.gd`, élément `lumiere` de la charte.

Formes de Vent : `lame` (Lames de vent : `"return": true`, la lame part jusqu'à sa portée puis revient au joueur en frappant de nouveau ; elle perfore tout) et `bourrasque` (cône au corps à corps qui repousse ; `fx` et `sfx` nomment sa signature et son son).

Forme de Racine : `massue` (Massue de bois, `kind` `melee` : lent et lourd, `fx` `massue` dessiné par `scripts/racine_fx.gd`). Modificateurs de Racine : `secousse` (une fois par coup au corps à corps qui porte, le sol se soulève devant le joueur : part des dégâts aux ennemis à moins de `radius` px × taille des zones) et `aubier` (chaque coup de l'attaque donne cette part de ses dégâts en bouclier d'écorce, `player.bark`, au plus `cap` × la vie maximale ; bu après le bouclier d'écorce).

Modificateur d'héritage : `fouet_mere` (Fouet de la Mère, héritage de la Mère-Ronce ; « une sur N », `stack` `min`) : une attaque sur N, quelle que soit la forme, un long fouet de ronce balaie un secteur de `arc` radians devant le joueur, à `reach` × la portée de la forme (au moins `min_reach` px, × taille des zones), pour `factor` × les dégâts, et fait saigner (`bleed` × ces dégâts par seconde pendant `duration` s × durée des saignements) ; `attack.gd › mother_lash`.

Gestes des autres gardiens (`attack.gd › GESTURES`, `guardian_gesture` ; tous « une sur N », `stack` `min`, quelle que soit la forme, au point visé : la cible, sinon devant le joueur à portée de l'attaque) :
- `rond_sorciere` (Amanite-Mère) : un rond de `radius` px pousse sous la cible et crève après `delay` s en nuage de spores (`factor` × les dégâts par seconde, `duration` s, au plus `max` nuages) ;
- `plumes` (Harfang) : `count` plumes tombent dans `spread` px autour de la cible après `delay` s, chacune `factor` × les dégâts dans `radius` px ;
- `rideau` (Saule) : un cône de branches (`reach` px, `arc` radians) part de la cible vers l'arrière, `factor` × les dégâts, et rend `leech` × les dégâts infligés ;
- `rayons_brises` (Phalène) : `count` rayons en étoile partent de la cible (`length` px, `width` px, `factor` × les dégâts) ;
- `racine_pierre` (Ancien) : une racine file sous le sol et jaillit `beyond` px derrière la cible après `delay` s : `factor` × les dégâts dans `radius` px et immobilisation `root` s.
Les parts différées sont des zones « differe » de `attack_fx.gd`, qui agissent à leur terme (`attack.gd › deferred_end`).

Forme de Sève : `perle` (Perles de sève : lourdes gouttes lentes ; à l'impact, `splash` × les dégâts éclaboussent les ennemis à moins de `splash_radius` px (× taille des zones), et `leech` × les dégâts soignent le joueur).

**Synergies** (`synergies.json`, `attack.gd › active_synergies`). Une synergie donne un bonus quand deux formes, familles ou modificateurs se croisent :

```json
"aube_tranchante": {"name": "Aube tranchante", "desc": "les coups critiques…",
  "needs": [{"form": "rayon"}, {"form": "lame"}],
  "effects": [{"attack_mod": "incandescence", "value": 0.25}, {"stat": "crit", "op": "add", "value": 0.04}]}
```

Conditions (`needs`, toutes vraies, au moins deux sauf `forms`) : `{"form": id}` une forme active (principale ou écho), `{"mod": nom}` un modificateur reçu de l'arbre, `{"family": "corps_a_corps" | "projectile" | "zone"}` une forme de cette famille, `{"branch": id}` une forme de cette branche, `{"forms": N}` au moins N formes actives. Les conditions se lisent sur ce que donne l'arbre, pas sur ce qu'ajoutent les synergies. `effects` : effets comme ceux des nœuds (`stat`, `attack_mod`, `on`), sans `attack_form`. Les synergies actives sont dans `Game.attack()["synergies"]` ; l'infobulle d'un nœud d'attaque cite les synergies où il entre (en or si elles sont actives), l'aperçu annonce « Synergie : + … », le HUD montre au-dessus de la vie les formes (principale, échos) et un losange doré par synergie, et annonce chaque nouvelle synergie.

L'infobulle d'un nœud montre l'aperçu avant → après de l'attaque (« Attaque : Graines → Fouet », « Attaque : + fouet, en écho », « Attaque : + fourche… »), comme pour les statistiques. Pour essayer une attaque sans passer par l'arbre : `tools/godot.sh --xvfb -- --attack=fouet,repetition:1,saignement:0.3` (marche aussi avec `--autotest`). `tools/godot.sh --headless --fixed-fps 60 -s res://tests/attack_test.gd` teste le moteur.
