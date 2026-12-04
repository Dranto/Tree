## Scénario « secrets_aube » du banc visuel (runner.gd) : les trouvailles d'Aube (curiosites/rayon.gd, reflet.gd) à chaque étape (rayon perdu, à mi-chemin, porte éclatée ; vitre et image du héros, duel avec un coup annoncé, vitre brisée) et les lucioles de la lanterne (aube_vivant.gd). Tout est figé.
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
	_clear()
	var rayon = _find("aube_rayon")
	var reflet = _find("aube_reflet")
	# Le rayon dévié : perdu au premier cristal, puis jusqu'au troisième, puis la porte ouverte.
	rayon.set_physics_process(false)
	await _shot_at("secrets_rayon_perdu", rayon.position + Vector2(40, 190), rayon.position)
	for i in 2:
		rayon.notch[i] = rayon.solution(i)
		rayon.shown[i] = rayon._angle(i)
	rayon._trace()
	await _shot_at("secrets_rayon_moitie", rayon.position + Vector2(40, 190), rayon.position)
	rayon.notch[2] = rayon.solution(2)
	rayon.shown[2] = rayon._angle(2)
	rayon._trace()
	rayon.solve(rayon.position + rayon.DOOR + Vector2(0, 46))
	rayon.broken = 1.0
	await _shot_at("secrets_rayon_ouvert", rayon.position + Vector2(40, 190), rayon.position)

	# Le reflet : l'image du héros dans la vitre, le duel (coup annoncé), la vitre brisée.
	reflet.set_physics_process(false)
	await _shot_at("secrets_reflet_vitre", reflet.position + Vector2(20, 70), reflet.position)
	reflet._begin()
	reflet.state = "duel"
	reflet.state_t = 1.0
	reflet.rp = reflet.position + Vector2(-110, 120)
	reflet.cible.position = reflet.rp
	reflet.aim = (reflet.position + Vector2(60, 200) - reflet.rp).normalized()
	reflet.windup = reflet.WINDUP * 0.8
	reflet.hp = reflet.max_hp * 0.6
	await _shot_at("secrets_reflet_duel", reflet.position + Vector2(60, 200), reflet.rp)
	reflet.windup = -1.0
	reflet.solve(reflet.rp)
	reflet.restore()
	await _shot_at("secrets_reflet_brise", reflet.position + Vector2(20, 120), reflet.position)

	# Lucioles autour de la lanterne du héros immobile.
	var vivant = null
	for n in main.flora.get_children():
		if n.has_method("_main") and "shard_class" in n:
			vivant = n
	if vivant != null:
		vivant.set_process(false)
		vivant.glow = 1.0
		vivant._t = 2.0
		var spot: Vector2 = main.region_center("aube") * 0.7 + Vector2(0, 120)
		p.position = spot
		p.reset_physics_interpolation()
		main.camera.reset_smoothing()
		await r._frames(4)
		vivant.queue_redraw()
		await r._frames(2)
		await r._shot("secrets_lucioles", "jeu")


func _find(id: String):
	for c in main.curiosites:
		if c.id == id:
			return c
	return null


func _shot_at(shot_name: String, pos: Vector2, look: Vector2) -> void:
	var p = main.player
	p.position = pos
	p.aim = (look - pos).normalized()
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	for c in main.curiosites:
		c.queue_redraw()
		if c.get("body") != null:
			c.body.queue_redraw()
	await r._frames(6)
	await r._shot(shot_name, "jeu")


func _clear() -> void:
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()
