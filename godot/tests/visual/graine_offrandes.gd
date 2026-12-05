## Scénario « graine_offrandes » du banc visuel (runner.gd) : le sanctuaire de la Graine sans trouvaille, une trace qui pousse (le souffle ancien), puis les six trouvailles premières posées entre les pierres et la vasque (graine, truffe, goutte, souffle, rai de lumière, racine). Tout est figé.
extends RefCounted

var r
var main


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
	var go = main.graine_offrandes
	var sanct = main.sanctuary("graine")
	go.set_physics_process(false)
	go.t = 2.0
	await _shot_at("graine_offrandes_aucune", sanct.position + Vector2(0, 150), sanct.position)
	# Le souffle ancien pousse à mi-chemin.
	Game.flags["secret_vent"] = true
	go.place("vent")
	go.grow_t = go.GROW * 0.5
	await _shot_at("graine_offrandes_pousse", sanct.position + Vector2(0, 150), sanct.position)
	go.growing = ""
	# Les six, posées.
	for reg in go.REGIONS:
		Game.flags["secret_" + reg] = true
		Game.flags[go.PREFIX + reg] = true
	await _shot_at("graine_offrandes_six", sanct.position + Vector2(0, 150), sanct.position)


func _shot_at(shot_name: String, pos: Vector2, look: Vector2) -> void:
	var p = main.player
	p.position = pos
	p.aim = (look - pos).normalized()
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	main.graine_offrandes.queue_redraw()
	await r._frames(6)
	main.graine_offrandes.queue_redraw()
	await r._frames(2)
	await r._shot(shot_name, "jeu")
