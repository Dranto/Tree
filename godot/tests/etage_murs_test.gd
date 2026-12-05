## Test de la loi des galeries (étage II, scripts/etage_murs.gd, autoload « Murs ») : portes et haies tirées à chaque mesure, carte toujours connexe sur 200 mesures, annonce avant le changement, poussée hors d'une porte qui se ferme, contournement à la souris (Murs.steer), décor propre à chaque chambre (etage_galeries_chambres.gd, loin des haies) et loi absente hors de l'étage II.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_murs_test.gd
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


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	murs = root.get_node("Murs")
	var m = await _new_main(2)
	await _shapes(m)
	_connexity(m)
	await _announce(m)
	await _push(m)
	await _steer(m)
	_holds(m)
	_chambres(m)
	m.queue_free()
	await _frames(2)
	game.reset()
	await _elsewhere()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _shapes(m) -> void:
	print("Portes et haies de l'étage II")
	check(m.etage_map.built == 2 and murs.active(), "la loi tient l'étage II")
	check(murs.gates.size() == m.etage_map.corridors.size(), "une porte par couloir (%d)" % murs.gates.size())
	check(murs.hedges.size() == 6, "une haie par chambre")
	var inside := true
	for g in murs.gates:
		inside = inside and m.etage_map._inside(g["mid"], 0.0)
	check(inside, "chaque porte est dans son couloir")
	var hedges_ok := true
	for h in murs.hedges:
		var rm: Dictionary = m.etage_map.rooms[h["room"]]
		# La haie s'arrête avant le centre : on fait toujours le tour par le milieu.
		hedges_ok = hedges_ok and h["b"].distance_to(rm["pos"]) > murs.HALF + m.player.radius * 2.0
	check(hedges_ok, "les haies laissent le centre des chambres libre")
	await _frames(1)


func _connexity(m) -> void:
	print("Connexité sur 200 mesures")
	var ok := true
	var shut_total := 0
	var changes := 0
	var prev: Array = []
	for i in 200:
		var s: Array = murs.state_at(i)
		ok = ok and murs.connected(s[0])
		for c in s[0]:
			shut_total += 1 if c else 0
		if not prev.is_empty() and prev != s[0]:
			changes += 1
		prev = s[0]
	check(ok, "le puits et les six chambres restent reliés à chaque mesure")
	check(shut_total > 200 * 2, "des portes se ferment vraiment (%.1f par mesure)" % (shut_total / 200.0))
	check(changes > 150, "les portes changent d'une mesure à l'autre (%d fois sur 199)" % changes)
	check(murs.state_at(17) == murs.state_at(17), "un état est reproductible")
	# Chemin du landing à la faille et à chaque chambre, porte par porte, sur ces 200 mesures.
	var reach := true
	for i in 200:
		murs.closed = murs.state_at(i)[0]
		murs.hedge_up = murs.state_at(i)[1]
		murs.settle()
		for rm in m.etage_map.rooms:
			var pts: PackedVector2Array = murs.path(m.etage_map.landing(), rm["pos"])
			var at: Vector2 = m.etage_map.landing()
			for p in pts:
				reach = reach and not murs.blocked(at, p)
				at = p
			reach = reach and at.distance_to(rm["pos"]) < 1.0
	check(reach, "un chemin ouvert mène du landing à chaque salle (200 mesures)")


func _announce(m) -> void:
	print("Annonce et mesure")
	murs.manual = true
	murs.beats = 0.0
	murs.measure = -1
	murs.advance(0.0)
	var fired := [0]
	var cb := func(_n): fired[0] += 1
	murs.changed.connect(cb)
	# Une porte qui va changer frémit pendant les deux derniers temps, pas avant.
	var changing := -1
	for i in murs.gates.size():
		if murs.closed[i] != murs.next_closed[i]:
			changing = i
			break
	check(changing >= 0, "au moins une porte change à la mesure suivante")
	murs.advance(murs.BEAT * 5.0)
	check(murs.warning(changing) == 0.0, "rien ne frémit au 5e temps")
	murs.advance(murs.BEAT * 1.5)
	check(murs.warning(changing) > 0.0, "la porte frémit au 7e temps (annonce)")
	murs.advance(murs.BEAT * 1.6)
	check(murs.measure == 1 and fired[0] == 1, "la mesure suivante commence après 8 temps (signal changed)")
	murs.changed.disconnect(cb)


func _push(m) -> void:
	print("Poussée hors d'une porte qui se ferme")
	var map = m.etage_map
	murs.closed.fill(false)
	murs.hedge_up.fill(false)
	murs.settle()
	var g: Dictionary = murs.gates[0]
	m.player.position = g["mid"] + g["dir"] * 6.0
	await _frames(2)
	check(m.player.position.distance_to(g["mid"]) < 20.0, "porte ouverte : on passe")
	var hp: float = game.hp if game.get("hp") != null else 0.0
	murs.closed[0] = true
	for i in 40:
		await physics_frame
	var off: float = (m.player.position - g["mid"]).dot(g["dir"])
	check(absf(off) >= murs.HALF + m.player.radius - 1.0, "le héros est poussé hors de la porte (%.0f px)" % off)
	check(off > 0.0, "du côté où il était")
	check(game.get("hp") == null or game.hp == hp, "sans dégâts")
	# Porte fermée : on ne la traverse pas, même en marchant droit dessus.
	m.player.position = g["mid"] + g["dir"] * (murs.HALF + 30.0)
	for i in 60:
		m.player.position = map.keep_inside(m.player.position - g["dir"] * 8.0, m.player.radius)
	check((m.player.position - g["mid"]).dot(g["dir"]) > 0.0, "une porte fermée ne se traverse pas")
	check(murs.blocked(g["a"], g["b"]), "blocked() voit la porte fermée")
	check(not murs.open(0), "open() la dit fermée")


