## Test de la marée de l'étage III « La nappe » (jalon 15 T, scripts/etage_maree.gd) : forme de la marée
## (basse, montée sur une phrase, haute, descente), loi montée avec l'étage et démontée en remontant,
## îlots et racines toujours atteignables depuis l'arrivée à marée haute (sauts plus courts que
## l'esquive, chacun dans les salles et couloirs), flaques à marée basse et tout le lit noyé à marée
## haute, héros ralenti dans l'eau mais pas son esquive, signaux rising / falling sur la musique.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_maree_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

## Chargés au lancement (après les autoloads, que ces scripts lisent).
var Player
var Maree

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


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	Player = load("res://scripts/player.gd")
	Maree = load("res://scripts/etage_maree.gd")
	_curve()
	etages.forced = 3
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	var em = m.etage_map
	var law = Maree.law()
	# Les gardiens de la nappe (vague 2 V3) dorment dans leurs chambres : l'essai dans l'eau ne doit pas
	# en réveiller un (il tiendrait la marée) ; la marée suit ici la musique seule.
	for a in em.arenas:
		a.state = "vaincue"
	check(em.built == 3 and law != null and em.law == law, "étage III : la loi de la marée est montée")
	if law != null:
		check(law.baked(), "relief cuit (texture de l'eau)")
		_reach(em, law)
		_floor(em, law)
		await _wade(m, em, law)
		await _music(law)
	em.go_to(0)
	await _frames(2)
	check(Maree.law() == null and Maree.slow_at(m.player.position) == 1.0 and not Maree.flooded(em.landing()), "à la surface : plus de marée")
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _curve() -> void:
	print("Forme de la marée")
	check(Maree.tide_curve(0.0) == 0.0 and Maree.tide_curve(0.5) == 1.0, "basse au début du cycle, haute au milieu")
	check(Maree.tide_curve(0.04) == 0.0 and Maree.tide_curve(0.47) == 1.0, "étale un moment en bas et en haut")
	var prev := -1.0
	var mono := true
	for i in 51:
		var v: float = Maree.tide_curve(i / 100.0)
		mono = mono and v >= prev
		prev = v
	check(mono, "l'eau ne fait que monter pendant la première phrase")
	check(absf(Maree.tide_curve(0.25) - 0.5) < 0.01 and absf(Maree.tide_curve(0.75) - 0.5) < 0.01, "à mi-phrase, à mi-hauteur")


## Distance entre les parties sèches de deux formes à marée haute.
func _gap(a: Dictionary, b: Dictionary) -> float:
	var ra: float = Maree.dry_radius(a)
	var rb: float = Maree.dry_radius(b)
	if a["kind"] == "ilot" and b["kind"] == "ilot":
		return a["pos"].distance_to(b["pos"]) - ra - rb
	if a["kind"] == "ilot":
		return a["pos"].distance_to(Geometry2D.get_closest_point_to_segment(a["pos"], b["a"], b["b"])) - ra - rb
	if b["kind"] == "ilot":
		return _gap(b, a)
	var pts := Geometry2D.get_closest_points_between_segments(a["a"], a["b"], b["a"], b["b"])
	return pts[0].distance_to(pts[1]) - ra - rb


func _reach(em, law) -> void:
	print("Îlots atteignables à marée haute")
	law.fixed = 1.0
	law._step(0.0)
	var high := float(law.cfg.get("haute", 0.8))
	check(absf(law.water_h() - high) < 0.001, "marée haute imposée")
	check(not Maree.flooded(em.landing()) and not Maree.flooded(em.shaft_point()) and not Maree.flooded(em.rift_point()), "l'arrivée, la lumière et la faille restent au sec")
	var shapes: Array = law.shapes
	check(shapes.size() > 40, "des îlots et des racines partout (%d formes)" % shapes.size())
	var inside := true
	for s in shapes:
		var probe: Vector2 = s["pos"] if s["kind"] == "ilot" else s["a"].lerp(s["b"], 0.5)
		if em.keep_inside(probe, 0.0) != probe:
			inside = false
			print("    hors des salles : %s" % [s])
	check(inside, "chaque îlot et chaque racine est dans les salles et couloirs")
	var dry := true
	for s in shapes:
		var probe2: Vector2 = s["pos"] if s["kind"] == "ilot" else s["a"].lerp(s["b"], 0.5)
		dry = dry and not Maree.flooded(probe2)
	check(dry, "le cœur de chaque îlot et racine est au sec")
	# Parcours en largeur depuis l'îlot du puits (celui de l'arrivée), par sauts ≤ HOP.
	var start := -1
	for i in shapes.size():
		if shapes[i]["kind"] == "ilot" and shapes[i]["pos"].distance_to(em.landing()) < shapes[i]["r"]:
			start = i
	check(start >= 0, "l'arrivée est sur un îlot")
	var seen := {start: true}
	var todo := [start]
	var worst := 0.0
	while not todo.is_empty():
		var i: int = todo.pop_back()
		for j in shapes.size():
			if seen.has(j):
				continue
			var g: float = _gap(shapes[i], shapes[j])
			if g <= Maree.HOP:
				seen[j] = true
				todo.append(j)
	var lost: Array = []
	for j in shapes.size():
		if not seen.has(j):
			lost.append(shapes[j])
	check(lost.is_empty(), "tous les îlots et racines sont atteignables depuis l'arrivée (sauts ≤ %d px, l'esquive porte à %d)" % [Maree.HOP, int(Player.DASH_SPEED * Player.DASH_TIME)])
	for s in lost.slice(0, 5):
		print("    perdu : %s" % [s])
	# Chaque chambre a sa grande île.
	var mains := 0
	for s in shapes:
		if s.get("main", false) and s["room"] != "puits":
			mains += 1
	check(mains == 6, "une grande île par chambre")
	check(Maree.islands().size() == shapes.size(), "Maree.islands() donne toutes les formes")
	check(Maree.HOP < Player.DASH_SPEED * Player.DASH_TIME - 2.0 * 14.0, "un saut tient dans une esquive")


