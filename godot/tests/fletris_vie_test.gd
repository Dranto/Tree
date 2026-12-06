## Test des Flétris de décor hors combat (fletris_vie.gd) : ils naissent hors de la vue près d'un Cœur flétri, ne sont jamais des ennemis (ni dans main.enemies, ni comptés), restent sous le plafond, se défont en cendre quand le héros approche (et rien ne revient près de là), dorment sous terre et quand ils sont coupés.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/fletris_vie_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var FletrisVie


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
		await process_frame


func _run() -> void:
	# Chargé à l'exécution : le script lit les autoloads (Game, Settings).
	FletrisVie = load("res://scripts/fletris_vie.gd")
	game = root.get_node("Game")
	game.reset()
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	m.spawn_timer = 1.0e9
	for e in m.enemies:
		if is_instance_valid(e):
			e.queue_free()
	m.enemies = []
	m.player.hp = 1.0e6
	m.player.invuln = 1.0e6
	m.player.set_physics_process(false)
	var fv = m.fletris_vie
	check(fv != null and fv.get_parent() == m.actors_layer, "les Flétris de décor sont rangés avec les acteurs")
	var h = m.region_hearts["ronce"][0]
	h.set_physics_process(false)
	# Assez loin pour que le Cœur et ses abords soient hors de la vue (fenêtre sans écran : 1600 × 1600).
	m.player.position = h.center + Vector2(0, 1200)
	m.camera.reset_smoothing()
	# Naissances : hors de la vue, jamais des ennemis.
	var seen := {}
	var off_view := true
	var in_enemies := false
	var over_cap := false
	var porteurs := 0
	for i in 600:
		await process_frame
		var view: Rect2 = fv._view()
		for v in fv.list:
			if not seen.has(v.get_instance_id()):
				seen[v.get_instance_id()] = true
				if view.has_point(v.position):
					off_view = false
				if v.geste == "porteur":
					porteurs += 1
			if v in m.enemies:
				in_enemies = true
		if fv.list.size() > fv.cap():
			over_cap = true
	check(not seen.is_empty(), "des Flétris de décor naissent près d'un Cœur flétri (%d)" % seen.size())
	check(porteurs > 0, "au moins un porteur de cendre près du Cœur (%d)" % porteurs)
	check(off_view, "chacun naît hors de la vue")
	check(not in_enemies, "aucun n'est un ennemi (jamais dans main.enemies)")
	check(not over_cap, "jamais plus que le plafond (%d)" % fv.cap())
	# Un porteur marche vers le Cœur, chargé.
	var walker = null
	for v in fv.list:
		if v.geste == "porteur" and v.phase == "aller":
			walker = v
	if walker != null:
		var d0: float = walker.position.distance_to(walker.goal)
		walker.set_meta("probe", true)
		await _frames(30)
		if is_instance_valid(walker) and walker.phase == "aller":
			check(walker.position.distance_to(walker.goal) < d0 and walker.carry > 0.9, "le porteur avance vers le Cœur, chargé de cendre")
	# Repéré : il se défait en cendre, et rien ne renaît près de là.
	var target = fv.list[0] if not fv.list.is_empty() else null
	if target == null:
		target = fv.place("fletri", "rongeur", m.player.position + Vector2(600, 0), m.player.position + Vector2(700, 0))
	var spot: Vector2 = target.position
	m.player.position = spot + Vector2(80, 0)
	var wait := float(fv._num("notice_time", 0.45)) + float(fv._num("sink_time", 0.9)) + 0.4
	await _frames(int(wait * 60.0) + 10)
	check(not is_instance_valid(target) or not target in fv.list, "repéré, il se tourne puis s'enfonce en cendre")
	var calm := false
	for q in fv.quiet:
		if q[0].distance_to(spot) < 1.0:
			calm = true
	check(calm, "l'endroit reste calme un moment")
	check(not fv._free(spot + Vector2(0, 30), Rect2(), 14.0), "aucune naissance près d'un endroit calme")
	# Coupé : tout disparaît.
	FletrisVie.off = true
	await _frames(3)
	check(fv.list.is_empty(), "coupés (tests visuels, bancs), aucun ne reste")
	FletrisVie.off = false
	# Fidèle sans appel : révérence lente, bornée.
	var f = fv.place("fletri", "fidele", m.player.position + Vector2(900, 0), m.arenas["ronce"].center)
	var max_bow := 0.0
	for i in 240:
		fv._step_fidele(f, 1.0 / 60.0)
		f.t += 1.0 / 60.0
		max_bow = maxf(max_bow, f.bow)
	check(max_bow > 0.3 and max_bow <= float(fv._geste("fidele", "rest_bow", 0.8)) + 0.01, "le fidèle s'incline lentement hors de l'appel (%.2f)" % max_bow)
	fv.clear()
	m.queue_free()
	await _frames(2)
	print("ÉCHECS : %d" % failures if failures > 0 else "TOUT EST BON")
	quit(1 if failures > 0 else 0)
