## Test des Flétris nés sous terre (F-F, un par étage, data/etages.json › ennemis › propres) : chacun naît
## dans son étage, et sa loi fait son comportement. Humus : la Courtilière aveugle (enemy_behaviors/lucifuge.gd)
## file sous terre dans le noir (cachée, intouchable, inoffensive), est débusquée par la lumière (sonnée
## longtemps par une lumière qui n'est pas celle du héros), bondit au bord de la lanterne du masque, fuit la
## lumière puis s'enterre ; masque éteint, elle jaillit sous le héros. Galeries : le Passe-racine
## (enemy_behaviors/rootwalker.gd) court à une porte de racines qui frémit, s'y fond (caché, intouchable) et,
## quand elle se ferme, ressort de l'autre côté, celui du héros, pour le fouetter. Nappe : le Silure
## (enemy_behaviors/swimmer.gd) nage sous l'eau à marée haute (caché, intouchable), bondit, et s'échoue à
## marée basse (plus de dégâts reçus) jusqu'au retour de l'eau.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_propres_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var etages
var m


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


func _clear() -> void:
	for e in m.enemies:
		if is_instance_valid(e):
			e.queue_free()
	m.enemies.clear()
	await _frames(2)


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	m.player.invuln = 1e6
	var em = m.etage_map
	var foes = m.etage_foes

	await _humus(em, foes)
	await _galeries(em, foes)
	await _nappe(em, foes)

	em.go_to(0)
	await _frames(3)
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


## La plus grande chambre de l'étage monté, et un point loin du héros dans une autre chambre.
func _rooms(em) -> Array:
	return em.rooms.filter(func(r): return r["kind"] == "chambre")


func _humus(em, foes) -> void:
	print("Étage I : la Courtilière aveugle")
	var Nuit = load("res://scripts/etage_nuit.gd")
	em.go_to(1)
	await _frames(40)
	m.spawn_paused = true
	await _clear()
	check(Nuit.active(), "la nuit tombe à l'étage I")

	# Elle naît dans l'étage, dans la part prévue, sans dépasser le plafond de sa sorte.
	var picked := 0
	for i in 400:
		if foes._pick_native() == "courtiliere":
			picked += 1
	var share := float(etages.value("ennemis", {}).get("propres", {}).get("courtiliere", 0.0))
	check(picked > 400 * share * 0.5 and picked < 400 * share * 1.6, "elle est tirée dans sa part des apparitions (%d sur 400, part %.2f)" % [picked, share])
	for i in int(foes.cfg("propres_max", 4)):
		m.spawn_enemy_kind("courtiliere", em.rooms[0]["pos"] + Vector2(i * 30, 0), 1.0)
	var over := 0
	for i in 200:
		if foes._pick_native() != "":
			over += 1
	check(over == 0, "pas plus de %d Courtilières à la fois" % int(foes.cfg("propres_max", 4)))
	await _clear()

	var rooms := _rooms(em)
	var home: Dictionary = rooms[0]
	m.player.position = home["pos"]
	var far_room: Dictionary = rooms[3]
	var spot: Vector2 = far_room["pos"]
	var c = m.spawn_enemy_kind("courtiliere", spot, 1.0)
	await _frames(10)
	check(c.state == "sous", "dans le noir, elle file sous terre (%s)" % c.state)
	check(c.hidden() and c._behavior.harmless(c), "sous terre : le tir automatique ne la vise pas, elle ne blesse pas au contact")
	check(not Nuit.lit(c.position), "elle est bien dans le noir")
	var hp0: float = c.hp
	c.take_damage(10.0, false)
	check(is_equal_approx(c.hp, hp0), "les coups directs ne l'atteignent pas sous terre")
	check(c.etage_look == 0, "née de l'étage : ni teinte ni accessoire des Flétris terrés")

	# Une lumière qui n'est pas celle du héros la débusque et la sonne longtemps.
	Nuit.add_light(c.position, 220.0, 1.5)
	await _frames(4)
	check(c.state == "ebloui", "une lumière tombe sur elle : débusquée (%s)" % c.state)
	check(c.state_t > float(c.data["stun_near"]), "loin du héros, elle reste sonnée longtemps (%.2f s)" % c.state_t)
	c.take_damage(5.0, false)
	check(c.hp < hp0, "à découvert, on la frappe")
	var fled := false
	var buried := false
	for i in 60 * 6:
		await physics_frame
		if c.state == "fuite":
			fled = true
		if fled and c.state == "sous":
			buried = true
			break
	check(fled, "puis elle fuit la lumière")
	check(buried, "et s'enterre de nouveau dans le noir")

	# Vers le héros : la lanterne du masque la fait sortir au bord de sa lumière, puis elle bondit.
	await _clear()
	var start: Vector2 = home["pos"] + (far_room["pos"] - home["pos"]).normalized() * minf(700.0, home["pos"].distance_to(far_room["pos"]))
	start = em.keep_inside(start, 14.0)
	c = m.spawn_enemy_kind("courtiliere", start, 1.0)
	c.max_hp = 1e6
	c.hp = 1e6
	var out_at := -1.0
	var stun := -1.0
	var lunged := false
	for i in 60 * 10:
		await physics_frame
		m.player.position = home["pos"]
		if out_at < 0.0 and c.state == "ebloui":
			out_at = c.position.distance_to(m.player.position)
			stun = c.state_t
		if c.state == "charge":
			lunged = true
			break
	check(out_at > 60.0, "la lanterne du masque la débusque à distance du héros (%.0f px)" % out_at)
	check(stun >= 0.0 and stun <= float(c.data["stun_near"]) + 0.01, "à la lumière du héros, un court sursaut seulement (%.2f s)" % stun)
	check(lunged, "puis elle bondit sur le héros")

	# Masque éteint : rien ne l'arrête, elle jaillit sous le héros.
	await _clear()
	c = m.spawn_enemy_kind("courtiliere", start, 1.0)
	c.max_hp = 1e6
	c.hp = 1e6
	var rose := false
	for i in 60 * 10:
		Nuit.dim_mask(0.0, 1.0)
		await physics_frame
		m.player.position = home["pos"]
		if c.state == "remonte":
			rose = true
			break
	check(rose, "masque éteint, elle arrive sous le héros et marque le cercle où elle jaillit")
	m.spawn_paused = false
	await _clear()


