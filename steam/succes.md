# Succès Steam (jalon 12 D, jalon 14 S, jalon 15 S, points forts P4)

Vingt-trois succès : un par boss, deux pour le New Game+, sept pour les vraies formes de la descente, un pour la descente finie et six « Sans fausse note », un par gardien de surface rejoué parfaitement. Un succès de boss est débloqué à la mort du boss (et rattrapé au chargement d'une sauvegarde où il est déjà vaincu).
À créer sur Steamworks › Statistiques et succès › Succès, avec ces **identifiants exacts** (API Name).
Textes anglais alignés sur le glossaire validé par Antoine (`godot/locale/glossaire.md`, 25/11).
`CYCLE_2` et `CYCLE_3` se débloquent à la mort de la Flétrissure pendant le cycle 2 (ou 3) ; finir le cycle 3 donne
aussi `CYCLE_2`, et les cycles suivants n'ont pas de succès de plus. Rattrapés au chargement d'une sauvegarde
de ce cycle dont la Flétrissure est déjà vaincue.
`NOTE_*` (« Sans fausse note ») se débloque à la fin d'un rejeu gagné à la pierre de rejeu du gardien avec les cinq pétales (`scripts/replay_score.gd` : victoire, assez de gestes en mesure à la minute, la plupart des esquives sur le temps, peu de coups reçus, aucun coup reçu ; réglages `data/difficulty.json › rejeu_mesure`). Rattrapé au chargement d'après le drapeau du meilleur rejeu (`rejeu_petales_<région>`, gardé d'un cycle à l'autre). Pas dans la démo.
`FORME_*` se débloque à la mort de la vraie forme du gardien (`Etages.guardian_defeated`), `DESCENTE` à la vraie fin au fond (`Etages.FOND_WON`) ; tous rattrapés au chargement d'une sauvegarde où le drapeau est posé.
Seul `BOSS_RONCE` existe dans la démo (ni New Game+, ni descente, ni « Sans fausse note » : ni `CYCLE_*`, ni `FORME_*`, ni `DESCENTE`, ni `NOTE_*`) (la démo a son propre App ID et donc ses propres succès).

| API Name | Nom (FR) | Description (FR) | Name (EN) | Description (EN) | Caché |
| --- | --- | --- | --- | --- | --- |
| `BOSS_RONCE` | La ronce apaisée | Vaincre la Mère-Ronce. | The Bramble Soothed | Defeat the Bramble Mother. | non |
| `BOSS_SPORE` | Le marais respire | Vaincre l'Amanite-Mère. | The Marsh Breathes | Defeat the Amanita Mother. | non |
| `BOSS_VENT` | Les cendres retombent | Vaincre le Harfang de cendre. | The Ashes Settle | Defeat the Ash Owl. | non |
| `BOSS_SEVE` | La sève remonte | Vaincre le Saule exsangue. | The Sap Rises | Defeat the Bloodless Willow. | non |
| `BOSS_AUBE` | Le verre se brise | Vaincre la Phalène de verre. | The Glass Breaks | Defeat the Glass Moth. | non |
| `BOSS_RACINE` | La pierre s'éveille | Vaincre l'Ancien pétrifié. | The Stone Awakens | Defeat the Petrified Elder. | non |
| `BOSS_FINALE` | Le monde refleurit | Vaincre la Flétrissure sous la graine. | The World Blooms Again | Defeat the Blight beneath the seed. | oui (révèle la fin) |
| `CYCLE_2` | L'aventure recommence | Vaincre la Flétrissure au deuxième cycle. | The Adventure Begins Anew | Defeat the Blight in the second cycle. | non |
| `CYCLE_3` | Le cycle se referme | Vaincre la Flétrissure au troisième cycle. | The Cycle Closes | Defeat the Blight in the third cycle. | non |
| `FORME_MYCELIUM` | Le fil se rompt | Vaincre le Mycélium dans l'humus. | The Thread Snaps | Defeat the Mycelium in the humus. | non |
| `FORME_NYMPHE` | La coque éclate | Vaincre la Nymphe dans l'humus. | The Shell Bursts | Defeat the Nymph in the humus. | non |
| `FORME_RHIZOME` | La ronce lâche prise | Vaincre le Rhizome dans les galeries. | The Bramble Lets Go | Defeat the Rhizome in the galleries. | non |
| `FORME_HARFANG` | Le terrier se tait | Vaincre le Harfang terré dans les galeries. | The Burrow Falls Silent | Defeat the Burrowed Harfang in the galleries. | non |
| `FORME_BUVEUR` | La nappe se retire | Vaincre le Buveur de nappe. | The Water Table Recedes | Defeat the Water-Table Drinker. | non |
| `FORME_SOCLE` | La roche se rendort | Vaincre le Socle. | The Bedrock Sleeps Again | Defeat the Bedrock. | non |
| `FORME_RACINE` | Le pivot cède | Vaincre la Racine de la Flétrissure, tout au fond. | The Taproot Gives Way | Defeat the Root of the Blight at the very bottom. | oui (révèle le fond) |
| `DESCENTE` | Jusqu'au fond | Finir la descente et voir la vraie fin. | To the Very Bottom | Finish the descent and see the true ending. | oui (révèle la fin) |
| `NOTE_RONCE` | Sans fausse note : la Mère-Ronce | Rejouer la Mère-Ronce à sa pierre de rejeu et graver les cinq pétales. | Pitch Perfect: Bramble Mother | Replay the Bramble Mother at its replay stone and earn all five petals. | non |
| `NOTE_SPORE` | Sans fausse note : l'Amanite-Mère | Rejouer l'Amanite-Mère à sa pierre de rejeu et graver les cinq pétales. | Pitch Perfect: Amanita Mother | Replay the Amanita Mother at its replay stone and earn all five petals. | non |
| `NOTE_VENT` | Sans fausse note : le Harfang de cendre | Rejouer le Harfang de cendre à sa pierre de rejeu et graver les cinq pétales. | Pitch Perfect: Ash Owl | Replay the Ash Owl at its replay stone and earn all five petals. | non |
| `NOTE_SEVE` | Sans fausse note : le Saule exsangue | Rejouer le Saule exsangue à sa pierre de rejeu et graver les cinq pétales. | Pitch Perfect: Bloodless Willow | Replay the Bloodless Willow at its replay stone and earn all five petals. | non |
| `NOTE_AUBE` | Sans fausse note : la Phalène de verre | Rejouer la Phalène de verre à sa pierre de rejeu et graver les cinq pétales. | Pitch Perfect: Glass Moth | Replay the Glass Moth at its replay stone and earn all five petals. | non |
| `NOTE_RACINE` | Sans fausse note : l'Ancien pétrifié | Rejouer l'Ancien pétrifié à sa pierre de rejeu et graver les cinq pétales. | Pitch Perfect: Petrified Elder | Replay the Petrified Elder at its replay stone and earn all five petals. | non |

Icônes : 64×64 px, `steam/art/fr/succes/<API Name>.png` (débloqué) et `<API Name>_gris.png` (verrouillé), le boss dans une médaille d'or ; refaites par `tools/steam-art.sh` (tâche H).

Icônes de `CYCLE_2` et `CYCLE_3` : la Flétrissure endormie sous la graine dans le monde fané de ce cycle
(vitrine `--shots=succes_cycle -- --cycle=N`), dans la même médaille d'or, avec un cartouche d'or « II » ou « III »
(sans texte à traduire, identiques en FR et EN).

Icônes des `NOTE_*` : le portrait du boss de `BOSS_*`, dans la même médaille d'or, avec un cartouche d'or portant les cinq pétales de la pierre de rejeu (sans texte à traduire).

Icônes des `FORME_*` : le portrait de la vraie forme sur le sol de son arène d'étage (vitrine `--shots=succes_formes`), dans la même médaille d'or ; `DESCENTE` : le portrait du fond (la Racine de la Flétrissure) avec un cartouche d'or « IV » (sans texte à traduire).
