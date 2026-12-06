# Arborescence : guide court pour les sessions Claude

Action-RPG vu de dessus, Godot 4.7, GDScript, tout dessiné par le code (DA « Herbier »). ~140 000 lignes
dans `godot/`. **Économiser le contexte** : ne pas lire le README (50 Ko) ni un gros script en entier.
Chercher d'abord dans l'index, puis ouvrir la partie utile (`grep -n`, puis `sed -n a,bp`).

## Trouver vite

1. `grep -i <mot> docs/index-scripts.md` : une ligne par script (`godot/scripts`, `godot/tests`,
   `godot/tools`, `tools/`), avec `class_name`, `extends`, taille si longue, rôle. Ne pas le lire en entier (133 Ko).
2. La carte ci-dessous pour le sous-système.
3. Seulement ensuite `grep -rn` dans le code. Le README se lit par section (`grep -n '^#' README.md`) ;
   le format des JSON : `godot/data/README.md` (fichiers, index) puis `docs/data/<section>.md`.

Routines (PR, références visuelles, perf en paires, build à livrer, robots longs) : skills du dépôt
dans `.claude/skills/` (`pr-develop`, `refs-visuelles`, `perf-paires`, `build-livrer`, `robot-long`).

| Sujet | Où |
| --- | --- |
| Boucle de jeu, monde, assemblage | `scripts/main.gd` (gros), `player.gd`, `game.gd` (état, drapeaux) |
| Autoloads | `Signalement` (journal, rapport de bug), `Game`, `Cycles` (New Game+), `Etages` (descente), `Murs` (loi de l'étage II), `SaveGame`, `Settings`, `Flow` (menus), `Sfx`, `Music`, `Objectives`, `UiAudit`, `SteamBridge`, `Rumble` (`godot/project.godot`) |
| Arbre de vie | `skill_tree.gd` (forme), `content.gd` + `effects.gd` + `effect_actions.gd` (effets), `tree_ui.gd` (écran, gros), `tree_planner.gd`, `data/tree.json`, `data/branches/`, `data/borders/` |
| Attaque et compétences | `attack.gd` + `data/attack.json`, `skills/<id>.gd` (classe `Skill`), `data/skills.json`, `skill_fx.gd` |
| Ennemis | `enemy.gd`, `enemy_behaviors/<nom>.gd`, `data/enemies.json`, dessin `enemy_art/`, `creature_art/` |
| Régions | `data/regions/<id>.json`, `regions.gd`, `decor_<sorte>.gd`, `region_art/`, `world_art/`, `world_bake/` ; recette « Ajouter une région » du README |
| Boss | `boss_base.gd` (`BossBase`), `boss_<région>.gd`, `boss_finale.gd`, `boss_arena.gd`, `heart.gd`, dessin `boss_art/`, rythme `boss_score.gd` / `boss_sync.gd` / `boss_track.gd` |
| Charte graphique | `art.gd`, `anim.gd`, intention `docs/charte-graphique.md` (toute couleur ou durée vient de là) |
| Son | `sfx.gd`, `music.gd`, `synth.gd`, `music_synth.gd`, `harmony.gd` (gamme de la zone), `data/audio.json`, morceaux faits main `assets/music/hand/` |
| Sauvegarde | `save_game.gd` (versionnée, nœuds par `uid`), `cycles.gd` |
| Descente (jalon 15) | `etages.gd` (autoload `Etages`, `data/etages.json`), `etage_map.gd` (carte d'étage, puits, lois), `etage_foes.gd` (ennemis d'étage), `etage_decor.gd` + `world_art/etage_paint.gd` (décor des chambres), lois `etage_nuit.gd` (« nuit », classe `Nuit`, I), `etage_larve.gd` (épreuve de la Larve, I), `etage_murs.gd` (autoload `Murs`, II) + détails `etage_galeries.gd`, `etage_maree.gd` (« maree », classe `Maree`, III) + décor `etage_nappe.gd`, épreuve `etage_greffe.gd` (Greffe tenue, II), `docs/data/etages.md` ; gardiens : `etage_arene.gd`, `vraie_forme.gd` (`VraieForme`, 5 phases sur la musique), `boss_part.gd`, `boss_<id>.gd` |
| Textes | `locale/*.po`, `tools/i18n.sh` ; aucun texte en dur hors traduction |
| Perf | `docs/performances.md` (40 Ko, lire par section), `tools/bench.sh`, `tools/perf-profile.sh` |
| CI | `docs/ci.md` (banc sur étiquette `perf`, builds sur `build`), `docs/ci-runners.md` (variable `CI_RUNS_ON`), `.github/workflows/`, durées des tests `tools/test-durees.txt` |

## Tester (sans écran, dans le conteneur)

- `tools/godot.sh --headless --import` : erreurs de script (à faire après chaque changement).
- `tools/unit-tests.sh <nom> …` : seulement les tests touchés (`godot/tests/<nom>_test.gd`) ; la suite
  complète tourne en CI.
- `TEST_ONLY=<scénario> tools/visual-tests.sh` ; changement graphique voulu : `--update` (ou
  `tools/refs-from-ci.sh --in-ci`), et livrer les références régénérées avec le changement.
- Robots longs (`tools/aventure.sh`, `tools/zone.sh`, `tools/balance.sh --run`) : en arrière-plan.

## Règles du projet

- Toute PR vise **`develop`**. Fusion par Antoine, ou dès CI verte quand il l'a dit pour le chantier.
- Perfs mesurées **en paires** contre la branche visée ; les bancs à budget fixe sont informatifs.
- Équilibrage reporté à la fin : noter les écarts, ne pas corriger sans demande.
- Pas de cinématique ni d'écran en plus : l'histoire et le tutoriel passent par le monde.
- Tout son dans la gamme de la zone (`harmony.gd`).
- Le jeu exporté rend sur un autre fil (`thread_model.template=2`) : une `Image` donnée à une texture
  (`ImageTexture.update`, `create_from_image`) ne se modifie plus ensuite ; en créer une neuve à chaque envoi.
- Nouveau script : un en-tête `##` d'une phrase, puis `tools/index-scripts.py` (la CI vérifie l'index).
- Notes de version et listes de test anciennes : `docs/archives/`.
