## Test de l'épreuve de la Larve aveugle (jalon 15 P1, étage I) : la larve n'existe qu'à l'étage I tant que
## le drapeau « etage1_larve » n'est pas posé ; elle entend les bruits à portée (étouffés près d'un
## champignon), la marche ne s'entend que sur les temps forts ; elle mord ; le piège brille puis tombe
## quand elle passe dessous, l'assomme, et repousse ; après les écrasements voulus elle s'enfonce, le
## drapeau est posé et la faille de l'étage s'ouvre ; le robot sait la finir (lure_point).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_larve_test.gd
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


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	etages.forced = 1
	var m = await _new_main()
	var L = m.etage_larve
	await _frames(3)
	print("Mise en place")
	check(game.etage == 1 and L.active, "la larve est dans l'étage I")
	check(L.mushrooms.size() == int(L.DEFAUT["champignons"]) and L.stalactites.size() == 3, "champignons et trois stalactites posés")
	check(m.etage_map.room("racine")["pos"] == L.center, "dans la chambre de Racine")
	check(not bool(game.flags.get("etage1_larve", false)) and not m.etage_map.rift_open(), "épreuve à faire : pas de faille")

	print("Sortie du terrier")
	print("    état %s, tête à %d px du terrier, dernier anneau à %d" % [L.state, int(L.head.distance_to(L.hole)), int(L.segs[-1].distance_to(L.hole))])
	check(L.state == "sort" and L.head.distance_to(L.hole) < 20.0, "elle commence dans son terrier")
	check(L._emerged(L.head) < 0.1, "enterrée : rien n'est visible au départ")
	var prev: Vector2 = L.head
	var jump := 0.0
	var out_t := 0
	for i in 60 * 12:
		await physics_frame
		jump = maxf(jump, L.head.distance_to(prev))
		prev = L.head
		if L.state != "sort":
			out_t = i
			break
	check(L.state == "rode" and out_t > 60, "elle sort du terrier en se déroulant (%d s)" % int(out_t / 60))
	check(jump < 3.0, "sa tête avance par petits pas (plus grand pas %.1f px)" % jump)
	check(L._emerged(L.segs[-1]) > 0.9, "tout le corps est sorti")

	print("Bruit")
	var p = m.player
	p.hp = 1.0e9
	L.head = L.start_pos
	L.state = "rode"
	L._roar_cd = 0.0
	var far: Vector2 = L.head + Vector2(2000, 0)
	L.make_noise(far, 300.0)
	check(L.state == "rode", "un bruit hors de portée n'est pas entendu")
	var near: Vector2 = L.head + Vector2(0, 150)
	for i in 24:
		near = L.head + Vector2.from_angle(i * 0.5) * 150.0
		if not L.masked(near):
			break
	var spot := Vector2.INF
	for i in 200:
		var c: Vector2 = L.center + Vector2.from_angle(i * 0.31) * 120.0
		if not L.masked(c) and not L._in_zone(c):
			spot = c
			break
	check(spot != Vector2.INF, "un point découvert existe")
	L.make_noise(near, 300.0)
	check(L.state == "chasse" and L.target.distance_to(L.center + (near - L.center).limit_length(L.room_r - 50.0)) < 1.0, "un bruit à portée la lance vers lui (au bord de sa chambre s'il vient d'ailleurs)")
	L.state = "rode"
	var mu: Vector2 = L.mushrooms[0]
	L.head = mu + Vector2(250, 0)
	L.make_noise(mu, 300.0)
	check(L.state == "rode", "près d'un champignon, le bruit est étouffé (portée / 4)")
	L.make_noise(mu + Vector2(400, 0), 300.0)
	check(L.state == "rode" or L.state == "chasse", "le bruit loin du champignon garde sa portée")

	print("Pas sur les temps forts")
	L.head = L.start_pos
	L.state = "rode"
	L.rings.clear()
	L.beats = 0.0
	var heard := []
	var at: Vector2 = L.center + Vector2(0, 250)
	for i in 60 * 5:
		at.x += 1.5 if int(i / 90) % 2 == 0 else -1.5
		p.position = at
		var before: int = L.rings.size()
		L.head = L.start_pos
		L.state = "rode"
		await physics_frame
		if L.rings.size() > before:
			heard.append(int(floor(L.beats)))
	var weak := heard.filter(func(b): return b % 2 == 1)
	check(heard.size() >= 3 and weak.is_empty(), "la marche s'entend sur des temps forts seulement (%d bruits, %d sur un temps faible)" % [heard.size(), weak.size()])

	print("Morsure")
	p.position = L.center + Vector2(0, 250)
	L.head = p.position + Vector2(20, 0)
	L.state = "chasse"
	L.target = p.position
	L._bite_cd = 0.0
	p.invuln = 0.0
	p.hp = 100.0
	await _frames(3)
	check(p.hp < 100.0, "au contact la larve mord")
	L.state = "rode"

	print("Le piège")
	p.position = L.center + Vector2(0, 280)
	L.trap_k = 1.0
	L.warn = -1.0
	for st in L.stalactites:
		st["fall"] = -1.0
	L.head = L.center
	L.state = "rode"
	L._roar_cd = 99.0
	L.falls = 0
	await _frames(2)
	check(L.warn < 0.0, "une larve qui rôde sans chasser ne déclenche pas le piège")
	L.state = "chasse"
	L.target = L.center + Vector2(0, 250)
	await _frames(2)
	print("    état %s, piège %.2f, annonce %.2f, tête à %d du centre" % [L.state, L.trap_k, L.warn, int(L.head.distance_to(L.center))])
	check(L.warn >= 0.0, "sous les stalactites, le piège brille")
	var stayed := true
	for i in 60 * 3:
		L.head = L.center
		L.state = "chasse" if L.state != "assomme" else L.state
		L.target = L.center + Vector2(0, 250)
		await physics_frame
		if L.falls > 0:
			break
	check(L.falls == 1 and L.state == "assomme", "la chute assomme la larve")
	check(L.trap_k < 1.0, "le piège est tombé")
	var ok := false
	for i in 60 * 9:
		await physics_frame
		if L.trap_k >= 1.0:
			ok = true
			break
	check(ok and L.stalactites[0]["fall"] < 0.0, "le piège repousse")

	print("Manquer le piège")
	L.state = "rode"
	L.timer = 0.0
	L.head = L.center + Vector2(L.room_r - 60.0, 0)
	L.target = L.head
	L._wander = 99.0
	for i in 20:
		L.segs[i % L.segs.size()] = L.head
	L.head = L.center + Vector2(0, 90)
	await _frames(1)
	L.head = L.center + Vector2(L.room_r - 60.0, 0)
	for i in L.segs.size():
		L.segs[i] = L.head
	var before: int = L.falls
	for i in 60 * 2:
		L.head = L.center + Vector2(L.room_r - 60.0, 0)
		await physics_frame
	check(L.falls == before, "loin du piège, rien ne tombe sur la larve")

	print("Le robot la finit")
	L.falls = 0
	L.leaving = false
	L.state = "rode"
	var t0 := 0
	var big := 0.0
	var last_head: Vector2 = L.head
	var went_back := false
	while not bool(game.flags.get("etage1_larve", false)) and t0 < 60 * 300:
		t0 += 1
		p.hp = 1.0e9
		if L.active:
			var inp: Dictionary = L.bot_input(p)
			p.position = m.etage_map.keep_inside(p.position + inp["move"] * 190.0 / 60.0, p.radius)
			if inp["dash"]:
				p.dash_cd = 1.5
				L.make_noise(p.position, float(L._cfg("rayon_esquive")))
			if L.state == "creuse":
				went_back = true
			big = maxf(big, L.head.distance_to(last_head))
			last_head = L.head
		await physics_frame
	check(bool(game.flags.get("etage1_larve", false)), "le drapeau etage1_larve est posé (%d s)" % int(t0 / 60))
	await _frames(3)
	check(went_back, "elle est rentrée dans son terrier en rampant avant de disparaître")
	check(big < 6.0, "la larve ne se téléporte jamais (plus grand pas %.1f px)" % big)
	check(not L.active and L.body == null, "la larve a disparu")
	check(not m.etage_map.rift_open() or etages.requirements(1).size() == 1, "les gardiens de l'étage I restent à vaincre (la larve n'est qu'une des épreuves)")
	for g in etages.value("gardiens", [], 1):
		game.flags[etages.flag(1, str(g))] = true
	check(m.etage_map.rift_open(), "gardiens et larve vaincus : la faille s'ouvre")
	await _frames(30)
	check(not L.active, "elle ne revient pas")

	m.queue_free()
	await _frames(2)
	game.reset()

	print("Surface et autres étages")
	etages.forced = 2
	var m2 = await _new_main()
	check(not m2.etage_larve.active, "pas de larve à l'étage II")
	m2.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