func _floor(em, law) -> void:
	print("Lit de la nappe")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pts: Array = []
	while pts.size() < 600:
		var p: Vector2 = em.ORIGIN + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * em.extent
		if em._inside(p, 0.0):
			pts.append(p)
	var wet_low := 0
	var wet_high := 0
	var bed := 0
	for p in pts:
		law.fixed = 0.0
		law._step(0.0)
		if Maree.flooded(p):
			wet_low += 1
		law.fixed = 1.0
		law._step(0.0)
		if Maree.flooded(p):
			wet_high += 1
		if law.ground(p) < 0.5:
			bed += 1
	print("    sous l'eau : %d / %d à marée basse, %d à marée haute (%d points du lit)" % [wet_low, pts.size(), wet_high, bed])
	check(wet_low > 5 and wet_low < pts.size() * 0.35, "à marée basse, quelques flaques seulement")
	check(wet_high >= bed and wet_high > pts.size() * 0.6, "à marée haute, tout le lit est sous l'eau")
	law.fixed = 0.5
	law._step(0.0)
	var mid := 0
	for p in pts:
		if Maree.flooded(p):
			mid += 1
	check(mid > wet_low and mid < wet_high, "à mi-marée, entre les deux")


func _wade(m, em, law) -> void:
	print("Dans l'eau")
	law.fixed = 1.0
	law._step(0.0)
	var water := Vector2.INF
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 400:
		var c: Vector2 = em.room("seve")["pos"] + Vector2(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0))
		var ok := true
		for k in 9:
			var q := c + Vector2(k * 12.0, 0.0)
			ok = ok and Maree.depth(q) > 0.15 and em._inside(q, 20.0)
		if ok:
			water = c
			break
	check(water != Vector2.INF, "une eau profonde dans la chambre de Sève")
	if water == Vector2.INF:
		return
	check(Maree.slow_at(water) < 0.7 and Maree.slow_at(em.landing()) == 1.0, "ralenti dans l'eau, pas au sec")
	var p = m.player
	var hp: float = p.hp if p.get("hp") != null else 0.0
	var walk := func(at: Vector2) -> float:
		p.position = at
		p.reset_physics_interpolation()
		Input.action_press("move_right")
		for i in 12:
			await physics_frame
		Input.action_release("move_right")
		return p.position.x - at.x
	var wet: float = await walk.call(water)
	var dry_at: Vector2 = em.landing() + Vector2(-60.0, 0.0)
	var dry: float = await walk.call(dry_at)
	print("    12 pas : %.1f px dans l'eau, %.1f px au sec" % [wet, dry])
	check(wet > 0.0 and wet < dry * 0.75, "le pas est plus court dans l'eau")
	check(p.get("hp") == null or p.hp >= hp, "pas de dégâts dans l'eau")
	p.position = water
	p.reset_physics_interpolation()
	p.dash_cd = 0.0
	await physics_frame
	Input.action_press("move_right")
	Input.action_press("dash")
	await physics_frame
	Input.action_release("dash")
	var from: Vector2 = p.position
	for i in int(Player.DASH_TIME * 60.0):
		await physics_frame
	Input.action_release("move_right")
	var dashed: float = p.position.x - from.x
	print("    esquive dans l'eau : %.1f px" % dashed)
	check(dashed > Player.DASH_SPEED * Player.DASH_TIME * 0.75, "l'esquive garde toute sa portée dans l'eau")


func _music(law) -> void:
	print("Sur la musique")
	law.fixed = -1.0
	var ups := [0]
	var downs := [0]
	law.rising.connect(func(): ups[0] += 1)
	law.falling.connect(func(): downs[0] += 1)
	var lo := 1.0
	var hi := 0.0
	# Un cycle = deux phrases de 16 temps (24 s de musique) : un peu plus.
	for i in int(Maree.BEAT * float(law.cfg.get("temps_montee", 16)) * 2.0 * 60.0) + 120:
		await process_frame
		lo = minf(lo, Maree.level())
		hi = maxf(hi, Maree.level())
	print("    marée de %.2f à %.2f, %d montée(s), %d descente(s)" % [lo, hi, ups[0], downs[0]])
	check(lo < 0.02 and hi > 0.98, "un cycle va de la marée basse à la marée haute")
	check(ups[0] >= 1 and downs[0] >= 1, "signaux rising et falling")
