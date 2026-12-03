## Test de l'épreuve de la Greffe tenue (jalon 15 P2, scripts/etage_greffe.gd, étage II) : la greffe se tient huit mesures dans sa zone, l'avancée retombe hors de la zone, les vagues entrent par les portes de la chambre tenues ouvertes (Murs.hold), la mort remet tout à zéro, la fin pose « etage2_greffe » et ouvre la faille, et rien n'existe hors de l'étage II.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_greffe_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var etages
var murs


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


func _new_main(n: int):
	etages.forced = n
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	return m


## Un pas de jeu à la main : la loi des murs puis la greffe (les deux suivent dt).
func _tick(m, dt: float) -> void:
	murs.advance(dt)
	m.etage_greffe.step(dt)


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	murs = root.get_node("Murs")
	var m = await _new_main(2)
	murs.manual = true
	m.etage_greffe.set_physics_process(false)
	_setup(m)
	_outside(m)
	_waves(m)
	_decay(m)
	_death(m)
	_finish(m)
	m.queue_free()
	await _frames(2)
	game.reset()
	await _elsewhere()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _setup(m) -> void:
	print("La greffe dans la chambre")
	var g = m.etage_greffe
	check(g.built and g.wanted() and not g.finished, "l'étage II porte la greffe, à faire")
	check(etages.requirements(2).has("greffe"), "l'épreuve est dans les prérequis de l'étage II")
	check(not m.etage_map.rift_open(), "la faille reste fermée tant que la greffe n'a pas pris")
	var room: Dictionary = m.etage_map.room(g.CHAMBRE)
	check(g.center.distance_to(room["pos"]) < 1.0 and g.zone < room["r"], "la zone est dans la chambre")
	check(m.etage_map._inside(g.hold_point(), m.player.radius), "le point de tenue est dans la chambre")


func _outside(m) -> void:
	print("Hors de la zone")
	var g = m.etage_greffe
	m.player.position = g.center + Vector2(g.zone + 120.0, 0.0)
	for i in 120:
		_tick(m, 1.0 / 60.0)
	check(g.progress == 0.0 and g.state == "attend", "hors de la zone rien n'avance")
	check(g.spawned.is_empty(), "pas de vague avant le siège")


func _waves(m) -> void:
	print("Siège et vagues")
	var g = m.etage_greffe
	m.player.position = g.hold_point()
	m.player.hp = 9999.0
	var seen_open := false
	var first_wave := -1
	var steps := 0
	# Une mesure et demie : le siège commence, une bouche frémit puis entre.
	while steps < int(g.measure_seconds() * 60.0 * 2.5) and g.wave_index < 2:
		_tick(m, 1.0 / 60.0)
		steps += 1
		if g.pending_t >= 0.0 and not seen_open:
			seen_open = true
			var idx: int = -1
			for p in murs.passages(g.CHAMBRE):
				if p["ouvert"]:
					idx += 1
			check(idx >= 0, "une bouche de la chambre est ouverte pendant que la vague frémit")
		if g.wave_index == 1 and first_wave < 0:
			first_wave = steps
	check(g.state == "siege", "dans la zone le siège commence")
	check(g.progress > 1.0 and g.progress < 3.0, "l'avancée se compte en mesures (%.2f)" % g.progress)
	check(seen_open, "la vague est annoncée par ses bouches")
	check(g.wave_index >= 1 and g.spawned.size() > 0, "les ennemis entrent (%d)" % g.spawned.size())
	var inside := true
	for e in g.spawned:
		inside = inside and m.etage_map._inside(e.position, 0.0)
	check(inside, "les ennemis entrent dans la carte, pas dans la terre")
	var mouths := 0
	for p in murs.passages(g.CHAMBRE):
		if p["ouvert"]:
			mouths += 1
	check(murs.connected(murs.closed), "les murs gardent la carte connexe pendant la vague")


func _decay(m) -> void:
	print("Sortir de la zone")
	var g = m.etage_greffe
	var before: float = g.progress
	m.player.position = g.center + Vector2(g.zone + 120.0, 0.0)
	for i in 120:
		_tick(m, 1.0 / 60.0)
	check(g.progress < before, "l'avancée retombe hors de la zone (%.2f → %.2f)" % [before, g.progress])
	var guard := 0
	while g.progress > 0.0 and guard < 60 * 60 * 3:
		_tick(m, 1.0 / 60.0)
		guard += 1
	check(g.progress == 0.0 and g.state == "attend", "la greffe se défait tout à fait, le siège se rendort")
	check(g.spawned.is_empty(), "la vague s'efface avec elle")


func _death(m) -> void:
	print("Mort du héros")
	var g = m.etage_greffe
	m.player.position = g.hold_point()
	for i in 60 * 8:
		_tick(m, 1.0 / 60.0)
	check(g.state == "siege" and g.progress > 0.5, "un siège en cours")
	check(g.reset_siege(), "la mort défait le siège")
	check(g.progress == 0.0 and g.state == "attend" and not g.finished, "tout est à recommencer")
	check(not g.reset_siege(), "rien à défaire sans siège")


func _finish(m) -> void:
	print("La greffe prend")
	var g = m.etage_greffe
	m.player.position = g.hold_point()
	m.player.hp = 9999.0
	var steps := 0
	var max_steps := int(g.measure_seconds() * 60.0 * (float(g._cfg("mesures")) + 2.0))
	while not g.finished and steps < max_steps:
		_tick(m, 1.0 / 60.0)
		steps += 1
		# Le héros survit : les ennemis qui entrent sont retirés pour ne pas peser sur le test.
		m.player.hp = 9999.0
	check(g.finished, "huit mesures tenues : la greffe a pris (%d s)" % int(steps / 60.0))
	check(steps >= int(g.measure_seconds() * 60.0 * (float(g._cfg("mesures")) - 0.5)), "il faut bien huit mesures")
	check(bool(game.flags.get("etage2_greffe", false)), "le drapeau etage2_greffe est posé")
	check(g.spawned.is_empty() and murs.holds.is_empty(), "la vague s'efface, les portes sont relâchées")
	check(not m.etage_map.rift_open() or etages.requirements(2).size() == 1, "les gardiens de l'étage II restent à vaincre")
	game.flags[etages.WELL_OPEN] = true
	for n in [1, 2]:
		for id in etages.requirements(n):
			game.flags[etages.flag(n, str(id))] = true
	check(m.etage_map.rift_open(), "la greffe et les gardiens faits, la faille de l'étage II s'ouvre")
	check(not g.wanted() and g.state == "prise", "l'épreuve est faite")
	g.step(1.0)
	check(g.progress >= float(g._cfg("mesures")), "une greffe prise le reste")


func _elsewhere() -> void:
	print("Hors de l'étage II")
	var m = await _new_main(1)
	check(not m.etage_greffe.built and not m.etage_greffe.wanted(), "pas de greffe à l'étage I")
	m.queue_free()
	await _frames(2)
	game.reset()
	etages.forced = -1
	m = await _new_main(-1)
	check(not m.etage_greffe.built, "pas de greffe à la surface")
	m.queue_free()
	await _frames(2)