func _steer(m) -> void:
	print("Contournement à la souris")
	var map = m.etage_map
	# Ferme le rayon puits → première chambre : la souris passe par une voisine.
	murs.closed.fill(false)
	murs.hedge_up.fill(false)
	var target := -1
	for i in murs.gates.size():
		if murs.ends[i][0] == 0:
			target = i
			break
	murs.closed[target] = true
	murs.settle()
	var room_i: int = murs.ends[target][1]
	var goal: Vector2 = map.rooms[room_i]["pos"]
	m.player.position = map.landing()
	await _frames(1)
	var pts: PackedVector2Array = murs.path(m.player.position, goal)
	check(pts.size() >= 2, "le chemin fait un détour (%d points)" % pts.size())
	# Marche du mode « moba » : on suit steer() jusqu'à la chambre.
	var p: Vector2 = m.player.position
	var arrived := false
	for i in 2400:
		var to: Vector2 = murs.steer(p, goal)
		p = map.keep_inside(p + (to - p).limit_length(6.0), m.player.radius)
		if p.distance_to(goal) < 20.0:
			arrived = true
			break
	check(arrived, "le héros arrive dans la chambre derrière la porte fermée")


func _elsewhere() -> void:
	print("Hors de l'étage II")
	var m = await _new_main(1)
	check(not murs.active(), "pas de murs à l'étage I")
	check(murs.open(0) and not murs.blocked(Vector2.ZERO, Vector2(5000, 0)), "tout est ouvert")
	check(murs.path(Vector2.ZERO, Vector2(10, 0)) == PackedVector2Array([Vector2(10, 0)]), "path() va droit")
	m.queue_free()
	await _frames(2)
	game.reset()


func _holds(m) -> void:
	print("Portes tenues par un gardien, passages d'une chambre")
	var map = m.etage_map
	var ps: Array = murs.passages("puits")
	check(ps.size() == 6, "le puits a six passages (%d)" % ps.size())
	var ch: Array = murs.passages(map.rooms[1]["id"])
	check(ch.size() == 3, "une chambre a trois passages (%d)" % ch.size())
	# Fermer tous les rayons : le dernier est refusé tant que l'anneau ne relie pas tout.
	murs.release_all()
	var ok := true
	for p in ps:
		murs.hold(p["index"], true, 4)
	ok = murs.connected(murs.closed)
	check(ok, "les portes tenues fermées gardent la carte reliée")
	var shut := 0
	for p in ps:
		shut += 1 if murs.closed[p["index"]] else 0
	check(shut >= 1 and shut <= 5, "fermetures tenues prises tant que la carte reste reliée (%d/6)" % shut)
	murs.release_all()
	var i: int = ps[0]["index"]
	murs.hold(i, false, 2)
	var m0: int = murs.measure
	var open_ok := true
	for k in 2:
		murs.measure = -1
		murs.beats = float((m0 + k) * murs.temps) + 0.1
		murs.advance(0.0)
		open_ok = open_ok and not murs.closed[i]
	check(open_ok, "une porte tenue ouverte le reste deux mesures")
	murs.release_all()
	check(murs.holds.is_empty(), "release_all relâche tout")


func _chambres(m) -> void:
	print("Décor propre à chaque chambre")
	var C = load("res://scripts/etage_galeries_chambres.gd")
	var map = m.etage_map
	var objets: Array = murs.art.objets
	var per := {}
	var own := {}
	for o in objets:
		per[o.region] = int(per.get(o.region, 0)) + 1
		if o.kind == C.OBJET[o.region]:
			own[o.region] = true
	var all_ok := true
	for rm in map.rooms:
		var reg := str(rm["region"])
		if reg != "":
			all_ok = all_ok and int(per.get(reg, 0)) >= 5 and own.has(reg)
	check(all_ok, "chaque chambre a ses objets et celui de sa région (%s, %s)" % [str(per), str(own.keys())])
	var clear := true
	for o in objets:
		var b: Rect2 = C.BOX[o.kind]
		var mine := Rect2(o.position + b.position, b.size).grow(-b.size.x * 0.12)
		for h in murs.hedges:
			var len: float = h["a"].distance_to(h["b"])
			for k in int(len / 20.0) + 1:
				var q: Vector2 = h["a"].lerp(h["b"], minf(1.0, k * 20.0 / len))
				if mine.intersects(Rect2(q + Vector2(-26, -118), Vector2(52, 132))):
					clear = false
		clear = clear and map.keep_inside(o.position, 0.0).distance_to(o.position) < 0.5
	check(clear, "aucun objet sur une haie ni hors des chambres")
	var flora = m.flora
	var in_flora := true
	for o in objets:
		in_flora = in_flora and flora.trees.has(o)
	check(in_flora and objets.size() > 30, "objets triés avec le décor (%d)" % objets.size())