func _galeries(em, foes) -> void:
	print("Étage II : le Passe-racine")
	var murs = root.get_node("Murs")
	em.go_to(2)
	await _frames(60)
	m.spawn_paused = true
	await _clear()
	check(murs.active(), "les murs en mesure à l'étage II")
	var picked := 0
	for i in 400:
		if foes._pick_native() == "passe_racine":
			picked += 1
	check(picked > 20, "il est tiré dans sa part des apparitions (%d sur 400)" % picked)

	# Hors de toute racine qui se ferme : il marche et fouette.
	var c = m.spawn_enemy_kind("passe_racine", m.player.position + Vector2(400, 0), 1.0)
	c.set_physics_process(false)
	check(c.etage_look == 0, "né de l'étage : ni teinte ni accessoire des Flétris terrés")
	await _clear()

	# Une porte qui frémit avant de se fermer : on attend la prochaine.
	var gi := -1
	for i in 60 * 30:
		await physics_frame
		for g in murs.gates.size():
			if murs.warning(g) > 0.0 and murs.next_closed[g] and not murs.closed[g]:
				gi = g
				break
		if gi >= 0:
			break
	check(gi >= 0, "une porte de racines frémit avant de se fermer")
	if gi < 0:
		return
	var gate: Dictionary = murs.gates[gi]
	var along: Vector2 = gate["dir"]
	var hero_at: Vector2 = em.keep_inside(gate["mid"] + along * 150.0, 16.0)
	var start: Vector2 = em.keep_inside(gate["mid"] - along * 130.0, 16.0)
	m.player.position = hero_at
	c = m.spawn_enemy_kind("passe_racine", start, 1.0)
	c.max_hp = 1e6
	c.hp = 1e6
	var melted := false
	var hidden_ok := false
	var out_side := false
	var lashed := false
	for i in 60 * 10:
		await physics_frame
		m.player.position = hero_at
		if c.state == "fondu" and not melted:
			melted = true
			hidden_ok = c.hidden() and c._behavior.harmless(c)
			var hp0: float = c.hp
			c.take_damage(10.0, false)
			hidden_ok = hidden_ok and is_equal_approx(c.hp, hp0)
		if melted and (c.state == "sort" or c.state == "windup") and not out_side:
			out_side = (c.position - gate["mid"]).dot(along) > 0.0
		if c.state == "recover" and c.strike_t >= 0.0:
			lashed = true
			break
	check(melted, "il court à la porte qui frémit et s'y fond")
	check(hidden_ok, "fondu dans la racine : caché, intouchable, inoffensif")
	check(out_side, "la porte fermée, il ressort de l'autre côté, celui du héros")
	check(murs.k_gate[gi] >= murs.SOLID, "la porte est bien fermée entre son départ et lui")
	check(lashed, "puis il fouette le héros")
	m.spawn_paused = false
	await _clear()


