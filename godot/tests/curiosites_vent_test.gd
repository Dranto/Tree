## Test des trouvailles des hauts plateaux (curiosites/plume.gd, curiosites/menhirs.gd) et de leurs détails vivants (harfang_ombre.gd, cairn des cycles de decor_plateau.gd) : place dans la région, échec (plume perdue de vue, menhir sans abri, chant éteint), résolution, état retrouvé au chargement.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_vent_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")
## Chargés après les autoloads (ils les nomment).
var Wind
var Plateau
var HarfangOmbre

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
	etages.forced = 0
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	return m


func _curio(m, id: String):
	for c in m.curiosites:
		if c.id == id:
			return c
	return null


## Rafale tenue (une rafale de 1000 s, prise à son plus fort) ou long calme : le vent tourne toujours.
func _gust(on: bool) -> void:
	var w = Wind.active
	w.cfg = w.cfg.duplicate()
	w.cfg["gust"] = 1000.0
	w.state = "rafale" if on else "calme"
	w.timer = 750.0 if on else 1000.0
	w.strength = 1.0 if on else 0.0


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	Wind = load("res://scripts/wind.gd")
	Plateau = load("res://scripts/decor_plateau.gd")
	HarfangOmbre = load("res://scripts/harfang_ombre.gd")
	game.reset()
	var m = await _new_main()
	check(Wind.active != null, "le vent des plateaux souffle")
	_places(m)
	await _plume(m)
	await _menhirs(m)
	await _details(m)
	m.queue_free()
	await _frames(2)
	m = await _new_main()
	await _restored(m)
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _places(m) -> void:
	print("Places")
	for id in ["vent_plume", "vent_menhirs"]:
		var c = _curio(m, id)
		check(c != null and c.region == "vent", "« %s » posée dans les plateaux" % id)
		if c == null:
			continue
		check(Regions.weight(c.position, "vent") > 0.9, "« %s » : dans la région" % id)
		var near := INF
		for a in m.altars:
			near = minf(near, a.position.distance_to(c.position))
		check(near > 250.0, "« %s » : loin des autels et secrets (%d px)" % [id, near])
		for h in Regions.heart_spots("vent"):
			check(h["pos"].distance_to(c.position) > float(h["zone"]) + 100.0, "« %s » : hors de la zone d'un Cœur" % id)
	var p = _curio(m, "vent_plume")
	if p != null:
		for q in p.points:
			check(Regions.weight(p.to_global(q), "vent") > 0.9, "plume : la pose %s reste dans les plateaux" % q)


func _plume(m) -> void:
	print("La plume portée")
	var c = _curio(m, "vent_plume")
	if c == null:
		return
	_gust(false)
	check(c.state == "pose" and not c.done, "fichée au sommet du cairn")
	m.player.position = c.position + Vector2(36, 8)
	await _frames(3)
	check(c.state == "vol", "le héros la touche : elle s'envole")
	await _frames(240)
	check(c.leg == 1 and c.state == "vol", "au calme, elle attend à la première pose")
	# Échec : le héros s'éloigne, la plume est perdue de vue et rentre au cairn.
	m.player.position = c.position + Vector2(900, 0)
	await _frames(int(60 * (c.LOST_TIME + 0.5)))
	check(c.state == "retour" or c.state == "pose", "perdue de vue : elle rentre")
	await _frames(120)
	check(c.state == "pose" and c.feather == Vector2.ZERO, "de retour sur le cairn")
	check(not game.flags.get("curio_vent_plume", false), "rien de résolu")
	# Réussite : on la suit, les rafales la portent jusqu'à la cache.
	m.player.position = c.position + Vector2(36, 8)
	await _frames(2)
	_gust(true)
	for i in 60 * 20:
		if c.done:
			break
		m.player.position = c.to_global(c.feather) + Vector2(30, 20)
		await physics_frame
	check(c.done and game.flags.get("curio_vent_plume", false), "suivie jusqu'au bout : la cache s'ouvre")
	check(c.state == "posee" and c.feather == c.cache(), "posée sur la dalle")
	check(game.grafts_on_ground.has("greffe_plume_portee") or game.has_graft("greffe_plume_portee"), "la greffe de la plume tombe")
	_gust(false)


