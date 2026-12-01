# Steam Deck Vérifié — critères et état d'Arborescence

Préparé le 30/11/2026 (lot D du jalon Vitrine). Les critères sont ceux de la documentation Steamworks « Steam Deck Compatibility » ; à relire dans Steamworks avant de remplir le questionnaire, Valve les ajuste.

## Les quatre catégories et où on en est

| Critère Valve | État | Preuve / action |
|---|---|---|
| **Entrée** : tout le jeu se joue à la manette, sans souris ni clavier | Fait | jalon 11 B ; arbre, menus, builds à la manette (`tree_pad.gd`) ; scénarios visuels manette |
| Glyphes de la manette affichés (pas de touches clavier) | Fait | `pad_glyphs.gd` : Xbox, PlayStation, Deck |
| Configuration Steam Input par défaut jouable | **À faire dans Steamworks** | choisir le modèle « Gamepad » (Steam Input › Configuration par défaut), l'enregistrer comme officielle |
| Clavier virtuel pour la saisie de texte | Fait | `steam_bridge.gd` : clavier plein écran (« Renommer » un build) et clavier flottant sous la recherche de l'arbre |
| **Affichage** : bonne résolution à 1280×800 | Fait | fenêtre en `expand`, scénarios visuels à 1280×800 FR/EN, aucun débordement (PR #184) |
| Texte lisible (≈ 12 px réels à 1280×800) | Fait | audit `UiAudit.check_size` (`UiTheme.MIN_TEXT_PX`), texte ×1,15 par défaut sur le Deck |
| Plein écran par défaut sur le Deck | **Corrigé dans ce lot** | `settings.gd` : plein écran à la première ouverture sur le Deck ; un choix enregistré l'emporte (test `steam_test`) |
| **Fluidité** : pas de lanceur, pas d'avertissement de compatibilité, pas de connexion tierce | Fait | exécutable direct, aucune connexion, aucun lanceur |
| Performance par défaut correcte | **À mesurer sur un vrai Deck** | banc 1280×800 en CI (44 ms conteneur ≈ 26 ms sur la CI) ; jamais mesuré sur un Deck : c'est le point faible, voir « Mesure » |
| Veille / reprise | À vérifier sur un Deck | le jeu se met en pause à la perte du focus (`main.gd`, `NOTIFICATION_APPLICATION_FOCUS_OUT`) ; vérifier le son et la manette au réveil |
| **Prise en charge du système** : Windows via Proton (ou Linux natif) | Fait en principe | builds Windows et Linux en CI ; GodotSteam 4.24 posé dans les deux ; tester les deux |
| Sauvegardes sur Steam Cloud | Fait | `partie.json` et `settings.cfg` envoyés par l'API |
| Langue | Fait | français et anglais à 100 %, langue du système au premier lancement |

## Corrections mineures de ce lot
- Plein écran par défaut sur le Deck (seule correction de code ; pas de changement graphique, donc pas de références visuelles à régénérer).
- Rien d'autre à corriger côté texte ou manette : la repasse 1280×800 du jalon 13 (PR #184) est toujours valable.

## Mesure sur un vrai Deck (à faire par Antoine ou un testeur, ~30 min)
1. Installer le build sur le Deck (mode bureau, dépôt Steam ou copie du dossier Linux).
2. Lancer en mode jeu, régler « Afficher les performances » de Steam sur le niveau 4 (compteur d'images, temps de trame).
3. Relever : titre, premier combat dans la Ronce, 10 ennemis à l'écran, combat contre la Mère-Ronce, la finale (le pire cas connu : le siège des Cœurs et la finale).
4. Objectif : 60 images/s tenues en jeu courant, creux acceptable jusqu'à 40 pendant les boss. Si le jeu est en dessous, le plan de repli est le réglage « effets » et la limite de 30 images/s verrouillée côté Steam (option du Deck, pas du jeu).
5. Noter les chiffres dans la PR ou le fil, et les écarts près de 100 % de budget à l'équipe (règle : équilibrage et perf notés, pas corrigés au fil de l'eau).

## Questionnaire Steamworks (une fois la mesure faite)
Steamworks › Application › Steam Deck › « Compatibility ». Réponses prévues : manette complète = oui ; glyphes du Deck = oui ; texte lisible par défaut = oui ; clavier virtuel = oui ; lanceur = non ; Proton/Linux = oui. Demander ensuite la revue Valve (délai : quelques semaines, prévoir avant le Next Fest de juin).

## Ce qu'il reste hors de notre portée
- La note « Vérifié » vient de Valve après leur propre test ; on peut seulement réduire le risque.
- Le Deck n'est pas disponible dans le conteneur : toute la chaîne ci-dessus repose sur la simulation (`SteamDeck=1`, 1280×800).
