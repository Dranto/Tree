## Test des ennemis d'étage (jalon 15 E, « Le puits ») : peuplement des chambres avec les sortes de leur région, apparitions plafonnées, menace au-dessus de la surface, ennemis tenus dans les salles, et effets des lois (nuit, murs, marée) par leur API quand elle existe, comportement normal sinon.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_ennemis_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var etages


## Fausse API de loi : enregistre ses appels (les vraies lois viennent de N, G et T).
class FakeLaw extends Node:
	var lights := []
	var closed := false
	var tide := 0.0

	func add_light(pos: Vector2, r: float, d: float) -> void:
		lights.append([pos, r, d])

	func blocked(a: Vector2, b: Vector2) -> bool:
		return closed

	func path(from: Vector2, to: Vector2) -> Array:
		return [from + Vector2(0, 100)]

	func flooded(_pos: Vector2) -> bool:
		return true

	func level() -> float:
		return tide

	func islands() -> Array:
		return [Vector2(0, 0)]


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
				if pool.has(e.kind_id) or ["fletri", "cendreux", "colosse", "cracheur", "gardien", "boursoufle"].has(e.kind_id):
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

	print("Lois : sans API, comportement normal")
	var e = m.spawn_enemy_kind("luciole", em.landing() + Vector2(0, 200), 1.0)
	foes._law_id = "nuit"
	foes.after(e, 1.0 / 60.0)
	check(foes.law() == null, "pas de loi écrite : aucun effet")

	print("Loi de la nuit")
	var nuit := FakeLaw.new()
	nuit.name = "Nuit"
	root.add_child(nuit)
	foes._law = nuit
	foes._law_id = "nuit"
	foes.after(e, 1.0 / 60.0)
	check(nuit.lights.size() == 1, "la Luciole flétrie éclaire")
	var spore = m.spawn_enemy_kind("sporule", em.landing(), 1.0)
	foes.on_death(spore)
	check(nuit.lights.size() == 2 and nuit.lights[1][1] > nuit.lights[0][1], "la Sporule éclate en lumière, plus large")
	var fletri = m.spawn_enemy_kind("fletri", em.landing(), 1.0)
	foes.after(fletri, 1.0 / 60.0)
	check(nuit.lights.size() == 2, "un Flétri ordinaire n'éclaire pas")

	print("Loi des murs")
	var murs := FakeLaw.new()
	murs.closed = true
	root.add_child(murs)
	foes._law = murs
	foes._law_id = "murs"
	var f2 = m.spawn_enemy_kind("fletri", em.landing(), 1.0)
	var from: Vector2 = f2.position
	foes.before(f2)
	f2.position += Vector2(10, 0)
	foes.after(f2, 1.0 / 60.0)
	check(f2.position == from, "un mur fermé arrête un Flétri")
	var sc = m.spawn_enemy_kind("scarabee", em.landing(), 1.0)
	foes.before(sc)
	var sc_from: Vector2 = sc.position
	sc.position += Vector2(10, 0)
	foes.after(sc, 1.0 / 60.0)
	check(sc.position.x > sc_from.x, "le Scarabée traverse le mur")
	var te = m.spawn_enemy_kind("termite", em.landing(), 1.0)
	foes.before(te)
	var te_from: Vector2 = te.position
	te.position += Vector2(10, 0)
	foes.after(te, 1.0 / 60.0)
	check(te.position != te_from and te.position.y > te_from.y, "le Termite prend le chemin ouvert")

	print("Loi de la marée")
	var maree := FakeLaw.new()
	root.add_child(maree)
	foes._law = maree
	foes._law_id = "maree"
	var sg = m.spawn_enemy_kind("sangsue_vase", em.landing(), 1.0)
	foes.before(sg)
	var sg_from: Vector2 = sg.position
	sg.position += Vector2(10, 0)
	foes.after(sg, 1.0 / 60.0)
	check(sg.position.x - sg_from.x > 10.5, "la Sangsue nage plus vite dans l'eau")
	maree.tide = 0.0
	var low: float = foes.puddle_life(5.0)
	maree.tide = 1.0
	var high: float = foes.puddle_life(5.0)
	check(low > 5.0 and high < 5.0, "les traînées durent à marée basse, s'effacent à marée haute")

	print("Remontée")
	em.go_to(0)
	await _frames(3)
	check(not m.in_etage(), "à la surface, plus d'apparitions d'étage")

	for n in [nuit, murs, maree]:
		n.queue_free()
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
