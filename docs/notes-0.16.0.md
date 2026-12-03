# Arborescence 0.16.0 — Le puits

Build de develop après 0.15.0 : la descente sous les racines (jalon 15, presque complète), les premiers
petits secrets des régions, l'onglet Héros et une grosse passe graphique. Builds Windows et Linux, jeu
complet et démo (Ronce seule, sans descente), avec Steam (App ID de test 480). Sauvegardes de 0.15.0
reprises (format 10).

## La descente (jalon 15)
- **Le puits** : la Flétrissure vaincue ne lance plus le générique. Le héros remonte, le sol s'ouvre sous
  la graine. Se tenir une seconde dans le puits fait descendre ; la lumière au centre d'un étage remonte,
  la faille au nord descend quand l'étage est fait. Aucun menu, un fondu à l'encre.
- **Étage I, l'humus**, loi de la nuit : noir presque total, champignons qui éclairent, Flétris dont on ne
  voit que les yeux. Gardiens : **le Mycélium** (l'arène est son corps) et **la Nymphe** (ses ailes
  reflètent le héros).
- **Étage II, les galeries**, loi des murs : portes et haies de racines qui se ferment en mesure.
  Gardiens : **le Rhizome** (plonge et ressort par un autre trou) et **le Harfang terré**. Épreuve de la
  **Greffe tenue** (vagues par les portes).
- **Étage III, la nappe**, loi de la marée : l'eau monte et descend sur la musique, le héros y marche
  ralenti. Gardiens : **le Buveur de nappe** et **le Socle**. Épreuve de la **Remontée de sève** (porter
  une goutte d'île en île sans la mouiller).
- **Le fond : la Racine de la Flétrissure**, boss final, dont les phases empruntent les lois des trois
  étages ; la vraie fin et le fruit du cycle suivant sont là.
- Ennemis d'étage, musiques d'ambiance des étages (provisoires), héritages des vraies formes (un nœud clé
  chacune), 13 greffes d'étage et la couronne.
- Pas encore là : l'épreuve de la Larve aveugle (étage I, PR #295).

## Petits secrets
- Socle des trouvailles : chaque secret donne une greffe et un point d'arbre, une fois.
- **Vallée des sources** : le ruisseau à remonter, la bouture du Saule (elle grandit d'un cycle à l'autre).
- **Marais** : le rond de champignons qui chante (rejouer sa phrase), la sporée fuyante.
- **Falaises de verre** : le rayon dévié par trois cristaux, le reflet (un duel contre soi-même).
- Pas encore là : roncier, hauts plateaux et forêt pétrifiée (PR ouvertes), carte des lieux restants (#310).

## Arbre de vie
- **Onglet « Héros »** : le héros tel qu'il est et tel qu'il serait avec le nœud survolé, palier par palier.
- **Planche botanique** : bois gravé, feuillage, bourgeons et sceaux, houppiers par région, ombres et sève
  dans le fil du bois ; fond des régions adouci de près.
- L'infobulle ne passe plus sous le panneau de droite.

## Image et son
- **Impact frames** : trait d'encre sur les critiques ; pour les phases et la mort des boss, concentration
  puis explosion pile sur le drop de la musique.
- Compétences à l'encre et au pigment, rayon d'aube, liane et nuage retouchés ; sol flétri gravé ; HUD
  Herbier (vie en tige, recharge au pinceau) ; branches floues aux coins de l'écran ; trait vivant du héros
  et des boss.
- **L'Ancien pétrifié** se bat sur ton morceau (racine.wav).

## Retours du 2e testeur
- Nuage de spores lisible (au sol), projectiles des boss devant les compétences, verrou de phase.
- Boss plus solides quand l'arbre est très avancé (au-delà de 12 points) ; menace des monstres plafonnée
  à 12 points.
- Points perdus affichés sur l'écran de mort.
- **Touche de la carte** montrée dès le début de l'aventure.

## Performances
- Niveau de détail des Flétris selon leur nombre (≈ −9 % sur le banc de fin de partie), pas de jeu
  allégé, nappe plus légère.

Équilibrage non retouché (reporté à la fin) ; valeurs de la descente provisoires.
