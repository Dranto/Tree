@echo off
rem Banc de performance sur une vraie machine (Windows) : a poser dans le dossier du build, a cote de
rem Arborescence.exe, avec fin_de_partie_41.json (godot/tests/fixtures/bench/). Resultats dans
rem banc-resultats.txt, a cote de ce fichier. Environ 5 minutes ; ne pas toucher a la fenetre.
rem Voir docs/performances.md, section "Mesure sur une vraie machine".
cd /d "%~dp0"
set OUT=%~dp0banc-resultats.txt
echo Banc 1/4 : debut de partie, 120 Fletris
Arborescence.exe -- --benchmark --bench-time=30 "--bench-out=%OUT%"
echo Banc 2/4 : fin de partie (niveau 41)
Arborescence.exe -- --benchmark --bench-time=30 "--bench-save=%~dp0fin_de_partie_41.json" "--bench-out=%OUT%"
echo Banc 3/4 : combat de la Mere-Ronce
Arborescence.exe -- --benchmark --bench-scene=boss --region=ronce --bench-time=30 "--bench-out=%OUT%"
echo Banc 4/4 : siege du Coeur
Arborescence.exe -- --benchmark --bench-scene=coeur "--bench-out=%OUT%"
echo Fini : %OUT%
pause
