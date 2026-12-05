# Rejouer un boss (jalon Vitrine, lot R)

Format des données du jeu (`godot/data/`), section de [godot/data/README.md](../../godot/data/README.md).

Une fois la Mère-Ronce vaincue, la pierre de rejeu posée près du sanctuaire voisin de l'arène la relance (se tenir dans son cercle 1,6 s). Le héros est posé dans l'arène et le combat est celui de la première fois (même morceau, phases du cycle courant). `Game.replay` est vrai pendant ce combat et rien ne reste : pas de drapeau, de point d'arbre, de greffe, de succès Steam ni d'héritage ; pas de sève (`Game.add_xp` ignoré, pas d'orbes), pas de compteur de morts ni de Souffle ; tomber ramène à la pierre avec toute la vie, sans sève lâchée ; pas de sauvegarde automatique pendant le rejeu. Pas de classement : la durée s'affiche sous la barre du boss et à la fin (le dernier rejeu de la session est rappelé sur la pierre, rien n'est enregistré). Démo et jeu complet.
