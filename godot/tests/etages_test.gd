## Test du socle des étages (jalon 15 X, « Le puits ») : lecture de data/etages.json (Etages.value,
## fusion avec « defaut »), drapeaux et déblocage des étages, ouverture du puits à la mort de la
## Flétrissure, descente et remontée sans menu, carte d'étage (salles, couloirs, keep_inside), faille
## vers l'étage suivant, fin de l'aventure et fruit au fond, passage au cycle suivant (retour à la
## surface), sauvegarde dans un étage, « -- --etage=N » (Etages.forced).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etages_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var etages


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _new_main():
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	return m


## Tient le héros sur « at » jusqu'à ce que « done » soit vrai (au plus « limit » pas).
func _stand(m, at: Vector2, done: Callable, limit := 150) -> bool:
	for i in limit:
		m.player.position = at
		await physics_frame
		if done.call():
			return true
	return false


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	_reading()
	_unlocking()
	await _descent()
	await _forced()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _reading() -> void:
	print("Lecture de data/etages.json")
	var data: Dictionary = etages.load_data()
	check(data.get("etages", {}).size() == 4, "trois étages et le fond décrits")
	check(etages.active(), "la descente est active hors de la démo")
	check(str(etages.value("loi", "", 1)) == "nuit" and str(etages.value("loi", "", 2)) == "murs" and str(etages.value("loi", "", 3)) == "maree", "lois : nuit, murs en mesure, marée")
	check((etages.value("chambres", [], 1) as Array).size() == 6, "six chambres à l'étage I")
	var c4: Dictionary = etages.value("carte", {}, 4)
	check(float(c4.get("rayon_anneau", -1)) > 0.0 and float(c4.get("largeur_couloir", 0)) > 0.0 and (etages.value("chambres", [], 4) as Array).size() == 1, "le fond : un anneau et une chambre, celle de la Racine")
	check(str(etages.value("inconnue", "x", 2)) == "x", "clé absente : la valeur par défaut")
	var d := {"defaut": {"a": 1, "m": {"x": 1, "y": 2}}, "etages": {"2": {"a": 5, "m": {"y": 7}}}}
	check(etages.resolve(d, "a", 0, 1) == 1 and etages.resolve(d, "a", 0, 2) == 5, "un étage remplace la valeur de « defaut »")
	check(etages.resolve(d, "m", {}, 2) == {"x": 1, "y": 7}, "deux dictionnaires se fusionnent")
	check(etages.flag(2, "rhizome") == "etage2_rhizome", "drapeau etage<n>_<id>")


func _unlocking() -> void:
	print("Déblocage")
	var saved: Dictionary = etages._data
	etages._data = {"actif": true, "defaut": {}, "etages": {"1": {"gardiens": ["a", "b"], "epreuve": "e"}, "2": {}, "3": {"gardiens": ["c"]}, "4": {"gardiens": ["racine"]}}}
	var f := {}
	check(not etages.unlocked(1, f), "puits fermé : aucun étage")
	f[etages.WELL_OPEN] = true
	check(etages.unlocked(1, f) and not etages.unlocked(2, f), "puits ouvert : l'étage I seulement")
	f["etage1_a"] = true
	f["etage1_b"] = true
	check(not etages.unlocked(2, f), "les deux gardiens sans l'épreuve : l'étage II reste fermé")
	f["etage1_e"] = true
	check(etages.unlocked(2, f) and etages.unlocked(3, f) and not etages.unlocked(4, f), "étage I fait : II ouvert, et III (II n'a rien à faire) ; le fond attend III")
	check(etages.deepest_open(f) == 3, "le plus profond ouvert : III")
	f["etage3_c"] = true
	check(etages.unlocked(4, f) and not etages.done(4, f), "III fait : le fond s'ouvre, pas encore fait")
	etages._data = saved


