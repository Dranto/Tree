## Test de la sauvegarde : aller-retour complet et tolérance aux changements de l'arbre.
## Lancer : tools/godot.sh --headless -s res://tests/save_test.gd -- --new-game
extends SceneTree

const PATH := "user://tests/partie_test.json"

var failures := 0
var main


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = root.get_node("Game")
	var save = root.get_node("SaveGame")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.autosave_enabled = false
	save.delete_save(PATH)

	print("Aller-retour")
	game.add_xp(400.0)
	var learned := 0
	while game.points > 0 and learned < 6:
		for n in game.tree.nodes:
			if game.can_allocate(n["id"]):
				game.allocate(n["id"])
				learned += 1
				break
	game.flags["rencontre_gardien"] = true
	game.kills = 17
	main.elapsed = 123.5
	main.player.position = Vector2(321, -654)
	main.ground.paint(Vector2(800, 800), 300.0, 0.7)
	main.flora.add_flower(Vector2(10, 20), Color("ff0000"))
	main.flora.finish_pending()   # fleurs d'une vague de vie pas encore écloses : la sauvegarde les fait éclore
	var before := {
		"level": game.level, "xp": game.xp, "points": game.points, "kills": game.kills,
		"uids": game.allocated_uids(), "life": main.ground.export_map(), "flowers": main.flora.flowers.size(),
		"stats": game.stats.duplicate(),
	}
	check(save.save_now(main, PATH), "écriture du fichier")
	check(save.peek(PATH).get("level", 0) == before["level"], "résumé pour le menu (peek)")

	game.reset()
	main.ground.import_map(Image.create(200, 200, false, Image.FORMAT_R8).save_png_to_buffer())
	main.flora.import_flowers([])
	main.elapsed = 0.0
	main.player.position = Vector2.ZERO
	check(save.load_into(main, PATH), "chargement")
	check(game.level == before["level"] and game.points == before["points"] and game.kills == before["kills"], "niveau, points, purifiés")
	check(is_equal_approx(game.xp, before["xp"]), "expérience")
	check(game.allocated_uids() == before["uids"], "nœuds appris (%d)" % before["uids"].size())
	check(_same_stats(game.stats, before["stats"]), "statistiques recalculées")
	check(game.flags.get("rencontre_gardien", false) == true, "drapeaux d'aventure")
	check(main.ground.export_map() == before["life"] and main.ground.total > 100.0, "carte de vie")
	check(main.flora.flowers.size() == before["flowers"], "fleurs")
	check(main.player.position.is_equal_approx(Vector2(321, -654)) and is_equal_approx(main.elapsed, 123.5), "position et temps de jeu")

	print("Arbre qui a changé")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var uids: Array = data["tree"]["allocated"]
	# Un nœud disparu, et un nœud qui n'est plus relié à la graine.
	uids.append("ronce:99:0")
	var far := -1
	for n in game.tree.nodes:
		if n["ring"] == 6 and not game.allocated.has(n["id"]):
			far = n["id"]
			break
	uids.append(game.tree.nodes[far]["uid"])
	var pts: int = data["game"]["points"]
	_write(data)
	check(save.load_into(main, PATH), "chargement malgré des nœuds inconnus")
	check(game.points == pts + 2, "les 2 points des nœuds invalides sont rendus")
	check(game.allocated_uids() == before["uids"], "les nœuds valides sont conservés")

	print("Formats")
	data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data["version"] = 999
	_write(data)
	var level_before: int = game.level
	check(not save.load_into(main, PATH), "une sauvegarde d'une version plus récente est refusée")
	check(game.level == level_before, "l'état du jeu n'est pas touché après un refus")
	check(not save.has_save(PATH), "le fichier refusé est mis de côté")
	_write({"format": "seve-save", "version": 0, "game": {"level": 3}})
	check(save.load_into(main, PATH), "un ancien format incomplet se charge")
	check(game.level == 3 and game.allocated.size() == 1, "valeurs par défaut pour les champs manquants")
	_write({"autre": true})
	check(not save.load_into(main, PATH), "un fichier étranger est refusé")
	# Fichier tronqué (coupure pendant l'écriture) : la copie précédente (.bak) reprend la partie.
	_write({"format": "seve-save", "version": 0, "game": {"level": 7}})
	DirAccess.copy_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(PATH + ".bak"))
	var cut := FileAccess.open(PATH, FileAccess.WRITE)
	cut.store_string("{\"format\": \"seve-save\", \"vers")
	cut.close()
	check(save.load_into(main, PATH) and game.level == 7, "une sauvegarde tronquée reprend depuis sa copie .bak")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".bak"))
	cut = FileAccess.open(PATH, FileAccess.WRITE)
	cut.store_string("{\"format\": \"seve-sa")
	cut.close()
	check(not save.load_into(main, PATH), "sans copie, une sauvegarde tronquée reste refusée")
	# Version 3 -> 4 (plusieurs régions) : la fin de la tranche de Ronce devient la séquence
	# « région purifiée » de Ronce ; la fin de l'aventure reste à voir.
	_write({"format": "seve-save", "version": 3, "game": {"level": 20, "flags": {"ronce_boss_vaincu": true, "fin_ronce_vue": true, "obj_boss": true}}})
	check(save.load_into(main, PATH), "une sauvegarde du format 3 se charge")
	check(game.flags.get("ronce_fin_vue", false) and not game.flags.has("fin_ronce_vue"), "« fin_ronce_vue » devient « ronce_fin_vue »")
	check(not game.flags.has("fin_aventure_vue") and game.flags.get("ronce_boss_vaincu", false), "la fin de l'aventure n'est pas marquée vue, le boss reste vaincu")
	# Version 5 -> 6 (trois Cœurs par région) : un Cœur purifié en version 5 vaut les trois.
	_write({"format": "seve-save", "version": 5, "game": {"level": 18, "flags": {"ronce_coeur_purifie": true, "points_ronce_coeur": true, "obj_coeur": true}}})
	check(save.load_into(main, PATH), "une sauvegarde du format 5 se charge")
	var all3 := true
	for i in 3:
		all3 = all3 and game.flags.get("ronce_coeur%d_purifie" % (i + 1), false)
	check(all3 and game.flags.get("ronce_coeur_purifie", false), "Cœur purifié en version 5 : les trois Cœurs de Ronce le sont")
	check(not game.flags.has("spore_coeur1_purifie"), "les autres régions ne changent pas")
	await process_frame
	await physics_frame
	await physics_frame
	var ok_hearts := true
	for h in main.region_hearts["ronce"]:
		ok_hearts = ok_hearts and h.state == "purifie"
	check(ok_hearts and main.arenas["ronce"].state != "fermee", "les trois Cœurs sont purifiés en jeu, l'arène est ouverte")
	check(game.flags.get("points_ronce_coeur", false), "la récompense déjà donnée n'est pas redonnée")

	# Trois places (F-E) : ancien fichier repris à la place 1, dernière partie jouée, place en cours.
	for n in range(1, 4):
		save.delete_save(save.path_of(n))
	save.delete_save(save.LEGACY_PATH)
	check(save.path_of(2) == "user://saves/partie_2.json" and save.latest_slot() == 0 and not save.any_save(), "trois places, aucune partie au départ")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	var lf := FileAccess.open(save.LEGACY_PATH, FileAccess.WRITE)
	lf.store_string(JSON.stringify({"format": "seve-save", "version": 10, "saved_at": 100, "game": {"level": 9, "cycle": 2}}))
	lf.close()
	check(save.migrate_legacy() and not FileAccess.file_exists(save.LEGACY_PATH) and save.peek(save.path_of(1)).get("level", 0) == 9, "l'ancien partie.json devient la place 1")
	check(not save.migrate_legacy(), "la migration ne rejoue pas")
	var lf2 := FileAccess.open(save.path_of(3), FileAccess.WRITE)
	lf2.store_string(JSON.stringify({"format": "seve-save", "version": 10, "saved_at": 500, "game": {"level": 4}}))
	lf2.close()
	check(save.latest_slot() == 3 and save.slots().size() == 3 and not save.slots()[1].has("level"), "la dernière partie jouée est la place 3, la place 2 est vide")
	save.slot = 3
	check(save.peek().get("level", 0) == 4 and save.has_save(), "sans chemin, les appels lisent la place en cours")
	save.slot = 1
	for n in range(1, 4):
		save.delete_save(save.path_of(n))
	save.delete_save(PATH)
	for f in DirAccess.get_files_at("user://tests"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tests/" + f))
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _same_stats(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if not b.has(k) or not is_equal_approx(float(a[k]), float(b[k])):
			return false
	return true


func _write(d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
