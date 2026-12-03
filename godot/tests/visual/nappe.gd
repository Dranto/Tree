## Scénario « nappe » du banc visuel (runner.gd) : l'étage III « La nappe » (jalon 15 T, etage_maree.gd,
## etage_nappe.gd) à marée haute, à mi-marée et à marée basse, dans une chambre, au pied du puits et
## dans un couloir ; le héros dans l'eau (cernes) et sur un îlot ; la goutte de la remontée de sève. Marée et rides figées.
extends RefCounted

var r
var main


func run(runner) -> void:
	r = runner
	main = runner.main
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.spawn_paused = true
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	var p = main.player
	p.set_physics_process(false)
	Game.flags[Etages.WELL_OPEN] = true
	# Arrivé à l'étage III, le héros a vaincu les gardiens de l'étage I (la faille reste ouverte comme avant eux).
	for g in Etages.value("gardiens", [], 1):
		Game.flags[Etages.flag(1, str(g))] = true
	var em = main.etage_map
	em.go_to(3)
	# Les gardiens de la nappe (V3) dorment dans leur chambre : endormis, ils font partie du décor.
	for a in em.arenas:
		a.keep_asleep = true
	main.screen_fx.fade(Color(0, 0, 0), 0.0, 0.0, 0.01)
	await r._frames(4)
	var law = Maree.law()
	if law == null:
		push_error("VISUEL nappe : pas de marée à l'étage III")
		return
	for i in 240:
		if law.baked() and law.get_children().all(func(c): return not c.has_method("baked") or c.baked()):
			break
		await r._frames(1)
	var seve: Dictionary = em.room("seve")
	var ronce: Dictionary = em.room("ronce")
	var island := _main_island(law, "seve")
	var wet: Vector2 = seve["pos"] + (em.ORIGIN - seve["pos"]).normalized() * 40.0 + Vector2(90, 120)
	await _shot("nappe_haute", law, 1.0, wet, [wet + Vector2(-140, 40)])
	await _shot("nappe_mi", law, 0.5, wet, [])
	await _shot("nappe_basse", law, 0.0, island + Vector2(30, 0), [])
	await _shot("nappe_ronce", law, 0.85, _main_island(law, "ronce") + Vector2(0, 150), [ronce["pos"] + Vector2(-200, 60)])
	await _shot("nappe_puits", law, 0.7, em.landing(), [em.landing() + Vector2(260, 120)])
	var mid: Vector2 = em.ORIGIN.lerp(em.room("spore")["pos"], 0.5)
	await _shot("nappe_couloir", law, 1.0, mid, [])
	# Épreuve de la remontée de sève (etage_remontee.gd) : la goutte qui attend sur la grande île du départ.
	var trial = em.trial
	if trial != null and trial.state == "portee":
		trial._lose(main.player.position, false)
	var depart := _main_island(law, "vent")
	await _shot("remontee_depart", law, 0.9, depart + Vector2(-150, 110), [])


func _main_island(law, room: String) -> Vector2:
	for s in law.shapes:
		if s.get("main", false) and s["room"] == room:
			return s["pos"]
	return main.etage_map.ORIGIN


func _shot(name: String, law, level: float, at: Vector2, drops: Array) -> void:
	law.fixed = level
	law.ripples = []
	law._hero_ring = 1.0e9
	for d in drops:
		law.add_ripple(d, 0.8)
		law.ripples[-1]["age"] = 0.7
	var p = main.player
	p.position = at
	p.aim = Vector2.RIGHT
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	await r._frames(8)
	await r._shot(name, "jeu")
