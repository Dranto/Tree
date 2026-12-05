## Test de l'épreuve de la Remontée de sève (jalon 15 P3, scripts/etage_remontee.gd) : montée à l'étage III
## tant que son drapeau manque, étage pas fait avant, goutte prise au départ, perdue dans l'eau (jamais en
## esquive) et rendue au départ du tronçon, tronçon suivant au puits, versée à la faille seulement à marée
## haute, drapeau posé, faille ouverte, épreuve démontée ; plus d'épreuve quand le drapeau est posé.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_remontee_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var etages
var Maree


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


func _spawn() -> Node:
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
	Maree = load("res://scripts/etage_maree.gd")
	etages.forced = 3
	var m = await _spawn()
	var em = m.etage_map
	var tr = em.trial
	var law = Maree.law()
	check(etages.requirements(3).has("remontee"), "l'étage III demande l'épreuve")
	check(tr != null and is_instance_valid(tr) and tr.ready_ok and tr.halts.size() == 2, "épreuve montée : départ et puits")
	check(not etages.done(3) and not em.rift_open(), "l'étage n'est pas fait, la faille est fermée")
	check(str(tr.halts[0]) == str(Maree.law().shapes.filter(func(s): return s.get("main", false) and s["room"] == "vent")[0]["pos"]), "la goutte attend sur la grande île du vent (chambre sans gardien)")
	if tr != null and law != null:
		await _play(m, em, tr, law)
	m.queue_free()
	await _frames(2)
	# Drapeau déjà posé : plus d'épreuve.
	game.reset()
	etages.forced = 3
	m = await _spawn()
	game.flags[etages.flag(3, "remontee")] = true
	m.etage_map.go_to(0)
	await _frames(2)
	m.etage_map.go_to(3)
	await _frames(3)
	check(m.etage_map.trial == null, "drapeau posé : l'épreuve n'est plus montée")
	_others_done()
	check(etages.done(3) and m.etage_map.rift_open(), "épreuve et gardiens faits : la faille est ouverte")
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


## Les gardiens de l'étage III et ceux des étages d'au-dessus sont vaincus (la faille demande tout le chemin).
func _others_done() -> void:
	for k in range(1, 4):
		for id in etages.requirements(k):
			if not (k == 3 and str(id) == "remontee"):
				game.flags[etages.flag(k, str(id))] = true


func _wet_point(em, law) -> Vector2:
	var c: Vector2 = em.room("vent")["pos"]
	for i in 400:
		var p: Vector2 = c + Vector2.from_angle(i * 2.4) * (60.0 + (i % 11) * 22.0)
		if em.keep_inside(p, 0.0) == p and Maree.flooded(p) and Maree.depth(p) > 0.1:
			return p
	return Vector2.INF


func _play(m, em, tr, law) -> void:
	var p = m.player
	law.fixed = 1.0
	await _frames(2)
	print("Prendre la goutte")
	p.position = tr.halts[1]
	await _frames(5)
	check(tr.state == "attend", "loin de la goutte, elle attend")
	p.position = tr.drop
	await _frames(3)
	check(tr.state == "portee", "la goutte est prise en la touchant")
	print("Dans l'eau")
	var wet := _wet_point(em, law)
	check(wet != Vector2.INF, "un point noyé existe dans la chambre de départ (vent)")
	p.position = wet
	for i in 20:
		p.dash_time = 0.2
		await _frames(1)
		p.position = wet
	check(tr.state == "portee", "en esquive, l'eau ne fait pas tomber la goutte")
	p.dash_time = 0.0
	var hp0: float = p.hp
	for i in 60:
		p.position = wet
		await _frames(1)
		if tr.state != "portee":
			break
	check(tr.state == "attend" and tr.lost_count == 1, "restée dans l'eau, la goutte tombe")
	check(tr.drop == tr.halts[0] and p.hp >= hp0, "elle revient au départ du tronçon, sans dégâts")
	print("Tronçon du puits")
	p.position = tr.drop
	await _frames(3)
	check(tr.state == "portee", "reprise au départ")
	p.position = tr.halts[1]
	await _frames(3)
	check(tr.halt_i == 1, "la grande île du puits devient le départ du tronçon")
	var wet2 := _wet_point(em, law)
	p.position = wet2
	for i in 60:
		p.position = wet2
		await _frames(1)
		if tr.state != "portee":
			break
	check(tr.state == "attend" and tr.drop == tr.halts[1], "tombée après l'étape : retour à l'île du puits")
	p.position = tr.drop
	await _frames(3)
	check(tr.state == "portee", "reprise à l'île du puits")
	# Mort en portant la goutte : main.player_died fait renaître le héros dans la même image (vie
	# pleine, posé à l'arrivée) ; la goutte ne voyage pas avec lui.
	m.player_died()
	await _frames(3)
	check(tr.state == "attend" and tr.drop == tr.halts[1], "mort en la portant : la goutte retombe à l'île du puits")
	p.position = tr.drop
	await _frames(3)
	check(tr.state == "portee", "reprise après la mort")
	print("Faille")
	law.fixed = 0.0
	await _frames(3)
	p.position = em.rift_point()
	await _frames(40)
	check(tr.state == "portee" and not bool(game.flags.get(etages.flag(3, "remontee"), false)), "marée basse : la faille ne boit pas")
	law.fixed = 1.0
	await _frames(3)
	p.position = em.rift_point()
	await _frames(5)
	check(tr.state == "versee", "marée haute : la goutte est versée")
	await _frames(120)
	check(bool(game.flags.get(etages.flag(3, "remontee"), false)), "drapeau etage3_remontee posé")
	check(not etages.done(3) or etages.requirements(3).size() == 1, "l'épreuve ne suffit pas quand l'étage a des gardiens")
	check(not em.rift_open() or etages.requirements(3).size() == 1, "la faille attend les gardiens")
	_others_done()
	check(etages.done(3) and em.rift_open(), "épreuve et gardiens faits : étage fait, faille ouverte")
	await _frames(2)
	check(em.trial == null or not is_instance_valid(em.trial) or em.trial.is_queued_for_deletion(), "l'épreuve se démonte")
