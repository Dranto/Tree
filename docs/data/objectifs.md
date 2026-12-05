# Objectifs

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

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
