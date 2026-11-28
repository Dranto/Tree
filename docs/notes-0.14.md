# Arborescence 0.14.0 — New Game+

Le jeu complet gagne un **New Game+ par cycles** : une fois la Flétrissure vaincue, l'aventure
recommence dans un monde fané, plus dur, avec des boss exaltés et des greffes neuves. La démo ne
change pas (Ronce seule, pas de New Game+). Builds Windows et Linux, avec Steam (App ID de test 480).

## Ce qui a changé depuis 0.13.0

### Le New Game+ (jeu complet seulement)
- **Entrée par le fruit** : après le générique, un fruit pousse sur la graine ; le tenir 1 s lance
  le cycle suivant, sans écran ni texte. Le menu titre affiche « niveau N · cycle C ».
- **Ce qui se garde** : niveau, arbre, builds, greffes, couronne et carte. Cœurs, boss, sanctuaires,
  purification et objectifs repartent à zéro (les points des boss et des Cœurs sont redonnés).
- **Monde fané** : une vague de flétrissure part du héros et ternit tout le décor à la teinte du cycle
  (plus sombre et plus cendrée au cycle 3) ; l'oasis de la graine reste verte.
- **Monstres** : menace plus haute dès le départ, Flétris des autres régions mêlés à chaque région,
  élites plus fréquents, et trois affixes nouveaux : voile (saut annoncé), siphon (cercle qui soigne),
  rémanent (souffle à la mort).
- **Boss exaltés** : chaque boss a une **phase 4** et une attaque nouvelle, calée sur sa musique
  (étreinte de la Mère-Ronce, anneaux de l'Amanite-Mère, passage rasant du Harfang, liane et siphon
  du Saule, balayage de la Phalène, foulée de l'Ancien, reflux de la Flétrissure). Au cycle 3, cette
  attaque arrive dès la phase 3. Leur vie suit le niveau du héros.
- **Greffes de cycle** : 8 greffes nouvelles (6 dès le cycle 2, 2 au cycle 3), données par les
  sanctuaires et les boss quand la greffe prévue est déjà possédée. Couronne : +1 emplacement par
  cycle (jusqu'à 20).
- **Steam** : succès `CYCLE_2` et `CYCLE_3` (Flétrissure vaincue au cycle 2 / 3), avec leurs icônes.
- Cycles illimités ; le contenu nouveau s'arrête au cycle 3, la difficulté monte encore un peu ensuite.

### Son
- Musiques de boss d'Antoine : Mère-Ronce (intro qui monte à l'approche, drop au combat) et
  Amanite-Mère.
- Tous les sons du jeu transposés dans la gamme de la zone (plus de dissonance avec la musique) ;
  l'ambiance se tait pendant les combats de boss.

### Performances et fiabilité
- Finale allégée (textures cuites rognées), bord du monde préparé hors du fil principal au siège des Cœurs.
- Sauvegarde v9 (cycle en cours) ; migration des sauvegardes v1 à v9 vérifiée.
- Quelques erreurs « Invalid polygon data » évitées dans les effets de compétences.

### Aussi dans ce build (premiers retours du testeur, jalon 14.5)
- Sons d'attaque moins lassants (limites par son, notes qui suivent l'accord).
- Héros visible derrière les boss (silhouette d'encre).
- Volume et fenêtre agrandie, molette sur les panneaux, barres de siège qui ne se chevauchent plus.
- Mots-clés colorés dans la fiche de greffe.

Ces changements sont arrivés après le passage du robot et des bancs ci-dessous (vérifiés par la CI seulement).

## Points connus (à surveiller, pas des bugs)

- **Équilibrage reporté à la fin** : au cycle 2, le héros gardé (niveau 40 et plus) écrase les monstres ;
  le robot y finit sans mourir. La vie des boss suit le niveau, mais leurs dégâts ne sont pas encore revus.
  L'Ancien exalté reste court (ses mécaniques le limitent plus que sa vie).
- Siège des Cœurs encore ~+19 % de temps de frame par rapport à avant la refonte (choix d'Antoine : on garde).
- Test `boss@racine_cycle2` : rouge une fois dans la CI (« le boss est toujours debout »), vert au second passage et en local.
- Les sons propres au New Game+ (vague de flétrissure, annonce de l'Exaltation) sont des points
  d'accroche : ils reprennent des sons existants en attendant la passe d'Antoine.

## Robot d'aventure sur ce build

Robot d'aventure lancé sur ce build le 28/11 (graine 1). Cycle 2 : depuis une partie de fin de cycle 1
(fixtures du robot, niveau 42 et 41), fruit cueilli, aventure entière rejouée.

| Passage | Résultat | Morts | Temps de jeu |
|---|---|---|---|
| Cycle 1, variante 1 (Venin-sang → Ancrage) | vert, finale vaincue | 12 | 2602 s |
| Cycle 1, variante 2 (Fouet → Pieux) | vert, finale vaincue | 27 (16 au siège d'Aube) | 3052 s |
| Cycle 2, variante 1 | vert, finale vaincue, 7 boss vus en phase 4 | 0 | 1858 s |
| Cycle 2, variante 2 | vert, finale vaincue, 7 boss vus en phase 4 | 0 | 1573 s |
| Démo, Épines | vert, Mère-Ronce et sceau de la graine | 14 | 1058 s |

Au cycle 2, les boss exaltés tiennent de 70 à 200 s (vie liée au niveau), l'Ancien 88 à 94 s.
En 0.13.0, la variante 2 du cycle 1 mourait 16 fois : la hausse vient du siège du Cœur d'Aube (écart d'équilibrage connu).

## Bancs contre 0.13.0

Bancs en paires (4 mesures alternées, même machine) contre 0.13.0 (c4092f4), temps moyen par image :

| Banc | 0.13.0 | 0.14.0 | Écart |
|---|---|---|---|
| Mère-Ronce (boss) | 24,7 à 28,3 ms | 28,1 à 31,3 ms | **+10 à +14 %** |
| Finale | 37,4 ms | 35,4 ms | −5 % |
| Siège du Cœur | 49,3 ms | 44,9 ms | −9 % |
| Zones (120 Flétris) | 36,7 ms | 37,3 ms | +2 % |
| Six régions | 36,8 ms | 35,2 ms | −4 % |

La Mère-Ronce est le seul écart au-delà de +10 % (scripts et rendu, ~+1 ms chacun) : son combat suit
maintenant ronce.wav et lance plus d'attaques sur les percussions. Non bloquant ; à regarder si le combat saccade.
