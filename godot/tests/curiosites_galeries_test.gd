## Test des trouvailles des galeries (étage II, curiosites/seizieme.gd, curiosites/fouisseur.gd) et de leurs détails (etage_galeries.gd) : place hors des chambres des gardiens et de l'épreuve, niche fermée qui retient le héros, note deux temps avant la seizième mesure et porte ouverte une mesure, bête qui file de trou en trou jusqu'au nid et retourne à son premier terrier quand on la perd, récompense une seule fois, terriers qui soufflent quand une porte claque, racines qui fleurissent après la Greffe tenue, état retrouvé au chargement.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_galeries_test.gd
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


func _new_main():
	etages.forced = 2
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	murs.manual = true
	return m


func _find(m, id: String):
	for c in m.etage_map.curiosites:
		if is_instance_valid(c) and c.id == id:
			return c
	return null


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	murs = root.get_node("Murs")
	game.reset()
	var m = await _new_main()
	_place(m)
	await _seizieme(m)
	await _fouisseur(m)
	await _details(m)
	m.queue_free()
	await _frames(2)
	await _reload()
	murs.manual = false
	etages.forced = 0
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _place(m) -> void:
	print("Place")
	var em = m.etage_map
	var busy := ["ronce", "vent", "racine"]
	for id in ["etage2_seizieme", "etage2_fouisseur"]:
		var c = _find(m, id)
		check(c != null and c.etage == 2, "« %s » posée à l'étage II" % id)
		if c == null:
			continue
		check(em._inside(c.position, 20.0), "« %s » dans une salle" % id)
		var far := true
		for b in busy:
			far = far and c.position.distance_to(em.room(b)["pos"]) > em.room(b)["r"] + 100.0
		check(far, "« %s » hors des chambres des gardiens et de l'épreuve" % id)
	var s = _find(m, "etage2_seizieme")
	if s != null:
		var rm: Dictionary = em.room("seve")
		check(s.position.distance_to(rm["pos"]) + s.radius() + 16.0 < rm["r"], "la niche tient dans la chambre")
		check(s.door_dir.dot((rm["pos"] - s.position).normalized()) > 0.99, "la porte regarde le centre de la chambre")
		var clear := true
		for h in murs.hedges:
			clear = clear and Geometry2D.get_closest_point_to_segment(s.position, h["a"], h["b"]).distance_to(s.position) > s.radius() + 60.0
		check(clear, "la niche n'est pas sur une haie de racines")
	var f = _find(m, "etage2_fouisseur")
	if f != null:
		check(f.holes.size() == 10, "dix trous, le nid compris (%d)" % f.holes.size())
		var ok := true
		for h in f.holes:
			ok = ok and em._inside(f.position + h, 12.0)
		check(ok, "chaque trou est dans une salle ou un couloir")
		check(f.nest().distance_to(Vector2.ZERO) > 1500.0, "le nid est loin du premier terrier (%d px)" % int(f.nest().length()))


## Avance la loi des murs jusqu'au temps « beat » de la mesure m.
func _to(m: int, beat: float) -> void:
	var want: float = m * murs.temps + beat
	if want > murs.beats:
		murs.advance((want - murs.beats) * murs.BEAT)


func _seizieme(m) -> void:
	print("Porte de la seizième mesure")
	var c = _find(m, "etage2_seizieme")
	if c == null:
		return
	var p = m.player
	check(c.opens_at(15) and c.opens_at(31) and not c.opens_at(14) and not c.opens_at(16), "elle s'ouvre une mesure sur seize")
	# Au début d'un cycle, la porte est fermée : le héros ne peut pas entrer.
	_to(16 * (floori(murs.measure / 16.0) + 1), 0.5)
	await _frames(40)
	check(c.k > 0.9 and not c.passable(), "porte fermée en dehors de la seizième mesure")
	check(c.lit() == 1, "un seul nœud allumé à la première mesure")
	p.position = c.position + c.door_dir * (c.radius() + 50.0)
	await _frames(2)
	for i in 30:
		p.position -= c.door_dir * 4.0
		await physics_frame
	check(p.position.distance_to(c.position) > c.radius() and not c.inside, "porte fermée : le héros reste dehors")
	p.position = c.position
	await _frames(2)
	check(p.position.distance_to(c.position) > c.radius(), "posé au milieu, il est rendu dehors")
	check(not c.done, "rien n'est pris")
	# Deux temps avant la seizième : la note.
	var cyc: int = floori(murs.measure / 16.0) * 16
	_to(cyc + 14, 5.0)
	await _frames(3)
	check(c._rung != cyc + 15, "pas de note avant les deux derniers temps")
	check(c.lit() == 15, "quinze nœuds allumés à la quinzième mesure")
	_to(cyc + 14, 6.2)
	await _frames(3)
	check(c._rung == cyc + 15, "la note sonne deux temps avant l'ouverture")
	check(c.k > 0.9, "la porte est encore fermée pendant la note")
	# La seizième mesure : la porte s'ouvre.
	_to(cyc + 15, 0.2)
	await _frames(40)
	check(c.passable() and c.k < 0.05, "la seizième mesure : la porte s'ouvre")
	var pts: int = game.points
	p.position = c.position + c.door_dir * (c.radius() + 50.0)
	await _frames(2)
	for i in 40:
		p.position -= c.door_dir * 3.0
		await physics_frame
	check(c.inside, "par la porte ouverte, il entre dans la niche")
	await _frames(5)
	check(c.done and game.flags.get("curio_etage2_seizieme", false), "le bourgeon pris : résolue")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_seizieme") or game.has_graft("greffe_seizieme"), "la greffe tombe")
	# Après : la porte reste ouverte même hors de la seizième mesure.
	_to(cyc + 18, 1.0)
	await _frames(40)
	check(c.passable() and c.k < 0.05, "résolue : la porte reste ouverte")
	p.position = c.position + c.door_dir * (c.radius() + 60.0)
	await _frames(2)


