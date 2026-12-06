## Test des ennemis d'étage (jalon 15 E, « Le puits ») : peuplement des chambres avec les sortes de leur région, apparitions plafonnées, menace au-dessus de la surface, ennemis tenus dans les salles, et effets des lois (nuit, murs, marée) par leur API quand elle existe, comportement normal sinon.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_ennemis_test.gd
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


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	murs = root.get_node("Murs")
	var Nuit = load("res://scripts/etage_nuit.gd")
	var Maree = load("res://scripts/etage_maree.gd")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = false
	var em = m.etage_map
	var foes = m.etage_foes

	print("Surface : rien ne change")
	check(not m.in_etage(), "le héros est à la surface")

	print("Peuplement")
	em.go_to(1)
	await _frames(40)
	check(m.in_etage() and em.built == 1, "le héros est à l'étage I")
	var chambers: Array = em.rooms.filter(func(r): return r["kind"] == "chambre")
	check(m.enemies.size() >= chambers.size(), "chaque chambre a des habitants (%d ennemis)" % m.enemies.size())
	var strays := 0
	var kinds_ok := 0
	var seen_regions := {}
	for e in m.enemies:
		if em.keep_inside(e.position, e.radius).distance_to(e.position) > 2.0:
			strays += 1
		for r in chambers:
			if e.position.distance_to(r["pos"]) <= r["r"]:
				var pool: Dictionary = m.region_spawn.get(r["region"], {}).get("kinds", {})
				seen_regions[r["region"]] = true
				if pool.has(e.kind_id) or ["fletri", "cendreux", "colosse", "cracheur", "gardien", "boursoufle"].has(e.kind_id) or etages.value("ennemis", {}).get("propres", {}).has(e.kind_id):
					kinds_ok += 1
	check(strays == 0, "tous les ennemis sont dans les salles et couloirs")
	check(kinds_ok >= m.enemies.size() * 0.7, "les sortes viennent de la région de la chambre (%d sur %d)" % [kinds_ok, m.enemies.size()])
	check(seen_regions.size() >= 4, "des habitants dans au moins quatre chambres")

	print("Apparitions et plafond")
	var cap := int(etages.value("ennemis", {}).get("plafond", 16))
	for e in m.enemies:
		e.queue_free()
	m.enemies.clear()
	var peak := 0
	for i in 60 * 20:
		await physics_frame
		peak = maxi(peak, m.enemies.size())
	check(peak >= 2, "les apparitions repeuplent l'étage après un nettoyage (pic %d)" % peak)
	check(m.enemies.size() > 0 and m.enemies.size() <= cap + chambers.size() * int(foes.cfg("peuplement", 2)), "le nombre d'ennemis reste borné (%d)" % m.enemies.size())
	m.spawn_paused = true
	var before: int = m.enemies.size()
	await _frames(60 * 6)
	check(m.enemies.size() <= before, "pas d'apparition pendant une pause (combat de boss)")
	m.spawn_paused = false

	print("Menace")
	var surface: float = m.threat()
	check(foes.threat() >= float(foes.cfg("menace_plancher", 1.5)), "menace au moins au plancher de l'étage")
	check(foes.threat() >= surface, "menace sous terre au moins celle de la surface")

	print("Loi de la nuit (étage I)")
	check(Nuit.active(), "la nuit tombe à l'étage I")
	var e = m.spawn_enemy_kind("luciole", chambers[1]["pos"], 1.0)
	var dark: float = Nuit.light_at(e.position)
	foes.before(e)
	foes.after(e, 1.0 / 60.0)
	await _frames(2)
	check(Nuit.light_at(e.position) > dark, "la Luciole flétrie éclaire autour d'elle")
	var far = m.spawn_enemy_kind("sporule", chambers[2]["pos"], 1.0)
	# Position gardée : sur une machine lente, la Sporule morte peut être libérée pendant l'attente.
	var far_pos: Vector2 = far.position
	var dark2: float = Nuit.light_at(far_pos)
	foes.on_death(far)
	await _frames(2)
	check(Nuit.light_at(far_pos) > dark2, "la Sporule éclate en lumière")
	var plain = m.spawn_enemy_kind("fletri", chambers[3]["pos"], 1.0)
	var dark3: float = Nuit.light_at(plain.position)
	foes.before(plain)
	foes.after(plain, 1.0 / 60.0)
	check(Nuit.light_at(plain.position) <= dark3 + 0.001, "un Flétri ordinaire n'éclaire pas")

	print("Loi des murs (étage II)")
	em.go_to(2)
	await _frames(60)
	check(murs.active() and str(etages.value("loi", "")) == "murs", "les murs en mesure à l'étage II")
	var solids: Array = murs.solids()
	if solids.is_empty():
		await _frames(60 * 8)
		solids = murs.solids()
	check(not solids.is_empty(), "des racines fermées au moins par moments")
	# Un point de racine fermée qui est aussi dans les salles et couloirs (là où un ennemi peut se tenir).
	var spot := Vector2.INF
	var s0 := {}
	for sd in solids:
		for k in 9:
			var q: Vector2 = sd["a"].lerp(sd["b"], k / 8.0)
			if em.keep_in_rooms(q, 14.0).distance_to(q) < 0.5 and murs.blocked(q, q):
				spot = q
				s0 = sd
				break
		if spot != Vector2.INF:
			break
	check(spot != Vector2.INF, "un endroit de racine fermée où se tenir")
	if spot != Vector2.INF:
		var side: Vector2 = (s0["b"] - s0["a"]).orthogonal().normalized()
		var f2 = m.spawn_enemy_kind("fletri", spot, 1.0)
		foes.before(f2)
		foes.after(f2, 1.0 / 60.0)
		check(not murs.blocked(f2.position, f2.position), "un mur fermé repousse un Flétri hors de la racine")
		var sc = m.spawn_enemy_kind("scarabee", spot, 1.0)
		foes.before(sc)
		foes.after(sc, 1.0 / 60.0)
		check(sc.position.distance_to(spot) < 1.0, "le Scarabée traverse le mur (laissé là où il est)")

	print("Loi de la marée (étage III)")
	em.go_to(3)
	await _frames(60)
	check(Maree.law() != null and str(etages.value("loi", "")) == "maree", "la marée à l'étage III")
	Maree.hold(1.0)
	await _frames(240)
	var wet := Vector2.INF
	for r in em.rooms:
		for i in 24:
			var q: Vector2 = r["pos"] + Vector2.from_angle(i * 0.9) * (float(r["r"]) * 0.1 * (1 + i % 8))
			if wet == Vector2.INF and Maree.flooded(q) and em.keep_inside(q, 14.0) == q:
				wet = q
	check(wet != Vector2.INF, "de l'eau à marée haute")
	if wet != Vector2.INF:
		var sg = m.spawn_enemy_kind("sangsue_vase", wet, 1.0)
		foes.before(sg)
		var sg_from: Vector2 = sg.position
		sg.position += Vector2(1, 0)
		foes.after(sg, 1.0 / 60.0)
		check(sg.position.distance_to(sg_from) > 1.3, "la Sangsue nage plus vite dans l'eau")
	var high: float = foes.puddle_life(5.0)
	Maree.hold(0.0)
	await _frames(240)
	var low: float = foes.puddle_life(5.0)
	check(low > 5.0 and high < 5.0, "les traînées durent à marée basse, s'effacent à marée haute")
	Maree.release()

	print("Remontée")
	em.go_to(0)
	await _frames(3)
	check(not m.in_etage(), "à la surface, plus d'apparitions d'étage")

	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
