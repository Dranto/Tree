# Démo

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

La démo Steam tourne quand l'export a la fonctionnalité `demo` (presets « démo » de `export_presets.cfg`), ou avec `-- --demo` (tests, robots). Le code la lit par `Game.is_demo()` (ou `Demo.active()` dans un script lancé par `-s`). `demo.json` :

- `regions` : régions ouvertes (`["ronce"]` : la région de Ronce entière, ses trois Cœurs et la Mère-Ronce, sans limite de temps). Les autres restent dans le monde, mais une ronce épaisse (`scripts/demo_wall.gd`) les ferme : le long des bords des secteurs ouverts et autour de l'oasis de la graine. Personne ne la franchit (héros, Flétris, apparitions) ; la carte voile les régions fermées et n'y montre ni Cœurs, ni arène, ni lieux.
- `hearts_needed` : Cœurs à purifier pour ouvrir l'arène de la Mère-Ronce (2 sur 3, jalon Vitrine V5, « à régler » avec l'équilibrage ; 0 ou absent = tous). Le jeu complet garde les trois ; en démo le Cœur resté debout est purifié d'office avec le drapeau de la région, la carte et les objectifs comptent « 2 / 2 ».
- `wall` : `reach` (profondeur de la haie côté fermé, px), `margin` (place entre la haie et le héros), `seal_reach` (distance du sceau à laquelle la fin de démo se lit).

Arbre : il reste entier. Ne s'apprennent pas en démo, et sont cerclés d'une ronce (infobulle : « Dans le jeu complet. ») : les nœuds flétris qu'une région fermée libère (`requires_flag` d'une autre région) et les nœuds des frontières hybrides entre deux branches fermées. Un nœud déjà appris (partie du jeu complet reprise dans la démo) le reste.

Objectifs : seulement ceux des régions ouvertes et les communs ; un objectif `"demo_only": true` n'existe qu'en démo (`demo_sceau` : après la Mère-Ronce, la veine mène au sceau de la graine, `needs_flag` `ronce_boss_vaincu`, accompli par le drapeau `demo_sceau_vu`).

Fin de démo : sans écran ni pause. La reverdie de Ronce se joue comme dans le jeu complet, la boucle continue ; la brèche au pied de la graine reste scellée par un nœud de ronces sous lequel une lumière de sève bat (les baies de la haie aussi), et une seule ligne s'écrit dans l'herbe quand on s'en approche.

Sauvegarde : même fichier, même format. Le jeu complet reprend une partie de la démo sans perte ; la démo reprend une partie du jeu complet (le héros resté derrière la ronce repart de la graine). Test : `tests/demo_test.gd` ; robot : `tools/aventure.sh --demo` ; captures : scénario visuel `demo` (1280x720 et 1280x800).