func _nappe(em, foes) -> void:
	print("Étage III : le Silure de nappe")
	var Maree = load("res://scripts/etage_maree.gd")
	em.go_to(3)
	await _frames(60)
	m.spawn_paused = true
	await _clear()
	check(Maree.law() != null, "la marée à l'étage III")
	var picked := 0
	for i in 400:
		if foes._pick_native() == "silure":
			picked += 1
	check(picked > 20, "il est tiré dans sa part des apparitions (%d sur 400)" % picked)
	Maree.hold(1.0)
	await _frames(240)
	# Une eau assez grande pour nager : un point mouillé dont les voisins le sont aussi.
	var wet := Vector2.INF
	for r in em.rooms:
		for i in 40:
			var q: Vector2 = r["pos"] + Vector2.from_angle(i * 0.9) * (float(r["r"]) * 0.08 * (1 + i % 10))
			var ok: bool = em.keep_inside(q, 16.0) == q
			for d in 8:
				ok = ok and Maree.flooded(q + Vector2.from_angle(d * TAU / 8.0) * 120.0)
			if wet == Vector2.INF and ok:
				wet = q
	check(wet != Vector2.INF, "une eau large à marée haute")
	if wet == Vector2.INF:
		Maree.release()
		return
	m.player.position = wet + Vector2(700, 0)
	var c = m.spawn_enemy_kind("silure", wet, 1.0)
	c.max_hp = 1e6
	c.hp = 1e6
	await _frames(5)
	check(c.state == "" and c.hidden() and c._behavior.harmless(c), "à marée haute, il nage sous l'eau : caché, inoffensif")
	var hp0: float = c.hp
	c.take_damage(10.0, false)
	check(is_equal_approx(c.hp, hp0), "les coups directs passent au-dessus de lui")
	var dry_out := true
	for i in 60:
		await physics_frame
		m.player.position = wet + Vector2(700, 0)
		if not Maree.flooded(c.position):
			dry_out = false
	check(dry_out, "en nageant, il ne quitte pas l'eau")
	# À portée : il se cabre et bondit.
	c.position = wet
	var lunged := false
	for i in 60 * 4:
		m.player.position = wet + Vector2(150, 0)
		await physics_frame
		if c.state == "charge":
			lunged = true
			break
	check(lunged, "à portée, il bondit sur le héros")
	# Marée basse : il s'échoue, prend plus de coups ; l'eau revenue, il replonge.
	m.player.position = wet + Vector2(900, 0)
	Maree.hold(0.0)
	var stranded := false
	for i in 60 * 6:
		await physics_frame
		m.player.position = wet + Vector2(900, 0)
		if c.state == "echoue":
			stranded = true
			break
	check(stranded, "à marée basse, il s'échoue")
	if stranded:
		check(not c.hidden() and not c._behavior.harmless(c), "échoué, il est à découvert")
		hp0 = c.hp
		c.take_damage(10.0, false)
		check(hp0 - c.hp > 14.0, "échoué, il prend plus de coups (%.1f pour 10)" % (hp0 - c.hp))
	Maree.hold(1.0)
	var back := false
	for i in 60 * 6:
		await physics_frame
		m.player.position = wet + Vector2(900, 0)
		if c.state == "" and Maree.flooded(c.position):
			back = true
			break
	check(back, "la marée revenue, il replonge")
	Maree.release()
	m.spawn_paused = false
	await _clear()
