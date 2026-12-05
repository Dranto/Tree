# Frontières hybrides

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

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
