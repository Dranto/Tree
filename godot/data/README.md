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

## Les effets

Un nœud porte une liste `effects`. Chaque effet est d'une de ces cinq sortes.

### 1. Modifier une statistique

```json
{"stat": "damage", "op": "inc", "value": 0.05}
```

La valeur finale d'une statistique est :

```
(base + somme des add) × (1 + somme des inc) × produit des more + somme des flat
```

| `op` | Rôle | Affichage |
| --- | --- | --- |
| `add` | S'ajoute à la base, avant les multiplicateurs | `+10 Vie maximale` |
| `inc` | Pourcentage additif (0.05 = +5 %, une valeur négative réduit) | `+5 % Dégâts` |
| `more` | Multiplicateur indépendant (1.4 = ×1,4) | `Dégâts ×1,4` |
| `flat` | S'ajoute après les multiplicateurs | `+15 Épines` |

Dans `stats.json`, une statistique peut avoir `percent` (afficher les `add` en pourcentage), `min`, `max` (un nombre ou le nom d'une autre statistique, comme `armor_cap` pour l'armure), `inc_min` (réduction maximale) et `"round": "floor"` (valeur entière).

Le texte de l'infobulle est produit à partir de l'effet : il ne peut donc pas contredire ce que le nœud fait réellement. `"hidden": true` masque une ligne technique.

### 2. Donner une compétence active

```json
{"skill": "nova"}
```

L'identifiant renvoie à `skills.json`. Le comportement de la compétence reste écrit dans `scripts/player.gd` ; ses réglages sont dans les données.

Compétences actuelles : `nova` (Couronne d'épines), `cloud` (Nuage de spores ; `follow` : le nuage naît sur le joueur et le suit ; `boss_factor` : part de ses dégâts que subit un boss), `bloom` (Floraison), pour Spore `vesse` (Vesse-de-loup : champignon-piège planté au point visé, `max` à la fois, armé après `arm` s, éclate quand un ennemi entre dans `trigger` px ou au bout de `life` s : coup de zone puis nuage `cloud_damage` pendant `cloud_duration` s ; `poison` : l'éclatement empoisonne), `essaim` (Essaim : une spore vivante touche l'ennemi le plus proche du point visé, l'empoisonne — `poison` × dégâts par seconde pendant `duration` s — puis saute `jumps` fois vers le plus proche à moins de `reach` px, un saut toutes les `hop` s ; `split` : il se divise en deux au premier ennemi) et `eclosion` (Éclosion : chaque ennemi empoisonné à moins de `radius` px subit `burst` × le poison qui lui restait, qui est consommé sauf la part `keep` ; ses spores empoisonnent les ennemis à moins de `splash` px), et pour Ronce `fouet` (arc au corps à corps qui fait saigner), `racines` (immobilisent les ennemis à l'endroit visé) `volee` (Volée d'épines : éventail d'épines perforantes qui font saigner) et `saignee` (Saignée : fait éclater les saignements des ennemis proches en dégâts immédiats, une part soigne). ; pour Vent `tornade` (une tornade avance vers l'endroit visé, aspire et blesse par à-coups : `damage` par seconde, `duration`, `speed`, `radius`, `tick`, `pull` ; mutations `count`, `speed` 0, `orbit`), `ruee` (Ruée : le joueur fend l'air sur `length` pixels, intouchable, et frappe une fois chaque ennemi du passage ; `dash` vrai : compte comme une esquive ; `wake` : une tornade naît à l'arrivée) et `appel_air` (Appel d'air : aspire les ennemis du `radius` vers l'endroit visé pendant `pull_time`, puis éclate ; `root` : immobilise ensuite) ; pour Sève `liane` (Liane buveuse : `count` lianes s'accrochent aux ennemis les plus proches du point visé, dans `radius`, pendant `duration` s ; à-coups toutes les `tick` s, `drain` × les dégâts infligés soignent le joueur ; une liane casse au-delà de `leash` px ; `jump` : elle saute au plus proche quand son ennemi meurt ; `root` : immobilise ; un ennemi `"no_drain": true` dans `enemies.json`, ou un boss dont le script déclare `no_drain`, est blessé sans rien rendre), `fontaine` (Fontaine de sève : une source de `radius` px pendant `duration` s ; dedans, le joueur régénère `regen` × sa vie maximale par seconde et les ennemis sont blessés par à-coups ; `follow` : elle suit le joueur ; `geyser` : à la fin, coup de zone de `geyser` × dégâts) et `cocon` (Cocon de sève : bouclier de `shield` × la vie maximale pendant `duration` s, qui boit les coups après l'armure ; à la fin ou percé, le reste soigne (`convert` ×) et le cocon éclate : `damage`, `radius`, `knockback` ; `reflect` : part des dégâts absorbés renvoyée à l'agresseur) ; pour Aube `aurore` (Aurore : onde de lumière autour du joueur qui blesse et éblouit les ennemis du `radius` — `dazzle` de chance de critique en plus contre eux pendant `dazzle_time` s ; `waves` 2 : une seconde onde à 60 % ; `heal` : soin par ennemi touché, 5 au plus), `prisme` (Prisme : cristal posé au point visé, à `range` px au plus, pendant `life` s ; toutes les `every` s il tire `beams` rayon(s) sur les ennemis les plus proches à moins de `reach` px ; `max` à la fois ; `dazzle` : chance d'éblouir ; `follow` : il suit le joueur) et `lance_aube` (Lance d'aube : après `windup` s, un rayon de `length` × `width` px vers le point visé ; `crit_dazzled` de chance de critique en plus contre un ennemi ébloui ; `dazzle` : éblouit ce qu'elle touche pendant ces secondes ; `repeat` : lances en plus à 70 %) ; pour Racine `ecorce` (Bouclier d'écorce : bouclier de `shield` × la vie maximale pendant `duration` s, bu après l'armure et le cocon ; chaque coup absorbé renvoie `riposte` × les dégâts de la compétence à l'agresseur ; à la fin ou percé, l'écorce éclate : `damage`, `radius`, `knockback` ; `regrow` : le bouclier repousse de cette part de la vie maximale par seconde), `ancrage` (Ancrage : le joueur prend racine `duration` s — il ne marche plus, ou à `walk` × sa vitesse ; l'esquive arrache les racines ; état `enracine` des conditions vrai pendant ce temps — et toutes les `tick` s ses racines blessent et immobilisent (`root_duration` × durée d'immobilisation) les ennemis du `radius` autour de lui ; `heal` : soin par ennemi tenu, 10 au plus ; `uproot` : à la fin, coup de zone de `uproot` × dégâts) et `pieux` (Pieux : `count` pieux jaillissent l'un après l'autre (`gap` s) en ligne vers le point visé, à `range` px au plus ; chacun blesse et cloue `root_duration` s les ennemis du `radius` ; `ring` : en cercle autour du joueur ; `stay` : ils restent ces secondes et blessent ce qui les frôle). Un ennemi `"no_root": true` dans `enemies.json` n'est jamais immobilisé (racines, pieux, ancrage, modificateur `enracine`). Le vent ne déplace pas un ennemi ancré, un boss, ni une sorte marquée `"no_push": true` dans `enemies.json` (`scripts/vent.gd`). Champs communs de `skills.json` :

| Champ | Rôle |
| --- | --- |
| `name`, `short`, `desc`, `color` | Nom, nom court (barre de compétences), texte de l'infobulle, couleur |
| `cooldown` | Recharge en secondes |
| `damage` | Facteur des dégâts de base du joueur |
| `branch` | Branche d'origine : les compétences de `ronce` gagnent +15 % de dégâts sur une terre ravivée de la région de Ronce (« se battre chez soi ») |
| `tags` | Familles d'attaque : `corps_a_corps`, `projectile`, `zone`. Chaque famille multiplie les dégâts par sa statistique (`melee_damage`, `projectile_damage`, `area_damage`) ; les graines du tir de base sont des `projectile` |

Les compétences acquises se rangent dans la barre de compétences (6 emplacements, dont `skill_slots` débloqués : 4 au départ, 6 au plus). Le rangement est gardé dans `Game.flags["barre"]`.

### 3. Réagir à un évènement

```json
{"on": "kill", "do": "reduce_cooldown", "target": "dash", "value": 0.3,
 "text": "Chaque ennemi vaincu réduit la recharge de l'esquive de 0,3 s."}
```

