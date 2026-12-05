# Nœuds originaux des parties générées

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

Entre les grappes, l'arbre est généré. Pour que chaque niveau apporte un choix, un petit nœud généré qui touche déjà un petit nœud (généré ou de grappe) devient un nœud qui change le jeu : sur un chemin depuis la graine, on ne croise jamais plus de deux petits nœuds d'affilée (deux seulement dans une grappe écrite à la main). Les nœuds promus gardent leur identifiant, leur place et la statistique de leur petit nœud ; la forme de l'arbre ne change pas. Trois champs de `branches/<id>.json` les décrivent :

| Champ | Rôle |
| --- | --- |
| `small_more` | Statistiques de plus pour les petits nœuds générés (ils prennent tour à tour celles de `small` puis de `small_more`). Les notables générés ne portent que `small`. |
| `mutations` | Mutations générées, au format des choix d'une grappe (`mutates`, `name`, `choices` avec `id` et `name`). Chacune est posée sur un nœud promu, environ deux anneaux après la compétence qu'elle vise, de préférence en bout de chemin, et seulement si fermer toutes ces mutations ne coupe aucun nœud de la graine (une mutation reste fermée tant que sa compétence manque). |
| `originals` | Les autres nœuds promus prennent ces originaux à tour de rôle, du plus proche de la graine au plus lointain : `names` (un nom par passage, à tour de rôle), `type` (`notable` par défaut, ou `attack`), `effects`. Un original change la façon de jouer : condition, évènement, attaque de base ; pas un simple pourcentage. Ses valeurs ne suivent pas la progression par anneau. |

Le test `tests/tree_originals_test.gd` vérifie la part des petits nœuds (37 % au plus), les deux nœuds d'affilée, les mutations qui ne coupent rien, chaque original posé au moins une fois et la variété des petits nœuds. Une ancienne sauvegarde qui avait appris un petit nœud devenu mutation, sans la compétence, récupère son point (`Game.restore_allocation`).
