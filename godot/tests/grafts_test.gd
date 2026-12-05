## Test des points et greffes gagnés dans le monde (jalon 4, tâche B) : données des greffes et des
## récompenses, points donnés une seule fois par source, inventaire, tirage des élites, pose et
## retrait dans les emplacements, autels et secret ravivés en jeu, ramassage au sol, Cœur et boss,
## effets des nouvelles greffes (évènements « hurt » et « dash », actions « burst » et
## « status_area »), inventaire de l'écran de l'arbre, sauvegarde aller-retour et migration d'une
## sauvegarde du jalon 3 (version 2).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/grafts_test.gd
## Ne lit ni n'écrit la sauvegarde par défaut.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

const Content = preload("res://scripts/content.gd")
const Effects = preload("res://scripts/effects.gd")
const PATH := "user://tests/greffes_test.json"

var failures := 0
var main
var game


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _steps(n: int) -> void:
	for i in n:
		await physics_frame


func _place(pos: Vector2) -> void:
	main.player.position = pos
	main.player.hp = 1.0e6
	main.player.invuln = 1000.0


func _clear_enemies() -> void:
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()


func _pickups() -> Array:
	return main.orbs_layer.get_children().filter(func(g): return "graft_id" in g and not g.is_queued_for_deletion())


func _run() -> void:
	game = root.get_node("Game")
	var save = root.get_node("SaveGame")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	main.spawn_paused = true
	await _steps(3)
	save.delete_save(PATH)

	print("Données")
	var grafts := Content.grafts()
	check(grafts.size() >= 20 and grafts.size() <= 130 and not grafts.has("greffe_test") and not grafts.has("_doc"), "%d greffes, plus de greffe d'essai" % grafts.size())
	var with_play := 0
	for id in grafts:
		for e in grafts[id]["effects"]:
			if e.has("on") or e.has("skill_mod") or e.has("attack_mod") or e.has("attack_form"):
				with_play += 1
				break
	check(with_play >= 8, "%d greffes changent la façon de jouer (réaction, transformation de compétence ou de l'attaque)" % with_play)
	# Une seule voix (W2) : chaque greffe dit en une phrase d'où elle vient ; l'effet se lit dans ses
	# effets, qui s'affichent tous sans la phrase d'origine.
	var bad_desc: Array = []
	var bad_effect: Array = []
	for id in grafts:
		var desc := str(grafts[id].get("desc", ""))
		if desc == "" or not desc.ends_with(".") or desc.length() > 100 or desc.count(". ") > 0 or desc.count(" : ") > 0:
			bad_desc.append(id)
		for e in grafts[id]["effects"]:
			if not e.get("hidden", false) and Effects.describe(e) == "":
				bad_effect.append(id)
	check(bad_desc.is_empty(), "chaque greffe a une phrase d'origine, une seule, sans deux-points %s" % [bad_desc])
	check(bad_effect.is_empty(), "chaque effet de greffe se lit dans la fiche sans la phrase d'origine %s" % [bad_effect])
	var r := Content.rewards()
	# Les lieux de la région de Ronce seulement (chaque région a les siens).
	r["altars"] = r["altars"].filter(func(a): return a.get("region", "") == "ronce")
	r["secrets"] = r["secrets"].filter(func(a): return a.get("region", "") == "ronce")
	var world_points: int = int(r["boss"]["ronce"]["points"]) + int(r["coeur"]["ronce"]["points"])
	var world_grafts := {r["boss"]["ronce"]["graft"]: true}
	# Les autels et le secret de Ronce (les autres régions ont les leurs, vérifiés dans leurs tests).
	r["altars"] = r["altars"].filter(func(a): return str(a.get("region", "ronce")) == "ronce")
	r["secrets"] = r["secrets"].filter(func(a): return str(a.get("region", "ronce")) == "ronce")
	for a in r["altars"] + r["secrets"]:
		world_points += int(a["points"])
		if a["graft"] != "":
			world_grafts[a["graft"]] = true
	check(r["altars"].size() >= 3 and r["altars"].size() <= 4 and r["secrets"].size() >= 1, "%d autels et %d secret dans la région" % [r["altars"].size(), r["secrets"].size()])
	check(world_points >= 6 and world_grafts.size() >= 4, "la région donne %d points et %d greffes hors niveaux (sans compter les élites)" % [world_points, world_grafts.size()])
	check(int(r["boss"]["ronce"]["points"]) == 2 and int(r["coeur"]["ronce"]["points"]) == 1, "boss : 2 points, Cœur : 1 point")
	var slots := 0
	for n in game.tree.nodes:
		if str(n["type"]) == "graft":
			slots += 1
	check(slots == 0, "plus aucun emplacement de greffe dans l'arbre")
	check(game.crown_max() >= 12 and game.crown_max() <= 20, "la couronne compte %d emplacements en fin d'aventure" % game.crown_max())

	print("Points hors niveau")
	var got: Array = []
	game.points_granted.connect(func(n, src): got.append([n, src]))
	var p0: int = game.points
	check(game.grant_points(1, "quete", "essai"), "un point donné")
	check(not game.grant_points(1, "quete", "essai"), "la même source ne donne qu'une fois")
	check(game.grant_points(1, "quete"), "sans clé, un don n'est pas limité")
	check(game.points == p0 + 2 and got == [[1, "quete"], [1, "quete"]], "signal points_granted (nombre, source)")
	check(int(game.flags.get("points_hors_niveau", 0)) == 2, "total des points hors niveau tenu à jour")

	print("Inventaire")
	var found: Array = []
	game.graft_found.connect(func(id): found.append(id))
	check(game.give_graft("greffe_soeurs") and found == ["greffe_soeurs"], "greffe ajoutée, signal graft_found")
	check(not game.give_graft("greffe_soeurs") and not game.give_graft("inconnue"), "doublon ou greffe inconnue refusés")
	check(game.free_grafts() == ["greffe_soeurs"], "la greffe attend un emplacement")
	var elite: Array = []
	for i in 60:
		var g: String = game.roll_graft("elite")
		if g == "":
			break
		if not ("elite" in grafts[g]["sources"]) or elite.has(g):
			check(false, "tirage d'élite inattendu : « %s »" % g)
		elite.append(g)
		game.give_graft(g)
	check(elite.size() >= 4 and game.roll_graft("elite") == "", "les %d greffes d'élite sortent chacune une fois, puis plus rien" % elite.size())
	for g in elite:
		game.graft_inventory.erase(g)

	print("Couronne")
	check(game.crown_size() == int(Content.crown()["start"]), "nouvelle partie : %d emplacements ouverts" % game.crown_size())
	var slot := 0
	var shots: int = int(game.attack()["mods"].get("ricochet", 0))
	check(not game.place_graft(slot, "greffe_ecorce"), "une greffe non possédée ne se pose pas")
	check(not game.place_graft(game.crown_size(), "greffe_soeurs"), "pas de pose dans un emplacement encore fermé")
	check(game.place_graft(slot, "greffe_soeurs") and int(game.attack()["mods"].get("ricochet", 0)) == shots + 2, "greffe posée dans la couronne : +2 rebonds tout de suite")
	check(game.place_graft(1, "greffe_soeurs") and game.graft_of(slot) == "" and game.graft_of(1) == "greffe_soeurs" and int(game.attack()["mods"].get("ricochet", 0)) == shots + 2, "déplacée d'un emplacement à l'autre : elle agit toujours")
	check(game.unplace_graft("greffe_soeurs") and int(game.attack()["mods"].get("ricochet", 0)) == shots and game.free_grafts() == ["greffe_soeurs"], "retirée : elle revient dans l'inventaire et n'agit plus")
	game.give_graft("greffe_ecorce")
	game.place_graft(slot, "greffe_soeurs")
	check(game.place_graft(slot, "greffe_ecorce") and game.free_grafts() == ["greffe_soeurs"], "une greffe remplacée revient dans l'inventaire")
	var open0: int = game.crown_size()
	game.flags[Regions.boss_flag("ronce")] = true
	game.flags[Regions.heart_flag("ronce")] = true
	check(game.crown_size() == open0 + 2, "boss vaincu et Cœurs purifiés : deux emplacements de plus")
	check(game.place_graft(open0 + 1, "greffe_soeurs"), "le nouvel emplacement reçoit une greffe")
	game.unplace_graft("greffe_soeurs")
	game.flags.erase(Regions.boss_flag("ronce"))
	game.flags.erase(Regions.heart_flag("ronce"))

	print("Écran de l'arbre")
	var gp = main.tree_ui.grafts_panel
	gp.refresh()
	check(gp.visible and gp._grid.get_child_count() == 2, "la grille montre les deux greffes")
	check(gp.crown_view.slot_points().size() == game.crown_max(), "la couronne dessine tous ses emplacements (ouverts et fermés)")
	gp.held = "greffe_soeurs"
	gp.set_hover_slot(slot)
	var tip_text := " ".join(gp._detail.get_children().map(func(l): return l.text))
	check("rebondit" in tip_text and "Écorce de mûrier" in tip_text, "fiche : aperçu de la greffe tenue (effets et greffe remplacée)")
	check(not gp._hint.visible and gp._hint.text in tip_text, "fiche : la consigne de la greffe tenue est une ligne de la fiche, jamais par-dessus son texte")
	gp.set_hover_slot(-1)
	var held_text := " ".join(gp._detail.get_children().map(func(l): return l.text))
	check(not gp._hint.visible and gp._hint.text in held_text, "fiche : greffe tenue sans survol, consigne sous sa description")
	gp.set_hover_slot(slot)
	await _steps(2)
	var h_tip: float = gp.size.y
	gp.held = ""
	gp.set_hover_slot(-1)
	gp.set_hover_graft("greffe_ecorce")
	await _steps(2)
	check(is_equal_approx(gp.size.y, h_tip), "fiche : le panneau garde la même hauteur au survol (%s / %s)" % [gp.size.y, h_tip])
	gp.set_hover_graft("")
	await _steps(2)
	check(is_equal_approx(gp.size.y, h_tip), "fiche : même hauteur sans rien survoler")
	gp.held = "greffe_soeurs"
	gp.set_hover_slot(slot)
	check(gp.drop_on(slot, "greffe_soeurs") and game.graft_of(slot) == "greffe_soeurs", "glisser-déposer : greffe posée")
	check(not gp.drop_on(game.crown_size(), "greffe_ecorce") and game.graft_of(slot) == "greffe_soeurs", "déposée sur un emplacement fermé : rien ne change")
	check(gp.click_slot(slot) and game.graft_of(slot) == "" and game.free_grafts().size() == 2, "clic sur un emplacement occupé : greffe retirée")
	check(gp.quick_place("greffe_ecorce") and game.graft_of(0) == "greffe_ecorce", "double-clic : posée au premier emplacement libre")
	gp.set_hover_slot(-1)
	game.place_graft(slot, "greffe_ecorce")

	print("Effets des greffes")
	_clear_enemies()
	_place(Vector2(0, 600))
	var foe = main.spawn_enemy_kind(0, main.player.position + Vector2(60, 0), 1.0)
	foe.hp = 1.0e5
	await _steps(1)
	main._rebuild_grid()
	var hp0: float = foe.hp
	game.fire("hurt", {"main": main, "base": 5.0})
	check(foe.hp < hp0, "Écorce de mûrier : être touché blesse les ennemis proches")
	game.give_graft("greffe_tracante")
	game.place_graft(slot, "greffe_tracante")
	main._rebuild_grid()
	game.fire("dash", {"main": main})
	check(foe.root_time > 0.0, "Racine traçante : l'esquive enracine les ennemis proches")
	game.give_graft("greffe_tournoyante")
	game.place_graft(slot, "greffe_tournoyante")
	check(game.skill("fouet")["arc"] > 6.0, "Tourbillon de ronce : le fouet frappe tout autour")
	game.give_graft("greffe_rampante")
	game.place_graft(slot, "greffe_rampante")
	check(float(game.skill("racines")["range"]) == 0.0, "Racines rampantes : les racines naissent sous le joueur")
	game.set_graft(slot, "")
	foe.queue_free()
	_clear_enemies()
	# Les autels donnent leurs propres greffes : on repart d'un inventaire vide.
	game.graft_inventory.clear()
	game.crown.clear()
	game.recompute()

	print("Autels et secret")
	var ronce_altars: Array = main.altars.filter(func(a): return a.region == "ronce")
	check(ronce_altars.size() == r["altars"].size() + r["secrets"].size(), "autels et secret placés dans le monde")
	for a in ronce_altars:
		check(main.region_at(a.position) == "ronce", "« %s » est dans le roncier" % a.data["name"])
	var altar = ronce_altars[0]
	var before: int = game.points
	_place(altar.position + Vector2(0, -400))
	await _steps(2)
	check(not game.flags.get(altar.flag() + "_vu", false), "pas encore aperçu de loin")
	_place(altar.position)
	await _steps(int(altar.HOLD["autel"] * 60.0) + 5)
	check(altar.active and game.flags.get(altar.flag(), false) and game.flags.get(altar.flag() + "_vu", false), "autel ravivé en s'y tenant (drapeaux posés)")
	check(game.points == before + 1, "autel : +1 point")
	await _steps(2)
	var drops := _pickups()
	check(drops.size() == 1 and drops[0].graft_id == altar.data["graft"], "la greffe de l'autel tombe au sol")
	_place(drops[0].position)
	await _steps(30)
	check(game.has_graft(altar.data["graft"]) and _pickups().is_empty(), "greffe ramassée au contact")
	altar.active = false
	altar.activate()
	check(game.points == before + 1, "raviver deux fois ne redonne pas de point")
	var secret = ronce_altars[ronce_altars.size() - 1]
	check(secret.kind == "secret", "le secret est placé")
	_place(secret.position)
	await _steps(int(secret.HOLD["secret"] * 60.0) + 40)
	check(secret.active and game.points == before + 2 and game.has_graft(secret.data["graft"]), "secret découvert : +1 point et sa greffe ramassée")

	print("Cœur et boss")
	before = game.points
	var others: Array = main.region_hearts["ronce"].filter(func(h): return h != main.heart)
	others[0].purify()
	check(game.points == before, "un Cœur sur trois : pas encore de point")
	game.flags[others[1].flag] = true
	main.heart.purify()
	check(game.points == before + 1, "les trois Cœurs purifiés : +1 point")
	main.heart.state = "fletri"
	main.heart.purify()
	check(game.points == before + 1, "une seconde purification ne redonne rien")
	_place(Vector2(0, 700))
	main.arena.boss_defeated()
	await _steps(2)
	check(game.points == before + 3, "Mère-Ronce vaincue : +2 points")
	var boss_drop := _pickups().filter(func(g): return g.graft_id == r["boss"]["ronce"]["graft"])
	check(boss_drop.size() == 1, "le boss laisse sa greffe au sol")
	main.arena.boss_defeated()
	await _steps(2)
	check(game.points == before + 3 and _pickups().size() == 1, "vaincu deux fois : ni point ni greffe en plus")
	check(main.drop_graft(Vector2(0, 760)) != null, "drop_graft sans greffe nommée : une greffe d'élite tombe")
	await _steps(2)

	print("Sauvegarde")
	game.place_graft(slot, "greffe_soeurs")
	var inv: Array = game.graft_inventory.duplicate()
	var ground: Array = main.export_ground_grafts()
	var pts: int = game.points
	check(ground.size() == 2, "deux greffes au sol à sauvegarder")
	check(save.save_now(main, PATH), "sauvegarde écrite")
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	check(int(data["version"]) == save.VERSION and data["tree"]["inventory"].size() == inv.size() and data["tree"]["crown"][slot] == "greffe_soeurs" and data["world"]["ground_grafts"].size() == 2, "format courant : inventaire, couronne et greffes au sol")
	game.reset()
	main.import_ground_grafts([])
	await _steps(2)
	check(game.graft_inventory.is_empty() and _pickups().is_empty(), "nouvelle partie : inventaire vide")
	check(save.load_into(main, PATH), "sauvegarde relue")
	await _steps(2)
	check(game.graft_inventory == inv and game.graft_of(slot) == "greffe_soeurs" and game.points == pts, "inventaire, greffe posée et points retrouvés")
	check(_pickups().size() == 2 and game.grafts_on_ground.size() == 2, "greffes au sol retrouvées")
	check(game.flags.get(altar.flag(), false) and game.flags.get("points_ronce_boss", false), "autels et dons déjà faits retrouvés")

	print("Migration d'une sauvegarde du jalon 3 (version 2)")
	var v2 := {"format": "seve-save", "version": 2, "game": {"level": 9, "points": 1, "flags": {"ronce_boss_vaincu": true, "ronce_coeur_purifie": true}},
		"tree": {"allocated": [], "choices": {}, "grafts": {"c:ronce:coeur:h4": "greffe_soeurs", "c:ronce:fouet:f8": "greffe_test"}},
		"world": {}}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(v2))
	f.close()
	check(save.load_into(null, PATH), "une sauvegarde de la version 2 se charge")
	check(game.graft_inventory == ["greffe_soeurs"] and game.graft_of(0) == "greffe_soeurs", "la greffe posée entre dans l'inventaire et la couronne ; la greffe d'essai disparue est ignorée")
	check(game.flags.get("points_ronce_boss", false) and game.flags.get("points_ronce_coeur", false), "boss et Cœur déjà vaincus : leurs points ne seront pas redonnés")
	var mig: int = game.points
	check(not game.grant_points(2, "boss", "ronce_boss") and game.points == mig, "pas de second don pour le boss")

	print("Migration d'une sauvegarde du jalon 10 (version 6)")
	var learned: Array = []
	var f8: int = -1
	for n in game.tree.nodes:
		if n["uid"] == "c:ronce:fouet:f8n":
			f8 = n["id"]
	for step in main.tree_ui.panels.planner.path_to(f8):
		if step != f8:
			learned.append(game.tree.nodes[step]["uid"])
	var v6 := {"format": "seve-save", "version": 6, "game": {"level": 12, "points": 0, "flags": {}},
		"tree": {"allocated": learned + ["c:ronce:fouet:f8", "c:ronce:souche:o5"], "choices": {},
			"grafts": {"c:ronce:venin:p5": "greffe_tracante", "c:ronce:fouet:f8": "greffe_soeurs", "c:ronce:souche:o5": "greffe_ecorce"},
			"inventory": ["greffe_soeurs", "greffe_ecorce", "greffe_tracante", "greffe_couronne"]},
		"world": {}}
	var mf := FileAccess.open(PATH, FileAccess.WRITE)
	mf.store_string(JSON.stringify(v6))
	mf.close()
	check(save.load_into(null, PATH), "une sauvegarde de la version 6 se charge")
	check(game.crown == ["greffe_soeurs", "greffe_ecorce"], "les greffes des emplacements appris passent dans la couronne (%s)" % [game.crown])
	check(game.free_grafts() == ["greffe_tracante", "greffe_couronne"], "la couronne pleine, les autres restent dans l'inventaire")
	check(game.points == 2 and game.allocated.size() == learned.size() + 1, "les points des deux emplacements appris sont rendus")
	check(game.tree.id_for_uid("c:ronce:fouet:f8") < 0 and f8 >= 0 and game.tree.nodes[f8]["type"] == "small", "l'emplacement est devenu un nœud ordinaire")

	save.delete_save(PATH)
	print("ÉCHECS : %d" % failures if failures > 0 else "Tous les tests des greffes passent.")
	quit(1 if failures > 0 else 0)


func SkillTree_branch_id(n: Dictionary) -> String:
	if n["branch"] < 0:
		return ""
	return str(game.tree.BRANCHES[n["branch"]]["id"])
