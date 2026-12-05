# Grappes écrites à la main

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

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