func _menhirs(m) -> void:
	print("Les menhirs percés")
	var c = _curio(m, "vent_menhirs")
	if c == null:
		return
	check(c.stones.size() == 3, "trois menhirs")
	var w = Wind.active
	var dir: Vector2 = w.dir
	var behind := func(i: int) -> Vector2: return c.position + c.stones[i]["pos"] + dir * 60.0
	# Échec : en rafale, mais pas à l'abri.
	_gust(true)
	m.player.position = c.position + c.stones[0]["pos"] - dir * 70.0
	await _frames(10)
	check(c.singing() == 0, "en plein vent : aucun menhir ne chante")
	# À l'abri au calme : rien non plus.
	_gust(false)
	m.player.position = behind.call(0)
	await _frames(10)
	check(c.singing() == 0, "à l'abri, au calme : silence")
	# À l'abri pendant la rafale : il chante, et la rafale ne pousse pas.
	_gust(true)
	var before: Vector2 = m.player.position
	await _frames(20)
	check(c.stones[0]["hum"] > 0.0 and c.singing() == 1, "à l'abri pendant une rafale : le premier chante")
	check(m.player.position.distance_to(before) < 3.0, "à l'abri, la rafale ne pousse pas (%.1f px)" % m.player.position.distance_to(before))
	# Le chant s'éteint : il faut les trois ensemble.
	c.stones[0]["hum"] = 0.02
	m.player.position = c.position + Vector2(0, 300)
	_gust(false)
	await _frames(5)
	check(c.singing() == 0 and not c.done, "le chant s'éteint : rien de résolu")
	for i in 3:
		_gust(false)
		m.player.position = behind.call(i)
		await _frames(3)
		_gust(true)
		await _frames(6)
	check(c.done and game.flags.get("curio_vent_menhirs", false), "les trois ensemble : le nid se découvre")
	check(game.grafts_on_ground.has("greffe_nid_harfang") or game.has_graft("greffe_nid_harfang"), "la greffe du nid tombe")
	_gust(false)
	await _frames(120)
	check(c.reveal >= 1.0, "la cendre est partie")


func _details(m) -> void:
	print("Détails vivants")
	var ombre = null
	var cairn = null
	for n in m.flora.get_children():
		if n.get_script() == HarfangOmbre:
			ombre = n
	for t in m.flora.trees:
		if t.get_script() == Plateau.CairnCycles:
			cairn = t
	check(ombre != null, "l'ombre du Harfang est posée")
	check(cairn != null and cairn.stones() == Plateau.CairnCycles.BASE, "le cairn des cycles : %d pierres au premier cycle" % (cairn.stones() if cairn != null else -1))
	if cairn != null:
		cairn.cycle = 4
		check(cairn.stones() == Plateau.CairnCycles.BASE + 3, "une pierre de plus par cycle")
		check(Regions.weight(cairn.position, "vent") > 0.9, "le cairn est dans les plateaux")
	if ombre == null:
		return
	m.player.position = Regions.center("vent") + Vector2(0, -500)
	check(ombre.allowed(), "dans les plateaux, Harfang vivant : l'ombre peut passer")
	ombre.start()
	var p0: Vector2 = ombre.position_now()
	await _frames(30)
	check(ombre.pass_t > 0.0 and ombre.position_now().distance_to(p0) > 100.0, "elle glisse dans le sens du vent")
	await _frames(int(60 * ombre.pass_len) + 5)
	check(ombre.pass_t < 0.0, "puis elle s'en va")
	game.flags["vent_boss_vaincu"] = true
	check(not ombre.allowed(), "Harfang vaincu : plus d'ombre")
	game.flags.erase("vent_boss_vaincu")


func _restored(m) -> void:
	print("Chargement")
	var p = _curio(m, "vent_plume")
	var c = _curio(m, "vent_menhirs")
	await _frames(2)
	check(p != null and p.done and p.state == "posee" and p.open >= 1.0, "plume : retrouvée posée, cache ouverte")
	check(c != null and c.done and c.reveal >= 1.0, "menhirs : nid retrouvé découvert")
