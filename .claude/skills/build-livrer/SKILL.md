---
name: build-livrer
description: Livrer à Antoine un build Windows d'Arborescence à tester (version, workflow Builds, artefact, fiche de test dans le dossier du projet). Tâche simple : Haiku ou Sonnet suffit.
---
# Livrer un build à tester

1. **Version** : `config/version` dans `godot/project.godot` (ex. 0.16.0). Un bump se fait dans
   sa propre PR vers develop, avec les notes de version (anciennes dans `docs/archives/`).
2. **Lancer le build** : le workflow « Builds » tourne sur chaque push de `develop`, à la main
   (`gh api -X POST repos/Dranto/Tree/actions/workflows/build.yml/dispatches -f ref=<branche>`), ou
   sur une PR portant l'étiquette `build`. Deux jobs (jeu, démo), Windows puis Linux, ≈ 3 min.
3. **Ne pas télécharger l'artefact** : le stockage des artefacts est bloqué depuis les sessions
   cloud, et Antoine le télécharge lui-même. Lui donner le lien du run
   (`https://github.com/Dranto/Tree/actions/runs/<id>`) et le nom de l'artefact
   (`arborescence-windows`, `arborescence-windows-demo`).
4. **Fiche de test** : `/mnt/project-files/builds/<version>/test-<version>-windows.md` (ce qui a
   changé, quoi tester, en 10 à 20 lignes) et `notes-<version>.md` ; l'attacher au message.
5. Noter le build dans la mémoire (note `build-<version>`, une ligne dans « En cours »).
