# Tests filmés et Steam Playtest

Préparé le 30/11/2026 (lot D du jalon Vitrine, pistes P7 et P18). Objectif : voir de vrais joueurs découvrir la démo, sans guide, pour trouver où ils décrochent, et récupérer des moments filmés pour la page et la bande-annonce.

## 1. Protocole de test filmé (3 testeurs, ~1 h chacun)

**Qui** : trois personnes qui n'ont jamais vu le jeu, au moins une qui joue peu aux action-RPG, une qui joue aux jeux de boss (Hades, Death's Door). Pas de proches qui connaissent le projet.

**Quoi** : la démo (Ronce seule), build à jour, première partie, sauvegarde vierge, langue au choix du testeur.

**Comment** :
1. Enregistrer l'écran et la voix (OBS ou l'enregistreur de Steam, 1080p, 30 images/s) ; ajouter la webcam si le testeur accepte. Le consentement est écrit (message ou formulaire) : usage interne, extraits publics seulement avec accord explicite.
2. Consigne unique lue à l'identique : « Joue comme tu le ferais chez toi. Pense à voix haute. Je ne répondrai pas aux questions pendant que tu joues ; arrête quand tu veux. »
3. Ne rien expliquer. Noter l'heure de chaque blocage ; n'intervenir qu'après 3 minutes sans progrès, avec un indice minimal.
4. Durée : 45 minutes de jeu ou la mort/victoire de la Mère-Ronce, au premier des deux.
5. Entretien de 10 minutes après la partie (questions plus bas), toujours enregistré.

**Ce qu'on regarde** (grille à remplir par testeur) :
- Temps jusqu'à la première attaque réussie, jusqu'au premier Cœur, jusqu'au gardien.
- A-t-il compris sans aide : l'attaque automatique, la sève, l'ouverture de l'arbre (Tab), les greffes, la barre de compétences ?
- A-t-il remarqué le rythme de la musique pendant le boss ?
- Moments de confusion, de plaisir (sourire, exclamation), d'ennui, d'abandon.
- Morts : où, combien, ont-ils compris pourquoi ?
- Ressenti du Deck/manette si le test se fait à la manette.

**Questions d'entretien** : Décris le jeu à un ami en une phrase. Qu'est-ce qui t'a le plus marqué ? Qu'est-ce qui t'a agacé ? Aurais-tu ajouté à ta liste de souhaits ? Pourquoi ? À quel jeu le compares-tu ? Que n'as-tu pas compris ?

**Livrables** : un dossier par testeur (vidéo, grille, notes) ; une page de synthèse de 1 page (top 5 des blocages, top 3 des moments forts, décisions proposées) ; 3 à 5 extraits courts avec accord pour la page Steam.

**Règle** : ne corriger qu'après avoir vu au moins 2 testeurs buter au même endroit.

## 2. Mise en place d'un Steam Playtest

À faire dans Steamworks par Antoine (compte éditeur) ; Claude ne peut pas le faire à sa place. Les libellés exacts sont à vérifier dans Steamworks, ils changent.

1. **Prérequis** : page de magasin du jeu créée (statut « Bientôt disponible » ou en brouillon valide), build envoyé sur une branche (voir `mise-en-place.md`, dépôts).
2. **Créer le Playtest** : Steamworks › application du jeu (ou de la démo) › « Create Playtest » (section Steam Playtest de la page d'administration). Steam crée une application « Playtest » liée, avec sa propre page et son propre paquet.
3. **Contenu** : y envoyer le même build que la démo (ou le jeu complet plus tard) via SteamPipe, branche « default » de l'app Playtest.
4. **Accès** : les joueurs demandent l'accès depuis la page ; vous les acceptez par lots, ou par lien secret (« Keys ») pour les trois testeurs filmés. Choisir l'accès par clés pour cette étape : on garde le contrôle.
5. **Retours** : activer le forum de discussion du Playtest ; ajouter un lien vers un formulaire (la grille ci-dessus, simplifiée) dans le message de bienvenue.
6. **Limites** : garder à 50 à 200 joueurs pour commencer ; le Playtest n'a aucun effet sur la liste de souhaits de la page du jeu (c'est une autre application), donc rappeler d'ajouter le jeu à la liste de souhaits dans le message de bienvenue.
7. **Succès et Cloud** : désactivés ou propres à l'app Playtest ; ne pas s'inquiéter de leur état.
8. **Clôture** : à la fin, fermer l'accès, exporter les retours, supprimer l'app Playtest si elle ne sert plus.

## 3. Calendrier proposé (à valider par Antoine)
- Semaine 1 : build 0.15.0 (lot K), 3 testeurs filmés à distance (partage d'écran) ou en personne.
- Semaine 2 : synthèse, 3 corrections majeures, deuxième tour si possible.
- Après le Next Fest de juin 2027 : Playtest public de 100 joueurs sur le jeu complet.

## 4. Ce qu'il manque pour démarrer
- Au moins 3 testeurs identifiés (Antoine).
- Un outil d'enregistrement choisi (OBS conseillé).
- Un build de la démo à jour (lot K) et, côté Steam, l'App ID réel (`data/steam.json`).
