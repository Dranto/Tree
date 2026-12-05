## Scénario « fletris_vie » du banc visuel (runner.gd) : les Flétris de décor hors combat (fletris_vie.gd) ; un Cœur de Ronce sans eux, puis deux porteurs de cendre (l'un en route, chargé, l'autre qui dépose au pied du Cœur), trois fidèles inclinés vers l'arène de la Mère-Ronce, deux rongeurs à la lisière d'une terre ravivée. Tout est figé.
extends RefCounted

var r
var main
var fv


func run(runner) -> void:
	r = runner
	main = r.main
	main.autotest = false
	main.spawn_timer = 1.0e9
	var p = main.player
	p.set_physics_process(false)
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	fv = main.fletris_vie
	fv.set_process(false)
	fv.clear()
	var h = main.region_hearts["ronce"][0]
	h.set_physics_process(false)
	var at: Vector2 = h.center + Vector2(40, 250)
	await _shot_at("fletris_vie_avant", at, h.center)
	# Porteurs : l'un arrive chargé, l'autre se penche et dépose sa cendre au pied du Cœur.
	var a = fv.place("fletri", "porteur", h.center + Vector2(-190, 90), h.center, h)
	a.walk = 1.1
	a.moving = 1.0
	var b = fv.place("cendreux", "porteur", h.center + Vector2(float(h.body_radius) + 22.0, 26), h.center, h)
	b.phase = "pose"
	b.bow = 0.95
	b.carry = 0.0
	var c = fv.place("fletri", "porteur", h.center + Vector2(150, 150), h.center + Vector2(320, 260), h)
	c.phase = "ramasse"
	c.bow = 0.8
	c.carry = 0.0
	await _shot_at("fletris_vie_porteurs", at, h.center)
	fv.clear()
	# Fidèles : tournés vers l'arène de la Mère-Ronce, à divers moments de leur révérence.
	var arena = main.arenas["ronce"]
	var toward: Vector2 = (arena.center - h.center).normalized()
	var hero: Vector2 = arena.center - toward * (float(arena.radius) + 380.0)
	var side := toward.orthogonal()
	var bows := [0.0, 0.55, 1.0]
	for i in 3:
		var pos: Vector2 = hero + toward * 150.0 + side * (float(i) - 1.0) * 120.0 + toward * absf(float(i) - 1.0) * -30.0
		var v = fv.place("fletri" if i != 1 else "cendreux", "fidele", pos, arena.center)
		v.bow = bows[i]
	await _shot_at("fletris_vie_fideles", hero + Vector2(0, 60), arena.center)
	fv.clear()
	# Rongeurs : sur la terre morte, au bord d'une terre ravivée (une tache de vie peinte ici, comme
	# autour d'un Cœur purifié), tournés vers elle.
	var patch: Vector2 = h.center + Vector2(-520, 420)
	main.ground.paint(patch, 230.0, 1.0)
	main.ground.refresh_area(Rect2(patch - Vector2(400, 400), Vector2(800, 800)))
	var live: Vector2 = patch + Vector2(170, 0)
	while main.ground.life_at(live + Vector2(10, 0)) > 0.55:
		live.x += 10.0
	var dead: Vector2 = live + Vector2(20, 0)
	while main.ground.life_at(dead) > 0.25:
		dead.x += 10.0
	var r1 = fv.place("fletri", "rongeur", dead + Vector2(4, -40), live + Vector2(0, -50))
	r1.bow = 0.85
	var r2 = fv.place("cendreux", "rongeur", dead + Vector2(16, 70), live + Vector2(0, 80))
	r2.bow = 0.6
	await _shot_at("fletris_vie_rongeurs", dead + Vector2(260, 20), dead)


func _shot_at(shot_name: String, pos: Vector2, look: Vector2) -> void:
	var p = main.player
	p.position = pos
	p.aim = (look - pos).normalized()
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	await r._frames(4)
	for v in fv.list:
		fv._show(v, 1.0)
		v.queue_redraw()
	await r._frames(4)
	await r._shot(shot_name, "jeu")