- `on` : `kill` (ennemi vaincu), `crit` (coup critique), `lethal_hit` (coup mortel reçu), `melee_hit` (coup au corps à corps, `base` = dégâts du coup), `bleed_tick` (à-coup de saignement toutes les 0,5 s, `base` = dégâts de l'à-coup), `root` (ennemi enraciné, `base` = dégâts du coup qui enracine), `hurt` (le joueur est touché, `base` = dégâts du coup), `dash` (le joueur esquive).
- `do` : l'action à lancer, avec ses paramètres.
- `cooldown` (facultatif) : durée en secondes avant que l'effet puisse se relancer.
- `text` (obligatoire) : la phrase affichée au joueur.

| Action | Paramètres | Effet |
| --- | --- | --- |
| `reduce_cooldown` | `target` (`dash`, une compétence, ou `skills` pour toutes), `value` | Réduit une recharge |
| `spread_poison` | `radius`, `duration`, `color` | L'ennemi vaincu transmet son poison autour de lui |
| `explode` | `radius`, `factor`, `color` | Le coup touche aussi les ennemis proches |
| `survive` | `hp`, `invuln`, `label`, `color` | Le coup mortel laisse le joueur en vie |
| `apply_status` | `status` (`saignement` ou `enracine`), `value`, `duration`, `scale` | Pose un état sur l'ennemi de l'évènement. `saignement` : `value` dégâts par seconde (avec `"scale": "base"`, fraction des dégâts du coup). Durées multipliées par `bleed_duration` / `root_duration` |
| `heal` | `value` | Soigne une fraction de la vie maximale |
| `burst` | `radius`, `factor`, `at` (`player` par défaut, ou `enemy`), `color` | Onde d'épines autour du joueur ou de l'ennemi de l'évènement : `factor` × dégâts du joueur × dégâts de zone, rayon × taille des zones. Coup de Ronce |
| `status_area` | `status`, `value`, `duration`, `radius`, `at`, `scale` (`damage`) | Pose un état sur tous les ennemis de la zone (mêmes règles que `apply_status`) |
| `cloud` | `radius`, `duration`, `factor`, `at` | Nuage de spores au sol autour du joueur ou de l'ennemi (`at`: `enemy`) : `factor` × dégâts du joueur × dégâts de zone par seconde, et un peu de poison, pendant `duration` s (rayon × taille des zones). Coup de Spore |
| `gust` | `radius`, `factor`, `push`, `at` | Rafale de Vent autour du joueur ou de l'ennemi : `factor` × dégâts du joueur × dégâts de zone, et recul de `push` pixels |
| `tornado` | `factor`, `at` | Fait naître une tornade (réglages de `tornade`, dégâts et durée × `factor`) sur le joueur ou l'ennemi de l'évènement, même sans la compétence |
| `ray` | `factor`, `reach` | Rayon d'Aube : part de l'ennemi de l'évènement vers l'ennemi le plus proche à moins de `reach` px (260 par défaut) : `factor` × dégâts du joueur × dégâts des projectiles. Coup d'Aube |
| `attack_salvo` | `count` | Salve de l'attaque de base tout autour du joueur, en `count` directions, avec sa forme et ses modificateurs actuels (par exemple `{"on": "hurt", "do": "attack_salvo", "count": 8, "cooldown": 0.6, "text": "…"}`) |

### États des ennemis

`enemy.apply_status(nom, valeur, durée)` : `saignement` (dégâts par seconde, cumulable 5 fois ; au-delà la piqûre la plus faible est remplacée), `enracine` (immobile, frappe toujours au contact) et `ebloui` (Aube : `valeur` = chance de critique en plus contre lui, il avance 25 % moins vite et frappe 25 % moins fort au contact ; un boss n'en prend que la moitié, 2 s au plus). `main.dazzle_of(e)` donne le bonus en cours. `status_area` et `apply_status` savent poser `ebloui`. La statistique `bleed` fait saigner à chaque coup du joueur (fraction des dégâts par seconde, 4 s × `bleed_duration`), comme `poison`.

### 4. Transformer une compétence (mutation)

```json
{"skill_mod": "nova", "param": "radius", "op": "more", "value": 1.4,
 "text": "Couronne d'épines : rayon ×1,4."}
```

Modifie un réglage d'une compétence de `skills.json`. `op` vaut `add`, `inc`, `more` (même calcul que pour une statistique : `(réglage + add) × (1 + inc) × more`) ou `set` (remplace la valeur, y compris par un texte ou un booléen, pour un réglage que le code de la compétence sait lire). `text` est obligatoire, sauf avec `"hidden": true` quand une autre ligne décrit déjà l'ensemble. Le code lit les réglages par `Game.skill("nova")` au moment du lancer.

### 5. Transformer l'attaque de base

```json
{"attack_form": "fouet"}
{"attack_mod": "fourche", "value": 1}
```

`attack_form` change la forme de l'attaque de base, `attack_mod` lui ajoute un modificateur. Les formes et les modificateurs sont décrits dans `attack.json` (voir « L'attaque de base »). Le texte de l'infobulle est produit à partir de `attack.json` ; `text` le remplace si besoin. Ces deux effets n'acceptent pas de condition.

### Conditions

Tout effet accepte une condition :

```json
{"stat": "damage", "op": "more", "value": 1.4, "if": {"state": "immobile", "min": 0.5}}
```

L'effet ne s'applique que si l'état vaut au moins `min`. `if` peut aussi être une liste de conditions qui doivent toutes être vraies (par exemple « la cible saigne et elle est empoisonnée » : `"if": [{"state": "cible_saignante", "min": 1}, {"state": "cible_empoisonnee"}]`) ; l'infobulle les relie par « et ». États actuels : `immobile` (secondes passées sans bouger), `en_mouvement` (secondes passées à bouger sans s'arrêter), `sous_cocon` (1 tant que le Cocon de sève tient), `enracine` et `sous_ecorce` (Racine), `vie_basse` (1 sous la moitié de la vie), `terre_vive` / `terre_fletrie` (1 sur une terre vivante, au-delà de 0,45 de vie du sol, ou flétrie, sous 0,15), `greffes` (nombre de greffes posées dans la couronne) et `coeurs_purifies` (Cœurs purifiés dans tout le monde), et pour les évènements qui visent un ennemi (`kill`, `crit`, `melee_hit`, `bleed_tick`, `root`) : `cible_empoisonnee`, `cible_saignante` (nombre de piqûres), `cible_enracinee` (secondes restantes) et `cible_eblouie` (1 si la cible est éblouie).

## Nœuds originaux des parties générées

Entre les grappes, l'arbre est généré. Pour que chaque niveau apporte un choix, un petit nœud généré qui touche déjà un petit nœud (généré ou de grappe) devient un nœud qui change le jeu : sur un chemin depuis la graine, on ne croise jamais plus de deux petits nœuds d'affilée (deux seulement dans une grappe écrite à la main). Les nœuds promus gardent leur identifiant, leur place et la statistique de leur petit nœud ; la forme de l'arbre ne change pas. Trois champs de `branches/<id>.json` les décrivent :

| Champ | Rôle |
| --- | --- |
| `small_more` | Statistiques de plus pour les petits nœuds générés (ils prennent tour à tour celles de `small` puis de `small_more`). Les notables générés ne portent que `small`. |
| `mutations` | Mutations générées, au format des choix d'une grappe (`mutates`, `name`, `choices` avec `id` et `name`). Chacune est posée sur un nœud promu, environ deux anneaux après la compétence qu'elle vise, de préférence en bout de chemin, et seulement si fermer toutes ces mutations ne coupe aucun nœud de la graine (une mutation reste fermée tant que sa compétence manque). |
| `originals` | Les autres nœuds promus prennent ces originaux à tour de rôle, du plus proche de la graine au plus lointain : `names` (un nom par passage, à tour de rôle), `type` (`notable` par défaut, ou `attack`), `effects`. Un original change la façon de jouer : condition, évènement, attaque de base ; pas un simple pourcentage. Ses valeurs ne suivent pas la progression par anneau. |

Le test `tests/tree_originals_test.gd` vérifie la part des petits nœuds (37 % au plus), les deux nœuds d'affilée, les mutations qui ne coupent rien, chaque original posé au moins une fois et la variété des petits nœuds. Une ancienne sauvegarde qui avait appris un petit nœud devenu mutation, sans la compétence, récupère son point (`Game.restore_allocation`).

## Grappes écrites à la main

Une branche peut déclarer des `clusters` : des groupes de nœuds écrits à la main, placés au milieu des petits nœuds générés. Le générateur écarte les petits nœuds et les notables générés qui les gênent (à moins de 0,62 anneau d'un nœud de grappe), puis recoud l'arbre pour que tout reste relié à la graine. Le reste de l'arbre ne bouge pas.

```json
"clusters": [{
  "id": "sang", "name": "Ronce sanglante", "ring": 3, "angle": 0.35,
  "entry": ["s1"],
  "nodes": [
    {"id": "s1", "type": "notable", "name": "Première épine", "at": [0, 0], "effects": [...]},
    {"id": "s2", "type": "mastery", "name": "Maîtrise du sang", "at": [0.7, 0.4], "links": ["s1"],
     "choices": [{"id": "a", "name": "...", "effects": [...]}, {...}, {...}]},
    {"id": "s3", "type": "mutation", "mutates": "nova", "at": [1.4, 0], "links": ["s2"],
     "choices": [{"name": "...", "effects": [...]}, {"name": "...", "effects": [...]}]},
    {"id": "s4", "type": "withered", "name": "...", "requires_flag": "ronce_boss_vaincu",
     "requires_text": "vaincs la Mère-Ronce.", "at": [2.1, -0.4], "links": ["s3"], "effects": [...]},
    {"id": "s5", "type": "small", "at": [2.1, 0.4], "links": ["s3"], "effects": [...]}
  ],
  "complete": {"effects": [...]}
}]
```

| Champ de la grappe | Rôle |
| --- | --- |
| `id`, `name` | Identifiant (unique dans la branche, sans `:` ni virgule) et nom affiché. |
| `ring`, `angle` | Point d'ancrage : l'anneau (1 à 12, décimales permises) et la fraction du secteur de la branche (0 = bord gauche, 1 = bord droit en regardant depuis la graine ; peut dépasser pour une grappe à la frontière de la branche voisine). |
| `entry` | Nœuds reliés aux nœuds générés voisins : le plus proche côté graine dans la branche, plus un second s'il y en a un à moins de 1,3 anneau. |
| `nodes` | Les nœuds (voir ci-dessous). Chacun doit rejoindre une entrée par les `links`. |
| `complete` | Facultatif : `effects` gagnés quand tous les nœuds de la grappe sont appris. |
| `requires_flag`, `requires_text` | Facultatif : la grappe entière reste couverte de cendre tant que ce drapeau de `Game.flags` n'est pas levé (chaque nœud qui n'a pas son propre `requires_flag` prend celui de la grappe). Sert aux héritages des gardiens, voir plus bas. |

Chaque nœud a un `id` local, un `type`, une position `at: [x, y]` en unités d'anneau par rapport à l'ancrage (x vers l'extérieur de l'arbre, y le long de l'anneau, dans le sens des aiguilles d'une montre) et des `links` vers d'autres nœuds de la grappe. Son identifiant stable de sauvegarde est `c:<branche>:<grappe>:<nœud>` (ou `key:<key>` pour un nœud clé). Les valeurs des effets sont prises telles quelles, sans la progression par anneau des nœuds générés.

| `type` | Champs propres | Comportement | Forme dans l'arbre |
| --- | --- | --- | --- |
| `small`, `notable` | `effects` (et `name` pour un notable) | Nœud ordinaire. | Cercle |
| `keystone` | `key`, `name`, `effects` ou `desc`, `excludes` facultatif, `heritage` facultatif | Nœud clé en plus des trois générés aux anneaux 4, 8 et 12. `"heritage": true` : nœud clé d'héritage d'un gardien (verrouillé par son drapeau), on n'en porte qu'un à la fois (deux après la Flétrissure, `tree.json › heritage`). | Losange |
| `skill` | `skill` (ou un effet `{"skill": …}`) | Donne une compétence. Le nom par défaut est celui de la compétence. | Hexagone |
| `mutation` | `mutates` (compétence), 2 ou 3 `choices` | Verrouillé tant que la compétence n'est pas acquise. Un seul choix, définitif tant que le nœud reste appris (l'oublier permet de rechoisir). | Triangle |
| `mastery` | `name`, exactement 3 `choices` | Un bonus à choisir, modifiable ensuite sans rien dépenser. | Carré à trois points |
| `withered` | `name`, `effects`, `requires_flag`, `requires_text` facultatif | Verrouillé et couvert de cendre tant que `Game.flags[requires_flag]` n'est pas vrai. `requires_text` complète la phrase « Couvert de cendre : … ». | Cercle fissuré |
| `attack` | `name`, `effects` avec au moins un `attack_form` ou `attack_mod` | Change la forme ou le comportement de l'attaque de base. Icône `Art.icon("attaque_<forme>")`, ou `attaque_mod` s'il n'ajoute que des modificateurs. | Pointe de flèche (provisoire) |

Un choix s'écrit `{"id": "...", "name": "...", "effects": [...]}`. `id` est facultatif (par défaut la position du choix dans la liste) mais conseillé : c'est lui que la sauvegarde retient, et il permet de réordonner les choix plus tard. Tant qu'aucun choix n'est fait, le nœud ne donne que ses `effects` propres ; la fenêtre de choix s'ouvre à l'apprentissage, et le nœud pulse en doré tant que le choix reste à faire.

`excludes` (sur n'importe quel nœud de grappe) liste des nœuds incompatibles : un identifiant local de la même grappe, la `key` d'un nœud clé ou un identifiant stable complet. L'exclusion vaut dans les deux sens : apprendre l'un verrouille l'autre.

Une grappe ne doit recouvrir ni la graine, ni un nœud clé généré (anneaux 4, 8 et 12, au milieu du secteur), ni une autre grappe : `check_data.gd` le signale.

**Héritages des gardiens** (`scripts/heritage.gd`). Chaque boss de région ouvre dans sa branche une grappe près du tronc, visible dès le départ sous la cendre : `"requires_flag": "<région>_heritage"` sur la grappe. Le joueur y reprend les gestes du gardien : un nœud d'attaque (son geste, par exemple `fouet_mere` pour la Mère-Ronce), une maîtrise tournée vers trois branches, une mutation, des originaux, un nœud clé d'héritage (`"heritage": true`) et un nœud « exalté » à son propre drapeau `<région>_heritage_exalte`, posé quand le boss tombe avec sa phase exaltée (New Game+, cycle 2 et après). Les drapeaux `*_heritage*` sont posés par `boss_arena.gd › boss_defeated` (`finale_heritage` par la Flétrissure), ne sont pas remis à zéro au cycle suivant (`Cycles.kept_flags`) et sont retrouvés au chargement d'une partie d'avant (`Heritage.sync`). À la première ouverture de l'arbre après la victoire, la cendre tombe de la grappe (`tree_ui.gd › _start_ash_falls`, drapeau `<drapeau>_vu`). Un nœud qui porte `requires_flag`, de n'importe quel type, est dessiné sous la cendre et n'est traversé par aucun chemin vers un autre nœud tant qu'il est fermé. Les six gardiens de région ont leur grappe `heritage` (anneaux 3,4 à 7 environ) : Mère-Ronce (`fouet_mere`, Rose de cendre), Amanite-Mère (`rond_sorciere`, Chapeau qui s'abat), Harfang de cendre (`plumes`, Pique), Saule exsangue (`rideau`, Boire l'étang), Phalène de verre (`rayons_brises`, Ailes de verre), Ancien pétrifié (`racine_pierre`, Cœur de pierre ancien). Leur place est choisie pour ne pas allonger les chemins vers les grappes de la branche (tests des branches) ; l'ancien nœud de boss du fond (`coeur › h3`) est un original libre. **Vraies formes de la descente** (jalon 15 H) : chaque gardien d'étage vaincu pose `etage<n>_<id>_heritage` (`Heritage.on_etage_defeated`, appelé par `etage_arene.gd › boss_defeated` ; gardé d'un cycle à l'autre, retrouvé au chargement d'après `etages.json › etages › n › heritages` ou `gardiens`, au cycle 2 et après aussi seulement pour un gardien battu : la descente est facultative) et ouvre une grappe d'un seul nœud (`clusters › etage_<id>`, nœud clé `"heritage": true`, même limite d'un seul porté à la fois que les héritages de région) : Mycélium (Spore, *Réseau de fils*), Nymphe (Aube, *Éclosion*), Rhizome (Ronce, *Rhizome sans fin*), Harfang terré (Vent, *Cendre du Harfang*), Buveur de nappe (Sève, *Gorge du Buveur*), Socle (Racine, *Roche-mère*), Racine de la Flétrissure (Racine, *Pivot de la Flétrissure*). Les sept sont aux anneaux 4,4 à 5,5 : l'arbre compte 948 nœuds (borne 950), aucune grappe aux anneaux 0,4-1,6 ; un nouveau nœud est à placer en balayant `ring`/`angle` et en vérifiant `tests/racine_test.gd`, `seve_test.gd`, `vent_test.gd` (longueur des chemins).

## Frontières hybrides

Entre deux branches voisines, une frontière mêle les deux : ses grappes sont à cheval sur la limite des deux secteurs, ses nœuds ont les couleurs des deux branches et lisent les états des deux (par exemple des épines qui empoisonnent entre Ronce et Spore). Une frontière par fichier, `data/borders/<a>-<b>.json`, où `<a>` et `<b>` sont deux branches **voisines** dans l'ordre de `tree.json` (`ronce-spore`, `spore-seve`, `seve-vent`, `vent-aube`, puis `aube-racine` et `racine-ronce`).

```json
{
  "id": "ronce-spore",
  "between": ["ronce", "spore"],
  "name": "Frontière Ronce–Spore",
  "theme": "Épines empoisonnées",
  "clusters": [
    {"id": "dard", "name": "Ronce vénéneuse", "ring": 1.8, "angle": 0, "entry": ["d1", "d2"],
     "nodes": [
       {"id": "d1", "type": "small", "name": "Épine moisie", "at": [0, -0.5], "effects": [...]},
       {"id": "d2", "type": "small", "name": "Dard sanglant", "at": [0, 0.5], "effects": [...]},
       {"id": "d5", "type": "notable", "name": "Plaie infectée", "at": [1.0, 0], "links": ["d1", "d2"], "effects": [...]}
     ]}
  ]
}
```

| Champ | Rôle |
| --- | --- |
| `id` | `<a>-<b>`, comme le nom du fichier, les deux branches dans l'ordre de `tree.json` (la seconde suit la première dans le sens des aiguilles d'une montre). |
| `between` | Les deux branches. Elles doivent être voisines : `check_data.gd` refuse une frontière entre deux secteurs qui ne se touchent pas, et deux fichiers pour la même paire. |
| `name`, `theme` | Nom affiché et thème (commentaire). |
| `clusters` | Les grappes, au format des « Grappes écrites à la main », à une différence près : `angle` est l'écart du point d'ancrage à la limite, en fraction de secteur (0 : sur la limite, négatif du côté de `<a>`, entre -0,5 et 0,5). `y` négatif va vers `<a>`, `y` positif vers `<b>`. |

Chaque nœud appartient à la branche du secteur où il tombe (un nœud posé exactement sur la limite va à `<a>` ; `"side": "<branche>"` l'impose) et porte l'autre branche dans `border`. Règles :

- **Résonance : un nœud de frontière compte pour les deux branches** (choix du jalon 9 : une frontière fait avancer les deux résonances, ce qui rend un build hybride viable sans pénaliser celui qui reste dans une branche). Le résumé du personnage le compte aussi dans les deux branches.
- **Identifiant de sauvegarde** : `c:<frontière>:<grappe>:<nœud>` (par exemple `c:ronce-spore:dard:d5`), ou `key:<key>` pour un nœud clé.
- **Placement** : les nœuds générés qui gênent sont écartés comme pour une grappe de branche. Une grappe de branche voisine ne s'en trouve pas déformée : un nœud écarté par une frontière seulement continue de borner son écartement.
- **Accessibilité** : `check_data.gd` vérifie que chaque grappe de frontière a des nœuds des deux côtés de la limite et qu'elle est reliée aux deux branches (au moins une entrée de chaque côté, comme `"entry": ["d1", "d2"]`).
- **Dessin** : un nœud de frontière prend la couleur de sa branche mêlée d'un peu de l'autre (`SkillTree.BORDER_MIX`) et un anneau en deux moitiés, chacune à la couleur de la branche qui est de son côté (`TreeArt.border_seam`). L'infobulle indique « frontière X et Y » et le prochain palier de résonance des deux branches.
- **Robots** : les builds automatiques d'une seule branche (arène de boss, banc, robot de zone) ignorent les nœuds de frontière ; un build de `builds.json` peut les viser par leur identifiant.

Frontières actuelles (25 nœuds chacune : une couture de 12 nœuds avec un notable et une maîtrise, une couronne de 13 nœuds près du bord avec deux notables et un nœud clé) : Ronce–Spore (épines empoisonnées), Spore–Sève (humus : le poison qui soigne), Sève–Vent (la sève qui court : `en_mouvement`, `sous_cocon`), Vent–Aube (vent solaire : critiques en mouvement, esquive qui éblouit).

## L'attaque de base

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

## Résonance de branche

```json
"resonance": [
  {"count": 10, "name": "Ronce éveillée", "effects": [{"stat": "damage", "op": "inc", "value": 0.1}]},
  {"count": 25, "effects": [...]},
  {"count": 50, "effects": [...]}
]
```

Chaque palier donne ses effets dès que `count` nœuds de la branche sont appris (nœuds de grappe compris, nœuds des frontières hybrides de la branche compris, la graine ne compte pas). Les paliers se cumulent. L'infobulle de chaque nœud de la branche rappelle le prochain palier.

## Greffes

`grafts.json` : `{"<id>": {"name", "desc", "sources", "shape", "color", "effects": [...]}}` (les clés qui commencent par `_` sont des commentaires).

| Champ | Rôle |
| --- | --- |
| `sources` | D'où la greffe peut venir : `autel`, `boss`, `secret`, `elite`, `quete`, `curiosite` (greffe d'une trouvaille, voir « Trouvailles »). `Game.roll_graft(source)` tire une greffe de cette source, ni possédée ni déjà au sol (les élites en font tomber une avec `main.drop_graft(pos)`). |
| `shape`, `color` | Dessin au sol et dans la couronne : `feuille`, `epine`, `racine`, `fleur` ou `coeur` ; `fruit`, `fanee`, `cerne` ou `pepin` (à l'encre de l'herbier) pour les greffes de cycle. |
| `min_cycle` | Facultatif : premier cycle du New Game+ où la greffe peut sortir (greffes de cycle, jalon 14 G). Jamais tirée avant. Au New Game+, un autel, un secret ou un boss dont la greffe prévue est déjà possédée donne à la place une greffe de cycle de la même source (`Game.reward_graft`, sources listées dans `cycles.json › grafts`). |
| `min_etage` | Facultatif : étage de la descente (1 à 4) qu'il faut avoir atteint (`Game.etage_max`) pour que la greffe sorte d'un tirage (`Game.roll_graft`), comme `min_cycle` pour les cycles. Jamais tirée avant. 3 ou 4 greffes par étage : une par gardien (`boss`, donnée par `etages.json › gardiens_cfg › greffe`) et des greffes d'élite. Au NG+, `Etages` repart de la surface : l'étage se retrouve à chaque cycle. |
| `effects` | Mêmes effets qu'un nœud. Une greffe agit dès qu'elle est posée dans la couronne. |

Chaque greffe existe en un exemplaire. On la trouve au sol (`graft_pickup.gd`), elle entre dans l'inventaire (`Game.give_graft(id)`, signal `Game.graft_found`), puis on la pose dans la **couronne de greffes**, indépendante des nœuds de l'arbre : un panneau en bas à gauche de l'écran de l'arbre (`tree_grafts.gd`). Glisser une greffe de la grille sur un emplacement, ou clic sur la greffe puis sur l'emplacement, ou double-clic pour la poser au premier emplacement libre. Un clic (ou clic droit) sur un emplacement occupé la retire ; on peut aussi la glisser d'un emplacement à l'autre ou la ramener dans la grille. La fiche du panneau montre la greffe survolée et l'aperçu des statistiques avant → après. En code : `Game.place_graft(emplacement, greffe)` (greffe possédée, déplacée si elle était ailleurs), `Game.unplace_graft(greffe)`, `Game.set_graft` (outil bas niveau des tests), `Game.crown` (liste, "" pour un emplacement vide).

`crown.json` règle le nombre d'emplacements (`Game.crown_size()`, lu dans les drapeaux de l'aventure) : `start` au départ, `per_region_hearts` de plus quand tous les Cœurs d'une région sont purifiés, `per_boss` par boss vaincu, `finale` à la fin, `per_etage` par étage de la descente fait (tous ses gardiens et son épreuve vaincus, `Game.etages_done` ; un étage sans gardien ni épreuve ne compte pas), plafonné à `max`. Avec les réglages actuels : 2 au départ, 15 en fin de surface, 19 avec les quatre étages. Au New Game+, la couronne gagnée reste ouverte (`Game.crown_kept`) et `cycles.json › crown` ajoute un emplacement par cycle terminé (16 au cycle 2, 17 au cycle 3… jusqu'à `max` = 24, soit la couronne de la descente plus les 5 emplacements de cycle de `cycles.json › caps`) ; à partir du cycle 2, un bourgeon annonce celui du cycle suivant (`Game.crown_next_cycle()`). Les emplacements fermés sont dessinés en bourgeons ; ceux gagnés depuis la dernière visite de l'arbre luisent (drapeau `couronne_vue`).

## Régions

Une région est décrite tout entière par `regions/<id>.json`. `scripts/regions.gd` lit tous les fichiers de ce dossier et les range dans l'ordre des branches de `tree.json` : ajouter une région, c'est ajouter son fichier (et le script de son boss), sans toucher au moteur. Six régions au plus, une par branche. `check_data.gd` vérifie chaque fichier (`Regions.validate()`). Pas à pas : « Ajouter une région » dans le README du projet.

| Champ | Contenu |
| --- | --- |
| `id`, `branch` | Identifiant (celui des drapeaux : `<id>_coeur_purifie`, `<id>_boss_vaincu`, `<id>_fin_vue`) et branche de l'arbre dont la région occupe le secteur. |
| `name`, `place`, `map_name`, `color` | Noms affichés (« Région de Ronce », « le roncier », « Roncier » sur la carte) et couleur de la région sur la carte. |
| `art` | Dessins propres à la région : son Cœur de flétrissure (flétri, puis purifié) et le mur de l'arène de son boss, par `scripts/region_art/<art>.gd`, qui étend `scripts/region_art.gd` et n'en remplace que ce qui change (`draw_heart`, `draw_heart_purified`, `draw_arena_floor`, `draw_arena_wall`). Sans `art`, ceux du roncier (la rose, le mur de ronces). Exemples : `spore.gd` (amanite, cercle de champignons), `vent.gd` (pierre levée aux rubans, muret de pierres levées). La planche `galerie_coeurs` des tests visuels les montre tous. |
| `ground` | Palette du sol : `dead_dark`/`dead_light` (terre morte tant que le Cœur vit), `purified_dark`/`purified_light` (terre morte apaisée après la purification), `alive_dark`/`alive_light` (herbe), `dot` (petits points sur l'herbe) et leurs réglages (`dot_cell`, `dot_rarity`, `dot_salt`, `dot_size`, `dot_strength`, `alive_mix`, `alive_mix_purified`). `colors` : couleurs nommées, citées ensuite par `$nom`. |
| `decor` | Décor propre : `kind` (le script `scripts/decor_<kind>.gd`, comme `decor_roncier.gd`) et ses réglages. Sans `decor`, la région a les arbres ordinaires. |
| `edge` | Décor du bord du monde, au-delà de ±2900 px (`scripts/world_edge.gd`) : `ronce`, `spore`, `vent`, `seve`, `aube` ou `racine`. Par défaut le thème du même nom que la région, sinon le roncier. Un nouveau thème s'ajoute dans `world_edge_painter.gd` (couleurs dans `THEMES`, une fonction de dessin). |
| `landmarks` | Grands repères (`grand_arbre`, `ruine`, `rocher`) : `kind`, position, `size`. |
| `spawn` | Apparitions : sortes et poids (`kinds`), part près/loin de la graine (`share_near`, `share_far`, `far`), nids (`nest_min_dist`, `max_nests`, `nest_fallback`), colosses tenus loin de la graine (`min_dist` : sorte → distance minimale à la graine, en deçà on tire parmi les autres sortes), effet de la purification du Cœur (`purified_factor`). |
| `sanctuaries` | Sanctuaires : `id` (unique dans le monde), `name` (« de la Lisière »), position. |
| `altars`, `secrets` | Autels cachés et secret : `id`, `name`, position, `points`, `graft` (vide : une greffe tirée parmi celles de la source). |
| `curiosites` | Facultatif : trouvailles de la région (petits secrets et contenus optionnels), voir « Trouvailles ». |
| `heart` | Les Cœurs de flétrissure : `name`, `zone`, `hold_time`, vagues (`waves` : `every`, `base`, `growth`, `kinds`, `second_share`, `big`, `big_from`), ennemis au repos (`idle`), `reward` (donnée avec le dernier Cœur), `life_radius` et `life_color` (vague de vie). `spots` : un emplacement par Cœur (`dist` et `side` ou `angle`, comme les autres lieux ; `zone`, `hold_time`, `life_radius`, `name` et `size`, la taille du Cœur, y remplacent les réglages communs). Trois Cœurs par région depuis le jalon 10 ; le plus proche du centre de la région est le Grand Cœur, au pied de l'arène. Sans `spots`, un seul Cœur au centre. Chaque Cœur pose `<région>_coeur<n>_purifie` ; le dernier pose aussi `<région>_coeur_purifie`, qui ouvre l'arène (et vaut pour tous les Cœurs : une partie d'avant le jalon 10 les retrouve tous purifiés). `check_data` refuse une zone qui sort du secteur, touche une autre zone, l'arène, un sanctuaire, un autel ou un secret. |
| `boss` | Le boss : `script` (un fichier qui étend `BossBase`, voir `scripts/boss_base.gd`), `name`, `bar_color`, `phases` (noms affichés), `arena` (`radius`, `radius_min`, `offset` depuis le Cœur, `life_color`), `reward`, bannières, `replay` (`{"minutes": 3}` : une pierre de rejeu (`scripts/replay_stone.gd`) se pose à côté du sanctuaire de la région le plus proche de l'arène ; une fois le boss vaincu, s'y tenir relance le combat sans rien toucher à la partie, voir ci-dessous ; `minutes` est la durée indicative affichée avant le premier rejeu, à régler). |
| `boss › appel` | Objectif à l'arrivée (facultatif) : le début du morceau du boss (clip « approche ») s'entend dès la graine tant qu'il attend, et monte en approchant : `portee` (px depuis le mur où il s'éteint), `proche` (volume au mur), `ferme` (part gardée tant que ses Cœurs ne sont pas purifiés). La veine, la feuille d'objectif et sa pierre au sanctuaire de la Graine battent sur ses temps (`beat_pulse.gd › update_call`). |
| `ambience`, `music` | Humeur de l'ambiance sonore et de la musique. |
| `wind` | Rafales de la région (Vent : `scripts/wind.gd`, posé par `decor_plateau.gd`) : `angle` (écart du vent dominant au milieu du secteur, en radians), `calm` (durée du calme, [min, max] s), `warn` (annonce, s), `gust` (rafale, s), `player_push` (px/s au plus fort), `projectile_push` (px/s²), `streaks` (traînées dessinées). Le joueur règle leur force dans les options (« Rafales », `Settings.wind`, de 0 à 1). |

**Positions.** `dist` : distance à la graine en pixels. `side` : écart au milieu du secteur, de -1 (bord gauche) à 1 (bord droit), ou `angle` : écart en radians.

**Place dans le monde.** Le monde est un carré de ±2900 px autour de la graine (`Regions.WORLD_HALF`), partagé en six secteurs de 60°, un par branche, dans l'ordre du cercle de l'arbre : Ronce (nord-est), Spore (est), Sève (sud-est), Vent (sud-ouest), Aube (ouest), Racine (nord-ouest). Le Cœur se dresse à 1650 px de la graine dans l'axe du secteur, et l'arène de son boss à `offset` px au-delà. Les secteurs de Spore et d'Aube ne touchent aucun coin du carré : leur bord est à 2900 px dans l'axe (`offset` + `radius` de l'arène au plus 1190, comme Spore : 700 + 440), contre 3349 px pour les quatre autres (`offset` + `radius` au plus 1640). `check_data.gd` refuse un lieu hors du monde (à moins de 60 px du bord), une zone de Cœur qui déborde du secteur, une arène qui sortirait du monde (elle glisserait de biais vers une région voisine), dont le mur déborde du secteur ou qui empiète sur la zone du Cœur. `tests/world_test.gd` remplit les six secteurs (avec les régions du jeu, les régions factices des branches qui n'en ont pas encore, et la région d'essai sur la branche Racine) et vérifie que tout tient.

**Couleurs.** Partout dans un fichier de région, une couleur s'écrit `"#rrggbb"`, avec un rôle de la charte (`"sol_mort"`), un élément et sa variante (`"cendre/sombre"`, `"vent"`), une couleur nommée (`"$rouille"`), ou une recette qui reprend les calculs de la charte : `{"mix": [a, b, t]}`, `{"dark": [a, part]}`, `{"light": [a, part]}`.

## Son et ambiance

Tout le son est synthétisé par le code : bruitages dans `scripts/synth.gd` (`SOUNDS`), musique et nappes d'ambiance dans `scripts/music_synth.gd`, réglages des régions dans `data/audio.json` (clé `regions`, une entrée par identifiant). La région peut aussi porter une section `audio` dans son propre fichier, qui prime. Une région sans réglage garde la musique, l'ambiance sonore et les particules de Ronce. `tools/gen-sounds.sh` écrit tous les `.wav` (en parallèle, ~3 min) et `assets/music/empreintes.json` ; commiter le tout (`sound_test.gd` échoue si une piste est périmée). `check_data.gd` vérifie les réglages.

**Musique dynamique.** Chaque région a cinq couches de 24 s (8 accords de 3 s : la moitié A sur `roots`, puis la moitié B, une variation, sur `roots_b`) qui tournent toujours en phase ; `music.gd` ne règle que leurs volumes, donc rien ne coupe. Les timbres imitent des instruments acoustiques dans un registre médium-grave (cordes, bois, cuivres doux, marimba, kalimba, verre), avec écho, chorus et un filtre qui s'ouvre en B :
- `sombre` / `lumineux` : exploration, mélangées selon la vie du sol sous le joueur ;
- `combat` : percussions, basse et cordes, ajoutées par-dessus quand des Flétris sont proches (une élite compte triple ; tient 4 s après le dernier) ;
- `coeur` : chœur et battement pendant le siège d'un Cœur ;
- `boss` : le thème du boss, seul, pendant le combat.
Les grands bruitages (`duck` dans `SOUNDS`) baissent un instant la musique. Le jeu appelle `Music.set_mood(vie, région)`, `set_combat`, `set_heart`, `set_boss` (main.gd).

```json
"spore": {
  "music": {
    "seed": 23, "roots": [-2, -7, -4, -9], "roots_b": [-9, -4, -2, -7],
    "dark":   {"chord": [0, 3, 6, 10], "pad_lp": 520},
    "bright": {"arp": "marimba", "lead_tone": "clarinet", "chord": [0, 3, 7, 10], "motif": [[0, 1, 3], [3, 2, 1], [4, 3, 4]]},
    "combat": {"kit": "water", "kick": "x.....x...x.....", "bass": [0, null, 0, 3, null, 7, 10, 7]},
    "heart":  {"vowel": "u"},
    "boss":   {"chord": [0, 3, 6, 10], "motif": [[0, 0, 2], [2, 0, 1, 1]]}
  },
  "bed": {"dead": {"wind": 0.3, "events": [{"kind": "bubble", "rate": 0.5, "vol": 0.35}]}, "alive": {"...": "..."}},
  "ambience": {"...": "particules, voir plus bas"},
  "boss": {"eveil": "spore_boss_eveil", "phase": "spore_boss_phase", "mort": "spore_boss_mort"}
}
```

- **`music`** : `roots` (quatre fondamentales en demi-tons depuis le ré, moitié A), `roots_b` (quatre autres, moitié B ; sans elles, A dans un autre ordre), `key` (tonalité de la région : transposition en demi-tons de toutes les fondamentales), `mode` (gamme de la région sur la tonique ré + `key` : `ionien`, `dorien`, `phrygien`, `lydien`, `mixolydien`, `eolien` ; les bruitages s'y accordent, voir « Gamme de la zone »), `qualities` (couleur des huit accords : `m`, `M`, `7`, `dim`, `sus4` ; la tierce, la quinte et la septième de chaque voicing, de l'arpège et de la basse la suivent, ce qui donne à chaque région son mode), `seed`, `layers` (facultatif : couches à écrire, toutes par défaut ; le générique n'a que `lumineux`), puis une section par couche, chaque réglage facultatif (valeurs de Ronce : `MusicSynth.DEFAULTS`).
  - `dark` : `chord` (demi-tons), `pad` (nappe), `pad_lp` (clarté, Hz), `drone` (bourdon), `bell` (cloche grave), `texture` (souffle), `pad_tone` (timbre de la nappe : `saw`, `reed` anches, `air` flûtes, `organ` orgue de bois, `glass` verres, `bow` vraie section de cordes), `strings` (en B, la contre-voix de la région tient l'accord ; violoncelles pour `saw` et `bow`), `piano` (notes éparses à l'instrument de l'arpège), `sweep` (ouverture du filtre en B), `verb`.
  - `bright` : `chord`, `octave`, `arp` (instrument de l'arpège : `pizz`, `harp`, `marimba`, `kalimba`, `glock`, `piano`), `pattern` (1 à 24 notes sur 3 s) et `pattern_b` (en B ; vide : `pattern` à l'envers), `pad`, `pad_lp`, `pluck`, `pluck_tone` (0 sourd à 1 clair), `sparkle`, `sparkle_note`, `bass`, `lead`, `lead_tone` (`flute`, `clarinet`, `horn`, `horns` pupitre de cors à l'octave, `brass`, `cello`, `glass`) et `lead_octave`, `motif` (la mélodie du thème, en A) et `motif_b` (en B ; vide : variation tirée de `motif`), `counter` et `counter_tone` (contre-voix qui reprend `motif` en B, à la tierce sous la variation), `strings`, `echo`, `sweep`, `verb`.
  - `combat` et `boss` : `kit` (`frame`, `taiko`, `wood`, `metal`, `water`), `kick`, `snare`, `hat`, `tom` (16 cases par accord : `x` frappe, `o` douce, `.` rien), `bass` (notes par accord, en demi-tons, `null` pour un silence), `bass_vol`, `pulse` (cordes en spiccato), `drums`, `fill` (roulement de toms à la fin de chaque moitié), `density` (0 à 1 : hochet en doubles croches, frappes fantômes, reprises de grosse caisse, toms en B ; 0,5 en combat, 1 pour les boss), `verb` ; `combat` ajoute `horn` (cors en B) et `swell` (souffle qui annonce chaque moitié) ; `boss` ajoute `chord`, `pad`, `brass`, `choir`, `gong`, `lead`, `lead_tone`, `lead_octave`, `motif`, `motif_b`, `counter`, `counter_tone`, `echo`. Percussions graves et feutrées : pas de charleston, un hochet de graines.
  - `heart` : `vowel` (`a`, `o`, `u`, `e`), `choir`, `beat` (battement), `shimmer` (verre), `solo` (la mélodie de `bright` au verre, en B), `strings`, `verb`.
  - **Signature de la région** : l'instrument de l'arpège (`bright › arp`) joue aussi les notes éparses de `dark`, l'ostinato de `combat` et de `boss` (cordes en spiccato pour `pizz`) et le solo du Cœur ; la contre-voix (`counter_tone`) tient les accords de `dark` en B et les accords de `combat` en B ; la voyelle du Cœur sert au chœur du boss.
  - **`motif`** : liste de notes `[croche, note de l'accord, durée en croches, altération]` ; la croche va de 0 à 31 (8 par accord, sur les quatre accords d'une moitié), la note de l'accord compte depuis la fondamentale (0, 1, 2… puis l'octave au-dessus), l'altération (facultative) ajoute des demi-tons. La mélodie suit donc toujours les accords. La finale reprend en grand le thème du monde après la victoire.
- **`bed`** (ambiance sonore, bus « Ambiance ») : `seed`, `dead` et `alive`, chacun avec `wind`, `wind_lp`, `gust`, `rumble`, `stream` (ruisseau), `waves` et `events` (`{"kind", "rate" par seconde, "vol"}`, sortes `bird`, `cricket`, `drip`, `bubble`, `creak`, `chime` (carillon : avec `f0` et `notes`, il tinte dans la gamme ; sans, au hasard), `rustle`, `knock`, `frog`, et `note` : une à trois notes lointaines de l'instrument de la région, avec `inst` (`marimba`, `kalimba`, `glock`, `bell`, `pizz`, `harp` ou un timbre de la musique), `f0` (Hz) et `notes` (demi-tons, dans la gamme de la région)). Fichiers `assets/ambience/<id>_mort.wav` et `_vif.wav`.
- **`ambience`** (particules) : `dead` et `alive` (terre morte ou vivante là où naît la particule), chacun avec `shape` (`dot`, `glow` halo qui scintille, `streak` brin qui file), `color` (couleur de région : `"#rrggbb"`, `"élément/variante"`…), `alpha`, `vel` (vitesse en pixels par seconde), `sway` (ondulation), `size` (min, max) et `length` (pour `streak`). `butterflies` à 0 supprime les papillons dans la région. « Réduire les effets » coupe toutes les particules.
- **`boss`** : sons d'éveil, de phase et de mort, joués par le socle `BossBase`. Un boss peut en jouer d'autres lui-même (`Sfx.play`).
- **Bruitages** : couches superposées (oscillateur ou bruit, glissé de hauteur, filtre, saturation), petite réverbération, crête (`peak`, qui fixe le volume relatif), `variants` (variantes tirées au hasard), `duck`. Format en tête de `synth.gd`. **Sons choisis par les données** : `"sound"` dans une compétence (`skills.json`) ou une forme d'attaque (`attack.json`), `"sound_hit"`, `"sound_crit"` et `"sound_death"` dans une sorte d'ennemi (`enemies.json`) ; le nom doit exister dans `Synth.SOUNDS`. Sons de combat prêts à brancher : `impact`, `impact_lourd`, `critique`, `mort`, `mort_elite`, `annonce` (grave, jouée par tous les boss avant un coup). **Versions régionales** : une recette `<son>@<région>` (ex. `impact@spore`) remplace `<son>` quand il se produit dans cette région (région de la position, ou celle de la musique sans position : `Sfx.regional`) ; c'est le cas des coups, critiques, coups lourds, morts, morts d'élite et Cœurs purifiés. Couches `inst` (instruments de la musique) et `grain` (nuée de grains filtrés) : voir l'en-tête de `synth.gd`.
- **`hand_track`** : gamme du morceau de boss fait à la main (`assets/music/hand/<id>.json`), `{"tonique": "la", "mode": "eolien"}` (toniques `do`, `do#`, `ré`, `mib`, `mi`, `fa`, `fa#`, `sol`, `lab`, `la`, `sib`, `si`). Pendant qu'il joue, les bruitages s'accordent sur elle. Ronce : la mineur (morceau de la Mère-Ronce) ; finale : ré dorien (breakcore).
- **Gamme de la zone** (`scripts/harmony.gd`) : un bruitage qui a des notes (couches `inst` mallet, pluck, tone, choir, bow, et oscillateurs à hauteur tenue) est transposé au moment de jouer, de quelques demi-tons au plus, pour que toutes ses notes tombent dans la gamme de la zone où est le héros et, autant que possible, sur l'accord qui sonne à cet instant (ou dans la gamme du morceau de boss fait à la main). Les variantes sont ramenées sur la note juste. Les bruits, peaux et glissés ne bougent pas. `"harmony": false` dans une recette la laisse telle quelle. Entre deux régions, la musique de l'une s'éteint avant que l'autre monte (`Music.REGION_OUT`, `REGION_OVERLAP`), et une région n'est prise qu'après `REGION_HOLD` s. Inventaire : `tools/gammes.sh`.
- **Finale et générique** : `finale` (sous la graine, `Music.set_mood(vie, "finale")`) et `generique` (épilogue, `Music.set_mood(1.0, "generique")`) ne sont pas des régions.

**Musiques de boss faites à la main.** Un boss peut avoir son propre morceau (Antoine), qui remplace sa couche `boss` du code pendant le combat ; sans morceau, rien ne change. Identifiant = région du boss (`finale` pour la Flétrissure, `ronce` pour la Mère-Ronce, `spore`…).
- **Livraison** : un fichier audio (WAV de préférence, sans blanc au début) et une fiche de repères en texte, mesures comptées depuis 1. Exemple : `assets/music/hand/finale.fiche.txt`.
  ```
  bpm: 180
  mesure: 4/4
  debut: 0.026        # secondes : premier temps de la mesure 1
  intro: 9-16         # arrivée : descente et invocation ; le combat part à boucle_1
  intro_court: 9-16   # facultatif : arrivée des essais suivants
  boucle_1: 17-32     # phase 1, en boucle
  drop_1: 45-48       # passage vers la phase 2 (une fois), puis boucle_2
  boucle_2: 49-72
  drop_2: 77-80
  boucle_3: 81-120
  fin: 121-128        # à la mort du boss
  defaite: …          # facultatif : à la mort du héros (sinon fondu d'une seconde)
  fin_fondu: 2        # facultatif : fondu de sortie sur les 2 dernières mesures de la fin
  ```
- **Préparation** : `tools/boss-track.sh <fichier> <fiche> <boss>` (ffmpeg et numpy) coupe aux mesures exactes, rend chaque boucle sans clic (ses 12 dernières ms sont fondues vers ce qui précède son début dans l'original), met un fondu de 3 ms à l'entrée des drops et de la fin, et écrit `assets/music/hand/<boss>/<clip>.ogg` (Vorbis qualité 6) et `assets/music/hand/<boss>.json`. Le rapport compare chaque raccord de boucle au même passage dans l'original.
- **Clips** : `intro.ogg` (intro puis boucle_1), `intro_court.ogg` (idem, intro courte), `drop_<n>.ogg` (drop_n puis boucle_<n+1>), `fin.ogg`, `defaite.ogg` ; un ogg qui finit par une boucle reboucle de lui-même sur elle (`boucle_depuis`, en mesures) : c'est exact à l'échantillon, alors qu'un enchaînement « à la fin du clip » d'`AudioStreamInteractive` tombe sur un tampon du mélangeur.
- **`<boss>.json`** : `bpm`, `bar_beats`, `debut`, `source` ; `sections` (mesures de la fiche et rapport des raccords ; pour chaque boucle, `coups` : par mesure, les doubles croches 0-15 des coups francs de grosse caisse `kick` et de caisse claire `caisse`, et des coups discrets `charleston` et `caisse_douce` (notes fantômes), relevés dans le morceau, `--coups-seuls` pour ne refaire qu'eux) ; `clips` : `fichier`, `sections`, `mesures`, `boucle`, `boucle_depuis`, `echantillons`.
- **Jeu** (`scripts/boss_track.gd`, branché dans `music.gd` › `follow_boss`, appelé par main.gd à chaque pas) : intro à l'éveil ; à chaque changement de phase, le drop part **au début de la mesure suivante** (AudioStreamInteractive, transition `NEXT_BAR`), puis sa boucle ; à la mort du boss, la fin à la mesure suivante ; mort du héros, fuite ou retour au menu : `defaite` s'il y en a une, sinon fondu d'une seconde. La musique suit l'horloge audio : le ralenti d'Éclat ne la touche pas. Les fichiers de boss ne sont pas touchés : le lecteur lit `boss.phase`, `boss.dead` et l'état de l'arène. Test : `tests/boss_track_test.gd` (morceau d'essai dans `tests/fixtures/boss_track/`). Film : `tools/boss-track-film.sh DOSSIER`.
- **Combat calé sur le morceau** (`scripts/boss_sync.gd`, posé par l'arène sur le boss) : l'intro couvre l'arrivée et le boss devient touchable et frappe au premier temps de la première boucle ; à chaque changement de phase, il est figé et invulnérable pendant tout le drop (la Flétrissure mue en phase 2, se transforme en phase 3) et le combat reprend au retour de la batterie, avec un éclat. Grille des mesures sur l'horloge audio quand le morceau joue (le ralenti d'Éclat ne la décale pas ; le drop effectivement parti recale la reprise), sinon sur le temps du jeu : mêmes durées sans son (tests, robot). Pendant chaque attente, le boss **charge** (`boss_base.gd › _charge_step`, dessin propre à chaque boss : `boss_finale.gd › _draw_charge_back/_front`) : impulsions sur la grille de plus en plus serrées (blanches, noires, croches, doubles croches sur la dernière mesure), énergie aspirée, secousse qui monte, caméra qui glisse vers lui ; il déborde sur le dernier temps et tout éclate au retour de la batterie (`_music_resume`). Boss sans morceau : rien ne change. **Partition de la Flétrissure** (`boss_finale.gd › SCORE`) : avec le morceau, chaque phase joue sa boucle en phrases de quatre mesures ; chaque phrase dit quelle attaque frappe sur quel temps (l'annonce part `ANNOUNCE_BEATS` temps avant, deux au moins), sur quelles mesures les grosses caisses lancent des ondes de choc à brèches (`WAVE`) et les caisses claires des roulements d'épines en spirale (`ROLL`), les charlestons des étincelles en jet tournant (`SPARK`) et les caisses douces des piqûres de racines autour du joueur (`PRICK`), et `deluge` au sommet de la phase 3 (ondes sur toutes les mesures, roulements des six bras). Enracinée, elle saute un coup sur deux sans quitter la grille. Sur la partition, ses coups blessent à `SCORE_DAMAGE` (elle frappe plus souvent). Les robots (`-- --autotest…`) suivent toujours le temps du jeu, même quand le morceau joue.
- **Descente de la finale** (`finale_arena.gd › begin_descent`) : la brèche lance le morceau ; plongée dans la brèche puis chute lente dans le puits de lumière sur la première moitié de l'intro (éclair de sève, sans écran noir), invocation sur la seconde. La Flétrissure : `intro` = mesures 9-16 du morceau (10,7 s, la montée seule) à chaque essai ; une fiche qui donne aussi une `intro_court` la réserve aux essais suivants et à l'entrée directe dans l'arène.
- **Approche** (facultatif, `approche` et `approche_boucle` dans la fiche → clip `approche`) : à l'approche d'une arène ouverte, le début du morceau monte et la musique du monde s'efface plus vite que lui (`music.gd › HAND_WORLD_OUT`), l'ambiance descendant à `BED_HAND` (au combat, elle se tait : `BED_BOSS` = 0) (`boss_arena.gd › approach_level` : de 0 à `APPROACH_RANGE` px de la bande `APPROACH_FULL` qui longe le mur, 1 dans cette bande : on n'y entend que l'intro ; `boss_track.gd › approach`, volume au plus `APPROACH_MAX`). À l'entrée, l'`intro` part au début de la mesure suivante (`enter`), sur la même grille, et le combat une intro plus tard (`boss_sync.gd › start`). Une section d'une seule mesure s'écrit `intro: 24`.
- **La Mère-Ronce** (`ronce.wav` d'Antoine, 160 BPM, la mineur, `assets/music/hand/ronce.fiche.txt`) : approche 1-8 puis 9-16 en boucle ; `intro` = la mesure 24 (celle d'avant le drop) : elle charge pendant cette mesure, invulnérable ; le combat part sur le drop (mesure 25). Phases : boucle_1 25-32 ; drop_1 = coupure et relance 39-40, boucle_2 41-56 ; drop_2 = fin de la montée 23-24, boucle_3 25-32 ; au cycle 2 et après, drop_3 39-40 et boucle_4 41-56 pour la phase exaltée ; fin 57-58. **Partition** (`boss_ronce.gd › SCORE`, phrases de quatre mesures, une attaque par mesure environ ; volées en croches, racines de la partition qui jaillissent une par temps pendant l'attaque suivante) et **batterie qui attaque** (`DRUMS_POWER`, par phase) : grosses caisses → ondes de ronces à brèches (`WAVE`) ou pouls courts (`PULSE`), caisses claires → épines en spirale (`ROLL`), charlestons → aiguilles en jet tournant (`SPARK`), caisses douces → petites racines autour du joueur (`PRICK`) ; chaque phase suit plus de percussions (caisses claires seulement sur les temps en phase 2, toutes en phase exaltée…), et sa dernière phrase est un `deluge` en phase exaltée. Test : `tests/ronce_musique_test.gd` (aussi `-- --cycle=2`). Film : `tools/ronce-film.sh DOSSIER [TAILLE] [CYCLE]`.
- **L'Amanite-Mère** (`amanitemere.wav` d'Antoine, 165 BPM, la majeur / fa# mineur, `assets/music/hand/spore.fiche.txt`) : approche 1-8 puis 9-16 en boucle (nappe, puis le 808 sans batterie) ; `intro` = la mesure 16 (le fill) : elle charge, invulnérable ; le combat part sur le drop (mesure 17). Le morceau n'a pas de coupure : chaque drop rejoue 15-16 (le 808 seul et le fill). Phases : boucle_1 17-32 (A) ; boucle_2 33-48 (B, plus lourde) ; boucle_3 17-48 (A puis B) ; au cycle 2 et après, boucle_4 33-48 pour la phase exaltée ; fin 49-52. Coups relevés sur des bandes propres au morceau (`bande_kick`, `bande_caisse`, `bande_charleston` dans la fiche : le 808 couvre les bandes par défaut). **Partition** (`boss_spore.gd › SCORE`, une attaque par mesure environ, volées en croches, nuages qui crèvent sur leur temps, ronds de sorcière un par temps) et **batterie qui attaque** (`DRUMS_POWER`) : grosses caisses → ronds de sorcière à brèches ou pouls, claques → bouffées de spores en spirale, charlestons → spores en jet, caisses douces → petites vesses autour du joueur. Moteur commun aux deux : `scripts/boss_score.gd` (partition, batterie, coups sautés). Gamme : `audio.json › spore › hand_track` (la ionien). Test : `tests/spore_musique_test.gd` (aussi `-- --cycle=2`). Film : `tools/amanite-film.sh DOSSIER [TAILLE] [CYCLE]`.
- **Le Harfang de cendre** (`harfang.wav` d'Antoine, 160 BPM, mi, majeur et mineur alternés, `assets/music/hand/vent.fiche.txt`) : approche 1-6 puis 3-6 en boucle (la nappe) ; `intro` = la mesure 8 (la coupure, un grand coup grave sur le dernier temps) : il charge, invulnérable ; le combat part sur le drop (mesure 9). Une seule matière de boucle (le groove 9-40, coupé à la 24) : boucle_1 9-16 ; drop_1 23-24, boucle_2 25-40 ; drop_2 = la montée et la coupure 7-8, boucle_3 9-40 (tout le morceau) ; au cycle 2 et après, drop_3 23-24 et boucle_4 25-40 pour la phase exaltée ; fin 40-41 (l'arrêt net et la queue). Coups relevés sur `bande_caisse` 1,5-5 kHz et `bande_charleston` 9-16 kHz. **Partition** (`boss_vent.gd › SCORE`, une attaque par mesure environ ; salves de plumes en croches ; l'impact du piqué tombe sur son temps (`DIVE_BEATS`), chaque passage de la rasante aussi, un tous les trois temps (`SWOOP_BEATS`)) et **batterie qui attaque** (`DRUMS_POWER`) : grosses caisses → bourrasques à brèches ou souffles, caisses claires → plumes en spirale, charlestons → duvet en jet tournant, caisses douces → plumes qui tombent du ciel autour du joueur ; en vol, il ne lance que ces dernières. Moteur commun : `scripts/boss_score.gd`. Gamme : `audio.json › vent › hand_track` (mi dorien). Test : `tests/vent_musique_test.gd` (aussi `-- --cycle=2`). Film : `tools/harfang-film.sh DOSSIER [TAILLE] [CYCLE]`.
- **Le Saule exsangue** (`seve.wav` d'Antoine, 165 BPM, sol mineur, `assets/music/hand/seve.fiche.txt`) : approche 1-8 en boucle (la nappe) ; `intro` = la mesure 16 (la montée) : il charge, invulnérable ; le combat part sur le drop (mesure 17). Trois variations, une par phase : boucle_1 17-24 (la première) ; drop_1 = fin de phrase et coupure 31-32, boucle_2 33-40 (la mélodie par-dessus) ; drop_2 47-48, boucle_3 49-56 (la plus dense : caisses claires en rafales) ; au cycle 2 et après, drop_3 47-48 et boucle_4 49-64 pour la phase exaltée ; fin 64-68 (la dernière mesure et la queue). **Partition** (`boss_seve.gd › SCORE`, une attaque par mesure environ ; graines en croches, siphon de trois temps (`SIPHON_BEATS`), liane de quatre temps au plus (`VINE_BEATS`)) et **batterie qui attaque** (`DRUMS_POWER`) : grosses caisses → ondes de sève à brèches ou frissons, caisses claires → gouttes en spirale (toutes en phase 3), charlestons → gouttelettes en jet tournant, caisses douces → petites racines qui percent autour du joueur, dès la phase 1. Gamme : `audio.json › seve › hand_track` (sol éolien, les notes du mib lydien de la zone : rien ne frotte). Test : `tests/seve_musique_test.gd` (aussi `-- --cycle=2`). Film : `tools/saule-film.sh DOSSIER [TAILLE] [CYCLE]`.
- **La Phalène de verre** (`aube.wav` d'Antoine, 165 BPM, fa# mineur, `assets/music/hand/aube.fiche.txt`) : approche 1-8 en boucle (la nappe) ; `intro` = la mesure 16 (le fill) : elle charge, invulnérable ; le combat part sur le drop (mesure 17). Deux parties : boucle_1 17-24 (A) ; drop_1 = fin de phrase et fill 31-32, boucle_2 33-40 (B, plus lourde) ; drop_2 = la montée et le fill 15-16, boucle_3 17-48 (A puis B) ; au cycle 2 et après, drop_3 31-32 et boucle_4 33-48 pour la phase exaltée ; fin 49-52 (la dernière note qui s'éteint). **Partition** (`boss_aube.gd › SCORE`, une attaque par mesure environ, annoncée en trois temps (deux pour les écailles) ; écailles en croches, seconde salve de rayons deux temps après la première (`RAYS_BEATS`), balayage de deux temps par passage (`SWEEP_BEATS`)) et **batterie qui attaque** (`DRUMS_POWER`) : grosses caisses → anneaux de lumière à brèches ou halos, caisses claires → éclats de verre en spirale, charlestons → aiguilles de verre en jet tournant, caisses douces → petits rais de lumière qui tombent autour du joueur, dès la phase 1. Gamme : `audio.json › aube › hand_track` (fa# éolien ; pas le la lydien de la zone : ré et non ré#). Test : `tests/aube_musique_test.gd` (aussi `-- --cycle=2`). Film : `tools/phalene-film.sh DOSSIER [TAILLE] [CYCLE]`.
- **L'Ancien pétrifié** (`racine.wav` d'Antoine, 170 BPM, do mineur, `assets/music/hand/racine.fiche.txt`) : approche 1-8 en boucle (la nappe) ; `intro` = la mesure 16 (la montée : le 808 se coupe, la batterie entre) : il s'arrache à la roche, invulnérable ; le combat part sur le drop (mesure 17). Deux parties : boucle_1 17-24 (A) ; drop_1 = fin de phrase et fill de grosses caisses 31-32, boucle_2 33-40 (B, plus lourde) ; drop_2 = le 808 seul et la montée 15-16, boucle_3 17-48 (A puis B) ; au cycle 2 et après, drop_3 31-32 et boucle_4 33-48 pour la phase exaltée ; fin 48-52 (la dernière mesure et la queue). Coups relevés sur `bande_kick` 70-150 Hz (le 808 tient le grave), `bande_caisse` 1,5-5 kHz, `bande_charleston` 8-14 kHz. **Partition** (`boss_racine.gd › SCORE`, une attaque par mesure environ, annoncée en deux à quatre temps (`ANNOUNCE_BEATS`) ; les pas de la foulée tous les deux temps (`STRIDE_BEATS`)) et **batterie qui attaque** (`DRUMS_POWER`) : grosses caisses → ondes de choc dans la roche à brèches ou secousses, caisses claires → éclats de pierre en spirale, charlestons → échardes de bois en jet tournant, caisses douces → gravillons qui tombent de sa cime autour du joueur, dès la phase 1. Gamme : `audio.json › racine › hand_track` (do phrygien ; pas le do dorien de la zone : réb et lab). Test : `tests/racine_musique_test.gd` (aussi `-- --cycle=2`). Film : `tools/ancien-film.sh DOSSIER [TAILLE] [CYCLE]`.
- **Export** : le jeu complet embarque `assets/music/hand/` ; la démo (Ronce seule) n'embarque que le morceau de la Mère-Ronce (ceux de la Flétrissure, de l'Amanite-Mère, du Harfang, du Saule, de la Phalène et de l'Ancien et les fiches en sont exclus).
- **Descente : musiques provisoires** (jalon 15, tâche M ; `tools/musiques-descente.py`, qui relit les morceaux d'Antoine dans `/mnt/project-files/audio/` : `python3 tools/musiques-descente.py [--seulement ID…]`). Un morceau de boss par **vraie forme**, identifiant = celui du dessin (`scripts/creature_art/descente/_<id>.gd`) : `mycelium` (d'après `amanitemere.wav`), `nymphe` (`aube.wav`), `rhizome` (`ronce.wav`), `harfang_terre` (`harfang.wav`), `buveur` (`seve.wav`), `socle` (rendu en numpy d'`ancien-theme.mid`, do mineur : l'Ancien n'a pas encore de morceau fini) et `racine_fletrissure` (le fond, d'après `breakcore.mp3`). **Même tonalité** que le morceau repris (aucun changement de hauteur ; `audio.json › <id> › hand_track` = celui de sa région de surface), passé dans un filtre « sous terre » propre à chaque forme (passe-bas, écho de caverne, chorus pour l'eau). **Cinq phases** : `boucle_1` à `boucle_5`, `drop_1` à `drop_4` (`drop_n` mène à la phase n + 1, `boss_track.gd › set_phase` le sait déjà) ; les phases 4 et 5 sont des sections **ajoutées après le morceau** (la boucle la plus lourde, plus une couche à l'octave ; la phase 5 sature et monte d'un souffle), la fin est recollée en dernier pour garder son écho. Point d'accroche d'un boss de la vague 2 : son identifiant (`BossTrack.track_data("mycelium")` ; l'arène de la vraie forme lui donne cet identifiant comme les régions de surface). Antoine remplace un morceau par le sien avec `tools/boss-track.sh <fichier> <fiche> <id>` (même identifiant, fiche de la même forme : `<id>.fiche.txt`) ; rien d'autre à toucher. Test : `tests/descente_musiques_test.gd`.
- **Descente : ambiance des étages** : `audio.json › humus`, `galeries`, `nappe`, `fond` (les quatre valeurs de `etages.json › musique`, jalon 15 tâche X : `Music.set_mood(vie, <valeur>)`), musique du code dans la gamme de la région dont l'étage reprend l'ambiance (humus : Spore, fa# phrygien ; galeries : Racine, do dorien ; nappe : Sève, mib lydien ; fond : la finale, sib phrygien), plus sourde (`pad_lp` à 75 %, bourdon plus fort), seulement les couches `sombre` et `combat` (`layers`), nappe d'ambiance (`bed`) aux gouttes et grincements. Antoine les remplacera par ses morceaux ; il suffit de changer `etages.json › musique` ou de réécrire l'entrée.

## Points et greffes du monde

Chaque région décrit ce qu'elle donne, hors des niveaux : `heart › reward` et `boss › reward` (`{"points": 2, "graft": "greffe_mere"}`), `altars` et `secrets` :

```json
"altars":  [{"id": "ronce_1", "name": "Autel des épines", "dist": 980, "side": -0.85, "points": 1, "graft": "greffe_soeurs"}],
"secrets": [{"id": "ronce", "name": "La graine enfouie", "dist": 2380, "side": 0.95, "points": 1, "graft": "greffe_graine"}]
```

`Content.rewards()` les rassemble (`boss`, `coeur` par région ; `altars`, `secrets` avec leur `region`).

Un autel (`altar.gd`) est placé à `dist` pixels de la graine, `side` (de -1 à 1) le décale vers un bord du secteur de la région ; il est poussé hors des buissons. On le devine à 520 px, on le ravive en s'y tenant 1,5 s (2,5 s et 230 px pour un secret, presque invisible). `graft` vide : une greffe tirée parmi celles de la source.

Les points passent par `Game.grant_points(n, source, clé)` : une même clé ne donne qu'une fois par partie (drapeau `points_<clé>`), le HUD annonce la source (signal `Game.points_granted`). Drapeaux posés : `autel_<id>_vu` et `secret_<id>_vu` (aperçu), `autel_<id>` et `secret_<id>` (ravivé), `points_<région>_boss`, `points_<région>_coeur`, `points_hors_niveau` (total). Les autels et secrets sont dans les groupes `autel` et `secret` (propriétés `id` et `region`).

## Trouvailles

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

## Objectifs

`objectives.json` : `{"objectives": [...]}`. Chaque objectif a un `id`, une `region` (sauf les objectifs communs, comme le premier nœud), un `title`, un `text`, `"main": true` pour la suite principale (ordre du fichier), une `condition`, éventuellement une `target` (cible de la veine de sève, de la feuille et de la carte) et une `reward` (`points` donnés une seule fois ; `text` n'est plus affiché). Un objectif est accompli dès que sa condition est vraie, dans n'importe quel ordre ; l'objectif en cours est le premier principal qui ne l'est pas, après la dernière étape marquée `"milestone": true` déjà accomplie (le Cœur, le boss) : un joueur qui purifie le Cœur avant d'avoir ravivé un sanctuaire n'est pas renvoyé en arrière, et l'étape sautée reste ouverte (« étape passée »). Les drapeaux qui finissent par `_vu` (autel ou secret seulement aperçu) ne comptent pas dans `flag_count`.

| `condition.type` | Vrai quand |
| --- | --- |
| `nodes` (`count`) | au moins `count` nœuds sont appris (la graine ne compte pas) |
| `flag` (`flag`) | `Game.flags[flag]` est vrai |
| `flag_count` (`prefix`, `count`, `exclude`, `region_only`) | au moins `count` drapeaux vrais commencent par `prefix` (sauf ceux de `exclude`) ; avec `"region_only": true`, sans ceux des lieux des autres régions |
| `counter` (`flag`, `count`) | `Game.flags[flag]` vaut au moins `count` |
| `keystone` (`branch`) | un nœud clé de la branche est appris |
| `hearts` | tous les Cœurs de la région de l'objectif sont purifiés |

`target.type` : `none`, `seed`, `demo_seal` (le sceau de ronce sur la brèche de la graine, démo seulement), `heart` (le Cœur de la région le plus proche du joueur parmi ceux qui restent) et `arena` (celle de la région de l'objectif), `finale` (la brèche au pied de la graine, puis la Flétrissure une fois descendu), ou `group` (le plus proche des nœuds du groupe `group`, dans la région de l'objectif, dont le drapeau `<done_prefix><id>` n'est pas levé). `needs_group` masque l'objectif tant que le groupe est vide (le monde n'a pas encore de sanctuaire ou d'autel) ; `needs_flag` le masque tant que ce drapeau n'est pas posé (l'objectif `finale` attend `finale_ouverte`).

**Ce que les autres systèmes doivent poser** : `sanctuaire_<id>` à la ravivation d'un sanctuaire (le sanctuaire de la graine s'appelle `sanctuaire_graine` et ne compte pas), `autel_<id>` à la découverte d'un autel, `secret_<id>` pour un secret, `<région>_coeur<n>_purifie`, `<région>_coeur_purifie` et `<région>_boss_vaincu` (déjà posés). Les sanctuaires et les autels se rangent dans les groupes `sanctuaire` et `autel` (nœuds Node2D avec une propriété `id`) pour que la carte et la flèche les trouvent. Un élite vaincu émet `main.elite_killed(enemy)` : `Objectives` le compte dans `elites_tuees`. Les points des objectifs facultatifs passent par `Game.grant_points(n, "quete")` quand il existe.

La reverdie « région purifiée » se lance sur place peu après la victoire sur le boss d'une région (`<région>_boss_vaincu`), sans écran, sans pause et sans texte (`region_fanfare.gd`, jalon 11) : la région reverdit depuis l'arène, ses Cœurs et son centre. Elle pose `<région>_fin_vue` dès le début et ne revient plus ; la carte du monde rejoue la région qui reverdit et le sceau brisé à sa prochaine ouverture. Après la dernière région, la cendre reflue vers la graine (flocons qui dérivent, onde qui se resserre) et la finale s'ouvre (voir « Finale »). Les titres et textes des objectifs ne s'affichent plus en jeu (ni journal ni suivi écrit) : la veine de sève (`sap_vein.gd`) et la feuille au bord de l'écran suivent `target`. L'objectif en cours d'une région se lit avec `Objectives.current(région)`. `tools/godot.sh --headless -s res://scripts/check_data.gd` contrôle le fichier.

## Démo

La démo Steam tourne quand l'export a la fonctionnalité `demo` (presets « démo » de `export_presets.cfg`), ou avec `-- --demo` (tests, robots). Le code la lit par `Game.is_demo()` (ou `Demo.active()` dans un script lancé par `-s`). `demo.json` :

- `regions` : régions ouvertes (`["ronce"]` : la région de Ronce entière, ses trois Cœurs et la Mère-Ronce, sans limite de temps). Les autres restent dans le monde, mais une ronce épaisse (`scripts/demo_wall.gd`) les ferme : le long des bords des secteurs ouverts et autour de l'oasis de la graine. Personne ne la franchit (héros, Flétris, apparitions) ; la carte voile les régions fermées et n'y montre ni Cœurs, ni arène, ni lieux.
- `hearts_needed` : Cœurs à purifier pour ouvrir l'arène de la Mère-Ronce (2 sur 3, jalon Vitrine V5, « à régler » avec l'équilibrage ; 0 ou absent = tous). Le jeu complet garde les trois ; en démo le Cœur resté debout est purifié d'office avec le drapeau de la région, la carte et les objectifs comptent « 2 / 2 ».
- `wall` : `reach` (profondeur de la haie côté fermé, px), `margin` (place entre la haie et le héros), `seal_reach` (distance du sceau à laquelle la fin de démo se lit).

Arbre : il reste entier. Ne s'apprennent pas en démo, et sont cerclés d'une ronce (infobulle : « Dans le jeu complet. ») : les nœuds flétris qu'une région fermée libère (`requires_flag` d'une autre région) et les nœuds des frontières hybrides entre deux branches fermées. Un nœud déjà appris (partie du jeu complet reprise dans la démo) le reste.

Objectifs : seulement ceux des régions ouvertes et les communs ; un objectif `"demo_only": true` n'existe qu'en démo (`demo_sceau` : après la Mère-Ronce, la veine mène au sceau de la graine, `needs_flag` `ronce_boss_vaincu`, accompli par le drapeau `demo_sceau_vu`).

Fin de démo : sans écran ni pause. La reverdie de Ronce se joue comme dans le jeu complet, la boucle continue ; la brèche au pied de la graine reste scellée par un nœud de ronces sous lequel une lumière de sève bat (les baies de la haie aussi), et une seule ligne s'écrit dans l'herbe quand on s'en approche.

Sauvegarde : même fichier, même format. Le jeu complet reprend une partie de la démo sans perte ; la démo reprend une partie du jeu complet (le héros resté derrière la ronce repart de la graine). Test : `tests/demo_test.gd` ; robot : `tools/aventure.sh --demo` ; captures : scénario visuel `demo` (1280x720 et 1280x800).

## Finale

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

## Étages

`etages.json` décrit la descente sous les racines (jalon 15, « Le puits ») : trois étages et le fond, lus par l'autoload `Etages` (`scripts/etages.gd`) ; la carte et le puits sont dans `scripts/etage_map.gd` (`main.etage_map`).

```json
"actif": true,
"defaut": {"loi": "", "palette": "gris", "musique": "finale",
           "carte": {"rayon_anneau": 1150, "rayon_chambre": 340, "rayon_puits": 280, "largeur_couloir": 190, "couloirs": "anneau+rayons"},
           "chambres": [], "gardiens": [], "epreuve": "", "ennemis": {}},
"etages": {"1": {"loi": "nuit", "palette": "humus", "chambres": [{"id": "ronce", "region": "ronce"}, …]}, "2": {…}, "3": {…}, "4": {…}}
```

- **Lecture** : `Etages.value("clé", défaut, n)` lit l'étage `n` (l'étage en cours par défaut), sinon `defaut` ; quand les deux donnent un dictionnaire, ils se fusionnent (l'étage l'emporte) : le fond ne change que `rayon_anneau`, `rayon_puits` et `couloirs` de `carte`. `actif: false` coupe la descente (la fin revient à la surface) ; la démo n'a jamais de descente.
- **Étage** : `Game.etage` (0 surface, 1 L'humus, 2 Les galeries, 3 La nappe, 4 le fond) et `Game.etage_max` (le plus profond atteint dans le cycle), sauvegardés (format 10) ; `Game.etage_entered(n)` à chaque changement. Un cycle suivant repart de la surface.
- **Clés** : `loi` (`nuit`, `murs`, `maree` : la loi de l'étage, lue par la vague 1), `palette` (clé de `Art.ETAGES` : `terre`, `sol`, `trait`, `lueur`), `musique` (groupe de `audio.json › regions`), `carte` (géométrie), `chambres` (`id`, `region` : sa région de surface, qui donne son angle ; `angle` en degrés, `distance` et `rayon` facultatifs), `gardiens` (ids), `epreuve` (id), `ennemis` (libre, pour la vague 1).
- **Gardiens** (`gardiens_cfg`, vague 2, `scripts/etage_arene.gd`) : `{"<id>": {...}}` par étage, une arène par entrée, créée quand l'étage est monté. Clés : `script` (boss `extends BossBase`), `nom`, `chambre` (id d'une chambre, `puits`, ou `fond` / absent = `ending_center()` du fond), `rayon` (défaut : rayon de la chambre − 30), `rayon_min` (resserrement), `couleur` (barre), `couleur_vie`, `phases` (noms, un par phase : cinq pour une vraie forme), `phases_exaltees`, `musique` (morceau `assets/music/hand/<musique>.json`, défaut : l'id, point d'accroche `boss_<id>`), `matiere` (signatures de `boss_eclat.gd`, clé de `feel.json › boss › materials` ; défaut : celle de la région de la chambre, `finale` au puits et au fond), `points` (2), `greffe` (id), `apres` (ids de gardiens du même étage à vaincre d'abord). Entrer à moins de `rayon − 70` px du centre réveille le gardien (jamais pendant le banc `SCENE=etage<n>`, qui traverse les chambres ; endormi, son dessin est rafraîchi à 15 images/s) ; un mur de racines tient le héros (sans dégâts) ; vaincu, il pose `etage<n>_<id>` et émet `Etages.guardian_defeated(n, id)` ; tombé, le héros renaît au pied du puits et le gardien se rendort. `heritages` (par étage, ids des vraies formes dont le drapeau `etage<n>_<id>_heritage` ouvre le nœud clé d'héritage, même avant que le gardien soit décrit ; `Heritage.sync`) ; Décrire `gardiens_cfg` ne bloque pas l'étage : ajouter l'id à `gardiens` quand le combat se termine pour de bon. Le boss pose ses objets d'arène dans `arena.props` (vidé au signal `arena.reset(won)`), `arena.started(boss)` part au réveil, `arena.relocate(centre, rayon)` déplace l'arène.
- **Déblocage** : un gardien ou une épreuve d'id `x` de l'étage `n` est fait quand le drapeau `etage<n>_x` est posé (`Etages.flag(n, "x")`). L'étage `n` est fait quand tous ses `gardiens` et son `epreuve` le sont (sans rien de décrit, il est fait d'office) ; l'étage 1 s'ouvre avec le puits (`puits_ouvert`), l'étage `n + 1` quand `n` est fait. Le fond fait pose `fond_vaincu` : la fin de l'aventure s'y joue (`fin_au_fond`), et le fruit du cycle suivant y pousse.
- **Passages** (sans menu ni écran, une seconde à se tenir) : le puits au pied de la graine descend au plus profond atteint, ou à l'étage d'après s'il est ouvert ; dans un étage, la lumière du puits (au centre) remonte, et la faille (au nord du puits, ouverte quand l'étage est fait) descend.
- **Ennemis d'étage** (`scripts/etage_foes.gd`, `main.etage_foes`, clé `ennemis`, étage puis `defaut`) : à l'arrivée chaque chambre reçoit `peuplement` habitants, puis une apparition toutes les `intervalle` s (`salve`) dans une chambre hors de l'écran (`distance` : min et max en px), au plus `plafond` ennemis et `par_chambre` par chambre, `actif: false` coupe tout. Sortes : celles de la région de la chambre (`regions/<id>.json › spawn › kinds`, ou `sortes` : poids par id de région), `part_region` de chance, sinon un Flétri ordinaire. Menace = max(`menace_plancher`, `menace_facteur` × menace au fond d'une région) : plus haute qu'à la surface, sans équilibrage fin. Les ennemis restent dans les salles (`keep_inside`). Effets de loi, lus par l'API de la loi quand elle existe (`Nuit`, `Murs`, `Maree` ; hors de la loi, rien ne change) : nuit (`lumieres` : Luciole flétrie = lumière ennemie, Sporule qui éclate en lumière), murs (un mur fermé arrête les ennemis, le Termite suit `Murs.path`, le Scarabée traverse), marée (`eau` : vitesse de la Sangsue de vase, durée des traînées du Traîne-vase entre marée basse et haute ; le Crapaud file vers `Maree.islands()`).
- **Loi `murs`** (étage II, `scripts/etage_murs.gd`, autoload `Murs`) : `"murs": {"temps": 8, "annonce": 2, "fermes": 4, "haies": true, "graine": 1}`. Une porte de racines au milieu de chaque couloir et une haie dans chaque chambre (du bord vers le centre, jamais jusqu'au bord d'en face) ; à chaque mesure de `temps` temps de la musique d'étage, au plus `fermes` portes sont fermées (tirées une à une, chacune seulement si le puits et les six chambres restent reliés) et chaque haie levée une fois sur deux ; `annonce` temps avant, ce qui va bouger frémit (trait clair au sol, son `murs_ferment`). `graine` change les tirages. API : `Murs.active()`, `open(i)`, `blocked(a, b)`, `path(from, to)`, `steer(from, to)`, `keep_out(pos, r)`, `warning(i)`, signal `changed(mesure)`, et pour les gardiens `hold(i, fermée, mesures)` (une fermeture qui couperait la carte est refusée), `release_all()`, `passages(id de salle)` ; `keep_inside` de la carte et le déplacement à la souris en tiennent compte. Décor de l'étage : `scripts/etage_galeries.gd` (cuit en carreaux).
- **Épreuve de la Larve aveugle** (étage I, id `larve`, `scripts/etage_larve.gd`, `main.etage_larve`) : un bloc `larve` dans l'étage 1 règle l'épreuve (`chutes` : écrasements à obtenir, portées du bruit `rayon_tir`, `rayon_competence`, `rayon_esquive`, `rayon_pas`, `etouffe` et `rayon_masque` près d'un champignon, `rayon_piege`, `annonce_piege`, `recharge_piege`, `assomme`, `degats`, `recharge_morsure`, `champignons`, `vitesse_rode`, `vitesse_chasse` ; défauts dans `DEFAUT`). Elle se joue dans la chambre de Racine : la larve sort de son terrier, chasse au bruit (la marche ne s'entend que sur les temps forts de la musique d'étage), et le piège de stalactites ne tombe que sur une larve qui chasse ; après `chutes` écrasements elle rentre en rampant dans son terrier et l'épreuve pose le drapeau `etage1_larve`. Liée à la loi de la nuit : un bruit éclaire son point de départ, le rugissement éteint un instant le masque du héros (`Nuit.dim_mask`), les champignons qui sonnent sont des lumières qui battent sur les temps. Le robot la finit en marchant (`bot_drive`, `bot_input()`).
- **Épreuve `greffe`** (étage II, `scripts/etage_greffe.gd`, `main.etage_greffe`) : `"epreuve": "greffe"` et un bloc `"greffe": {"mesures": 8, "zone": 175.0, "recul": 0.5, "delai_vague": 1.1, "bouches_max": 3, "base": 3, "croissance": 1, "sortes": ["fletri", "cendreux"], "part_seconde": 0.4, "grand": "colosse", "grand_des": 3}`. Dans la chambre de Racine, une greffe de racine à tenir `mesures` mesures de la loi des murs (une mesure = `murs › temps` temps) en restant dans sa `zone` ; hors de la zone l'avancée retombe (`recul`), elle repart de zéro à la mort du héros. À chaque mesure, des portes de la chambre (`Murs.passages`, jusqu'à `bouches_max`, une de plus toutes les deux vagues) sont tenues ouvertes (`Murs.hold`), frémissent `delai_vague` secondes, puis les ennemis y entrent (`base` + `croissance` par bouche toutes les deux vagues, un `grand` à partir de la vague `grand_des`). La prise pose `etage2_greffe` et relâche les portes. Siège repris de `heart.gd` (barre, avancée, vagues). Test `tests/etage_greffe_test.gd`, robot `tools/aventure.sh --etage=2`.
- **Essais** : `-- --etage=N` commence une partie à l'étage N ; `tools/aventure.sh --etage=N` joue la descente seule ; `tests/etages_test.gd`.
- **Décor des chambres** (`scripts/etage_decor.gd`, `scripts/world_art/etage_paint.gd`) : chaque chambre est un creux de trois quarts aux couleurs de sa `region` (parois en strates, poche de la région, sol et matière de `world_bake/sol/<region>.gd`), le décor de la région (`decor_compose.gd › LISIERES`) au bord des chambres et des couloirs, dans les teintes de la `palette` ; cuit par carreaux de 512 px à l'arrivée dans l'étage. Clés de palette en plus : `croute`, `strate_haut`, `strate_bas`, `fissure`, `dessus`, `racine` (et `_ombre`, `_reflet`), `fil`, `chair`, `chapeau`, `champi_lueur`, `nuit`, `yeux` (`Art.ETAGES`, « gris » par défaut). Les étages suivants ajoutent leurs détails par `etage_map.extra_paint(ci, rect, g)`. `decor_chambres` (`{"bord": 30, "grappe": 20, "grand": 4}` par défaut) et `decor_couloirs` (1) règlent la part de ce décor de surface : un étage qui a son propre décor de chambre en demande moins (les galeries : `scripts/etage_galeries_chambres.gd`, piliers et cheminées d'argile, nids de vers luisants et l'objet de la région de chaque chambre).
- **Loi `nuit`** (`scripts/etage_nuit.gd`, classe `Nuit`) : le noir presque complet, en une passe plein écran ; sources : masque du héros, puits, champignons phosphorescents de l'humus, coups, compétences, projectiles, Flétris qui annoncent ou portent un coup (sur les temps du morceau en combat de boss). API : `Nuit.active()`, `Nuit.light_at(pos)`, `Nuit.lit(pos)`, `Nuit.add_light(pos, rayon, durée, intensité)`, `Nuit.dim_mask(k, durée)`. Les annonces (`Art.telegraph`) restent lisibles par-dessus le noir ; réglage « Nuit plus claire » (`Settings.bright_night`). Test : `tests/etage_nuit_test.gd` ; banc : `--bench-scene=etage1`.
- **Marée** (étage III, `loi: "maree"`, `scripts/etage_maree.gd`) : `maree` = `{"temps_montee": 16, "palier": 0.12, "basse": 0.18, "haute": 0.8, "ralenti": 0.55}` : l'eau monte pendant `temps_montee` temps de la musique puis redescend autant (un cycle = deux phrases, calé sur l'horloge de music.gd), reste étale `palier` (part de chaque demi-cycle) en haut et en bas ; `basse` et `haute` : hauteur de l'eau sur le relief (0 à 1 : le lit est entre 0,03 et 0,51, les racines à 0,9, les îlots à 1) ; `ralenti` : part de la vitesse de marche gardée dans l'eau profonde (l'esquive n'est pas ralentie). API pour les ennemis, épreuves et vraies formes : `Maree.level()`, `Maree.flooded(pos)`, `Maree.depth(pos)`, `Maree.slow_at(pos)`, `Maree.islands()`, `Maree.ripple(pos, force)`, signaux `Maree.law().rising` / `falling` ; pour les vraies formes, `Maree.hold(niveau)` / `Maree.release()` (un gardien tient la marée pendant son combat ; rendue, elle rejoint la musique en fondu) et `Maree.raise(id, pos, rayon)` / `Maree.drop(id)` (îlot posé par un boss, sans recuisson : les épaules du Socle). Vérifié par `tests/etage_maree_test.gd`.
- **Gardiens de la nappe** (étage III, vague 2 V3) : `buveur` (`boss_buveur.gd`, chambre `seve` : il tient la marée, boire = elle baisse, crachat = elle monte et une vague ne frappe que dans l'eau) et `socle` (`boss_socle.gd`, chambre `racine` : visage au fond, mains en cercles sur les temps, épaules en îlots dès la phase 3) ; leurs chambres ont `rayon` 570. Tests `tests/vraie_forme_buveur_test.gd`, `tests/vraie_forme_socle_test.gd` ; captures `tests/bestiaire/descente/combat_nappe.gd`.
- **Remontée de sève** (étage III, `epreuve: "remontee"`, `scripts/etage_remontee.gd`) : `remontee` = `{"depart": "vent", "etapes": ["puits"], "maree_min": 0.6}` : la goutte attend sur la grande île de la chambre `depart` ; on la porte d'île en île (l'esquive franchit l'eau, rester dans l'eau 0,45 s la fait tomber au départ du tronçon, sans dégâts) ; chaque grande île des `etapes` atteinte à sec devient le départ du tronçon ; au pied du puits, la faille boit la goutte quand `Maree.level()` ≥ `maree_min` : drapeau `etage3_remontee`. Pas sauvegardée (reprise = goutte au départ). Vérifiée par `tests/etage_remontee_test.gd`.

## Ajouter du contenu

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

## Équilibrage des builds

`builds.json` décrit des builds types : une liste de nœuds visés (`targets`, identifiants stables comme `key:nova` ou `c:ronce:sang:s1`), les choix des maîtrises et mutations (`choices`) et la façon de jouer du robot (`style` : `distance`, `melee` pour aller au contact, `tank` pour rester au milieu des ennemis). Le robot passe au niveau 20, apprend à chaque point le prochain nœud du plus court chemin vers la première cible pas encore acquise, puis complète avec les nœuds de sa branche (`branch`, Ronce par défaut) les plus proches de la graine.

```
tools/godot.sh --headless --fixed-fps 60 -- --autotest=build:fouet --build-time=180 --build-level=20 --seed=1
tools/balance.sh                 # epines, fouet et saignement, graines 1 à 3, sans affichage et en parallèle
SEEDS="1 2 3 4 5 6 7 8 9 10" tools/balance.sh
```

Pendant la mesure, le niveau reste figé (mêmes points et même difficulté pour tous les builds) et une mort ne vide pas l'écran : le robot repart sur place avec toute sa vie, et chaque mort compte 10 s de plus dans le temps de jeu. Le score est le nombre d'ennemis vaincus par minute ; `tools/balance.sh` compare les builds d'une même branche (échec si le meilleur dépasse le moins bon de plus de 30 %) puis les branches entre elles (moyenne de chaque branche, échec au-delà de 35 %). `tools/zone.sh --region=<id>` joue une région de bout en bout. Une cible absente de l'arbre est ignorée et signalée.

## Traduction

Les textes des données (champs `name`, `text`, `desc`, `title`, `label`, `short`, `head`, `lines`,
`map_name`, `phases`, `requires_text`…) restent écrits en français dans les JSON : **on ne réécrit
jamais un JSON pour la traduction**. `tools/i18n.sh` les lit et les range dans les catalogues
`godot/locale/` (`tree.pot`, `fr.po` identique à la source, `en.po` à remplir). Chaque nombre d'un
texte devient `{0}`, `{1}`… dans le catalogue : régler un chiffre dans un JSON ne casse pas sa
traduction, et le nombre est réécrit à la façon de la langue (1,5 en français, 1.5 en anglais).
Un champ dont la clé commence par `_` est un commentaire, jamais extrait.

Dans le code, un texte des données s'affiche avec `Loc.data(texte)` ; un texte du code avec `tr()`,
`Loc.t()` (gabarit `%s`, jamais de concaténation), `Loc.tn()` (pluriel), `Loc.tc()` (contexte) ou
`Loc.key()` (texte posé dans un Control, qui se traduit lui-même). Un littéral jamais montré se marque
`# i18n: non`. Après un ajout de texte : `tools/i18n.sh` (la CI échoue sur `tools/i18n.sh --check`
si les catalogues ne sont pas à jour). `tools/i18n.sh --missing en` liste ce qui reste à traduire.
Le nom du jeu se lit dans `project.godot` (`Loc.game_name()`), jamais écrit en dur.

## Rejouer un boss (jalon Vitrine, lot R)

Une fois la Mère-Ronce vaincue, la pierre de rejeu posée près du sanctuaire voisin de l'arène la relance (se tenir dans son cercle 1,6 s). Le héros est posé dans l'arène et le combat est celui de la première fois (même morceau, phases du cycle courant). `Game.replay` est vrai pendant ce combat et rien ne reste : pas de drapeau, de point d'arbre, de greffe, de succès Steam ni d'héritage ; pas de sève (`Game.add_xp` ignoré, pas d'orbes), pas de compteur de morts ni de Souffle ; tomber ramène à la pierre avec toute la vie, sans sève lâchée ; pas de sauvegarde automatique pendant le rejeu. Pas de classement : la durée s'affiche sous la barre du boss et à la fin (le dernier rejeu de la session est rappelé sur la pierre, rien n'est enregistré). Démo et jeu complet.
