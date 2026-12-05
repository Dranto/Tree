# Les effets

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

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
