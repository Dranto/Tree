## Scénario « arbre_monde » du banc visuel (runner.gd) : l'Arbre-Monde au centre de la Graine à ses cinq stades (souche fendue, trois pousses, tige après la Flétrissure, arbre entier après la vraie fin, dépouillé au cycle suivant), vu du sud du sanctuaire. Tout est figé.
extends RefCounted

var r
var main


func run(runner) -> void:
	r = runner
	main = r.main
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.player.set_physics_process(false)
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	var am = main.arbre_monde
	am.set_physics_process(false)
	var at: Vector2 = main.sanctuary("graine").position
	await _shot_at("arbre_monde_souche", at)
	for reg in ["ronce", "spore", "aube"]:
		Game.flags[reg + "_boss_vaincu"] = true
	am.snap()
	await _shot_at("arbre_monde_pousses", at)
	for reg in am.REGIONS:
		Game.flags[reg + "_boss_vaincu"] = true
	Game.flags["finale_vaincue"] = true
	am.snap()
	await _shot_at("arbre_monde_tige", at)
	Game.flags["fin_aventure_vue"] = true
	am.snap()
	await _shot_at("arbre_monde_arbre", at, true)
	# Cycle suivant : le tronc reste, dépouillé.
	Cycles.forced = 2
	for reg in am.REGIONS:
		Game.flags.erase(reg + "_boss_vaincu")
	Game.flags.erase("finale_vaincue")
	Game.flags.erase("fin_aventure_vue")
	am.shown = 1
	Game.flags["ronce_boss_vaincu"] = true
	am.snap()
	await _shot_at("arbre_monde_depouille", at, true)
	Cycles.forced = -1


func _shot_at(shot_name: String, at: Vector2, wide := false) -> void:
	var p = main.player
	# De près (le pied) ; l'arbre entier, le héros à l'est de l'oasis pour avoir la couronne à l'écran.
	p.position = at + (Vector2(250, -60) if wide else Vector2(0, 170))
	p.aim = Vector2.UP
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	main.arbre_monde._redraw_all()
	await r._frames(6)
	await r._shot(shot_name, "jeu")