func _fouisseur(m) -> void:
	print("Le Fouisseur")
	var f = _find(m, "etage2_fouisseur")
	if f == null:
		return
	var p = m.player
	var home: Vector2 = f.position
	p.position = home + Vector2(0, -600)
	p.position = m.etage_map.keep_inside(p.position, 14.0)
	await _frames(5)
	check(f.state == "cache", "loin du héros, elle reste au fond de son terrier")
	await _approach(m, f, 0)
	check(f.state == "guette" and f.at_hole == 0, "le héros approche : elle sort et guette")
	# Il la suit sur trois trous.
	for i in 3:
		await _chase(m, f, i)
	check(f.at_hole == 3 and f.state == "guette", "suivie de trou en trou (trou %d)" % f.at_hole)
	check(not f.ridge.is_empty(), "elle laisse une galerie de terre fraîche")
	# Perdue : il s'en va loin plus de huit secondes.
	p.position = m.etage_map.room("aube")["pos"]
	await _frames(int(60 * 9.0))
	check(f.at_hole == 0 and f.state == "cache", "perdue, elle retourne à son premier terrier")
	# Il recommence et la suit jusqu'au bout.
	await _approach(m, f, 0)
	var pts: int = game.points
	var last: int = f.holes.size() - 1
	for i in last:
		await _chase(m, f, i)
	check(f.at_hole == last and f.state == "nid", "elle arrive à son nid")
	check(not f.done, "pas encore de greffe tant qu'il n'est pas au nid")
	p.position = f.global_position + f.nest() + Vector2(0, 90)
	await _frames(4)
	check(f.done and game.flags.get("curio_etage2_fouisseur", false), "au nid : résolue")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_fouisseur") or game.has_graft("greffe_fouisseur"), "la greffe tombe")
	check(f.state == "dort", "elle s'endort au nid")


## Le héros arrive à 250 px du trou i, du côté du trou d'avant ; elle sort.
func _approach(m, f, i: int) -> void:
	var hole: Vector2 = f.global_position + f.holes[i]
	var from: Vector2 = f.global_position + (f.holes[i - 1] if i > 0 else f.holes[0] + Vector2(0, -300))
	m.player.position = hole + (from - hole).normalized() * 250.0
	for k in 120:
		await physics_frame
		if f.state == "guette" or f.state == "nid":
			return


## La bête guette au trou i ; le héros s'approche, elle file au trou i + 1 et y ressort.
func _chase(m, f, i: int) -> void:
	var hole: Vector2 = f.global_position + f.holes[i]
	m.player.position = hole + Vector2(0, 120)
	for k in 600:
		await physics_frame
		if f.at_hole == i + 1 and (f.state == "guette" or f.state == "nid"):
			break
	await _approach(m, f, i + 1)


func _details(m) -> void:
	print("Détails : terriers, racines en fleur")
	var art = murs.art
	check(art != null and art.burrows.size() >= 12, "des terriers près des portes (%d)" % (art.burrows.size() if art != null else 0))
	if art == null:
		return
	var ok := true
	for b in art.burrows:
		ok = ok and m.etage_map._inside(b["pos"], 12.0)
	check(ok, "chaque terrier est dans un couloir")
	var g: int = art.burrows[0]["gate"]
	m.player.position = murs.gates[g]["mid"] + murs.gates[g]["dir"] * 200.0
	art.puffs.clear()
	art._k_prev[g] = 0.5
	murs.k_gate[g] = 1.0
	art._live_details()
	check(not art.puffs.is_empty(), "une porte claque : ses terriers soufflent")
	await _frames(int(60 * (art.PUFF + 0.3)))
	check(art.puffs.is_empty(), "le souffle retombe")
	check(not art.bloom, "pas de fleurs avant la Greffe tenue")
	game.flags["etage2_greffe"] = true
	await _frames(3)
	check(art.bloom, "la Greffe tenue : les racines fleurissent")


func _reload() -> void:
	print("Chargement")
	# Une partie chargée (save_game.gd) : les drapeaux d'abord, puis la carte de l'étage remontée.
	var saved: Dictionary = game.flags.duplicate()
	var pts0: int = game.points
	var m2 = await _new_main()
	game.flags.merge(saved, true)
	game.points = pts0
	m2.etage_map.build(2)
	await _frames(3)
	var s = _find(m2, "etage2_seizieme")
	var f = _find(m2, "etage2_fouisseur")
	check(s != null and s.done and s.k == 0.0 and s.passable(), "niche retrouvée ouverte")
	check(f != null and f.done and f.state == "dort", "Fouisseur retrouvé endormi au nid")
	check(murs.art != null and murs.art.bloom, "racines retrouvées en fleur")
	var pts: int = game.points
	await _frames(10)
	check(game.points == pts, "pas de seconde récompense")
	m2.queue_free()
	await _frames(3)