func _descent() -> void:
	print("Ouverture du puits")
	game.reset()
	var m = await _new_main()
	var em = m.etage_map
	check(em != null and em.built == 0 and game.etage == 0, "partie neuve : à la surface, aucune carte montée")
	check(not m.in_etage(), "pas dans un étage")
	game.flags["finale_vaincue"] = true
	m.player.position = Vector2(400, 300)
	await _frames(int(em.OPEN_DELAY * 60) + 10)
	check(bool(game.flags.get(etages.WELL_OPEN, false)), "la Flétrissure vaincue : le sol s'ouvre sous la graine")
	check(not m.quest_ui.world_ending.active and not game.flags.get("fin_aventure_vue", false), "pas de générique à la surface")
	await _frames(int(em.OPEN_TIME * 60) + 5)
	check(em.open_k >= 1.0, "le puits est ouvert")

	print("Descente")
	var ok: bool = await _stand(m, em.WELL, func(): return game.etage == 1)
	check(ok, "se tenir dans le puits descend à l'étage I")
	if not ok:
		print("    pos %s, open_k %s, hold %s, tenu « %s », combat %s, actif %s, desc %s asc %s etat %s" % [m.player.position, em.open_k, em.hold, em.holding, m.in_boss_fight(), etages.active(), m.finale.descending, m.finale.ascending, m.finale.state])
	check(game.etage_max == 1 and em.built == 1 and m.in_etage() and m.underground(), "étage I monté, le héros dedans")
	check(m.player.position.distance_to(em.landing()) < 5.0, "il arrive au pied du puits de lumière")
	check(em.rooms.size() == 7 and em.corridors.size() == 12, "six chambres et le puits, six rayons et l'anneau")
	var ch: Dictionary = em.room("ronce")
	check(not ch.is_empty() and ch["region"] == "ronce", "la chambre de la Ronce existe")
	var far: Vector2 = em.ORIGIN + Vector2(3000, 3000)
	var kept: Vector2 = em.keep_inside(far, m.player.radius)
	check(em._inside(kept, m.player.radius - 1.0) and kept.distance_to(far) > 100.0, "loin des salles : ramené dans l'étage")
	var between: Vector2 = em.ORIGIN + Vector2.from_angle(0.37) * (em.extent - 150.0)
	check(em.holds(between) and em._inside(m.clamp_to_world(between), m.player.radius - 1.0), "le héros ne sort pas des salles et couloirs")
	var mid: Vector2 = (em.ORIGIN + ch["pos"]) * 0.5
	check(m.clamp_to_world(mid) == mid, "un couloir se parcourt")
	check(not em.rift_open(), "gardiens et épreuve de l'étage I à faire : pas de faille")
	game.flags[etages.flag(1, "mycelium")] = true
	game.flags[etages.flag(1, "nymphe")] = true
	check(not em.rift_open(), "les gardiens vaincus mais pas la larve : pas de faille")
	game.flags[etages.flag(1, "larve")] = true
	check(em.rift_open(), "gardiens et larve vaincus : la faille est ouverte")

	print("Sauvegarde dans un étage")
	var data: Dictionary = m.get_node("/root/SaveGame").capture(m)
	check(int(data["game"]["etage"]) == 1 and int(data["game"]["etage_max"]) == 1, "étage et plus profond notés")
	check(Vector2(data["world"]["player"]["x"], data["world"]["player"]["y"]).is_equal_approx(em.landing()), "le héros est noté au pied du puits")

	print("Remontée")
	m.player.position = em.landing() + Vector2(0, 200)
	await _frames(2)
	# Traverser la lumière lentement (un tiers de la marche, comme dans l'eau) ne remonte pas.
	var slow: float = float(game.stats.get("move_speed", 220.0)) / 3.0
	var across: Vector2 = em.shaft_point() + Vector2(0, em.SHAFT_RADIUS - 5.0)
	m.player.position = across
	await _frames(2)
	for i in 160:
		m.player.position = across + Vector2(0, -slow * i / 60.0)
		await physics_frame
	check(game.etage == 1 and em.built == 1, "traverser lentement la lumière ne remonte pas")
	m.player.position = em.landing() + Vector2(0, 200)
	await _frames(2)
	ok = await _stand(m, em.shaft_point(), func(): return game.etage == 0)
	check(ok and not m.in_etage() and em.built == 0, "se tenir dans la lumière remonte à la surface")
	check(m.player.position.distance_to(em.WELL) < 200.0, "il ressort à côté du puits")
	check(game.etage_max == 1, "le plus profond atteint reste noté")

	print("Faille")
	var saved: Dictionary = etages._data
	etages._data = saved.duplicate(true)
	etages._data["etages"]["1"]["epreuve"] = "essai"
	m.player.position = em.WELL + Vector2(300, 0)
	await _frames(2)
	ok = await _stand(m, em.WELL, func(): return game.etage == 1)
	check(ok and not em.rift_open(), "épreuve de l'étage I pas faite : pas de faille")
	game.flags["etage1_essai"] = true
	check(em.rift_open(), "épreuve faite : la faille s'ouvre")
	ok = await _stand(m, em.rift_point(), func(): return game.etage == 2)
	check(ok and em.built == 2 and game.etage_max == 2, "la faille descend à l'étage II")
	check(em.palette == "galeries", "palette de l'étage II")
	etages._data = saved

	print("Le fond et la fin")
	var signals := []
	game.etage_entered.connect(func(n): signals.append(n))
	check(etages.requirements(4) == ["racine"], "le fond attend la Racine")
	game.flags[etages.flag(4, "racine")] = true
	em.go_to(etages.FOND)
	check(signals == [4] and em.built == 4 and not em.room("racine").is_empty(), "le fond : la chambre de la Racine")
	await _frames(3)
	check(bool(game.flags.get(etages.FOND_WON, false)), "la Racine vaincue : le fond est fait")
	check(m.get_node("/root/Objectives").epilogue_due(), "la fin de l'aventure est due au fond")
	var we = m.quest_ui.world_ending
	var started: bool = await _stand(m, em.landing(), func(): return we.active, 60 * 7)
	check(started, "la fin commence seule, quelques secondes après l'arrivée au fond")
	if not started:
		print("    dû %s, fanfare %s, fin de région due %s, actif %s, pause %s" % [m.get_node("/root/Objectives").epilogue_due(), m.quest_ui.fanfare.active, m.get_node("/root/Objectives").ending_due(), m.quest_ui.ending_enabled, paused])
		m.quest_ui.start_epilogue()
	check(we.active and bool(game.flags.get("fin_au_fond", false)), "la fin se joue au fond")
	check(we.center == em.ending_center(), "le nom s'écrit au fond")
	we.set_time(we.duration() + 1.0)
	await _frames(3)
	var fruit = m.cycle_fruit
	check(fruit.ripe() and fruit.position == em.ending_center() + fruit.SPOT, "le fruit du cycle suivant pousse au fond")
	check(m.surface_sommeil.asleep and fruit.can_process() and fruit.here(), "au fond, la surface dort mais le fruit reste éveillé (cueillable)")
	em.go_to(1)
	await _frames(2)
	check(not fruit.here(), "le fruit du fond ne pousse pas au pied de la lumière de l'étage I")
	check(not we.readable_here(), "le nom écrit au fond ne se lit pas à l'étage I")
	em.go_to(etages.FOND)
	await _frames(2)
	check(we.readable_here() and fruit.here(), "au fond, le nom et le fruit sont là")
	em.go_to(0)
	await _frames(2)
	fruit.grown = 1.0
	check(m.quest_ui.vein.fruit_target() == em.WELL, "à la surface, la veine mène au puits")
	check(we.surface_echo() and we.readable_here() and we.draw_center() == m.finale.entrance(), "en remontant, le nom est aussi écrit au pied de l'Arbre-Monde (worldbuilding W5)")

	print("Cycle suivant")
	var cycles = m.get_node("/root/Cycles")
	var got := []
	cycles.on_next = func(n, _d): got.append(n)
	em.go_to(etages.FOND)
	cycles.start_next(m)
	cycles.on_next = Callable()
	check(got == [2] and game.etage == 0 and game.etage_max == 0, "le cycle II recommence à la surface")
	check(not game.flags.has(etages.WELL_OPEN) and not game.flags.has(etages.FOND_WON), "puits refermé, fond à refaire")
	await _frames(3)
	check(em.built == 0 and not m.in_etage(), "la carte de l'étage est démontée")
	m.queue_free()
	await _frames(2)
	game.reset()


func _forced() -> void:
	print("« -- --etage=3 »")
	etages.forced = 3
	var m = await _new_main()
	check(game.etage == 3 and game.etage_max == 3 and m.etage_map.built == 3 and m.in_etage(), "la partie commence à l'étage III")
	check(bool(game.flags.get(etages.WELL_OPEN, false)), "le puits est ouvert")
	check(etages.forced == -1, "imposé une seule fois")
	m.queue_free()
	await _frames(2)
	game.reset()
