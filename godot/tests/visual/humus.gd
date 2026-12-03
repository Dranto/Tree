## Scénario « humus » du banc visuel (runner.gd) : l'étage I de la descente (jalon 15, tâche N). Le décor
## des chambres sans la nuit (chambre du Marais, paroi du nord, couloir), puis la loi de la nuit : le
## masque du héros et les champignons phosphorescents, des Flétris dans le noir (leurs yeux), une annonce
## d'attaque lisible dans le noir, la lumière du puits, et le réglage « nuit plus claire ».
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
	Game.flags[Etages.WELL_OPEN] = true
	Game.etage_max = 1
	var em = main.etage_map
	em.go_to(1)
	# Les gardiens (Mycélium, Nymphe) dorment dans leurs chambres : la scène montre l'étage, pas leur combat.
	for a in em.arenas:
		a.frozen = true
	# La Larve aveugle (chambre de Racine) a son propre test : la scène montre le décor et la nuit.
	main.etage_larve.stop()
	main.etage_larve.set_physics_process(false)
	main.screen_fx.fade(Color(0, 0, 0), 0.0, 0.0, 0.01)
	var spore: Dictionary = em.room("spore")
	var north: Vector2 = spore["pos"] + Vector2(0, -spore["r"] * 0.3)
	em.nuit.disabled = true
	await _at(north)
	await r._shot("humus_chambre", "jeu")
	await _at(spore["pos"] + Vector2(0, spore["r"] * 0.35))
	await r._shot("humus_chambre_sud", "jeu")
	var co: Dictionary = em.corridors[em.corridors.size() - 1]
	await _at(co["a"].lerp(co["b"], 0.5))
	await r._shot("humus_couloir", "jeu")

	# La nuit.
	em.nuit.disabled = false
	await _at(north)
	await r._shot("humus_nuit", "jeu")
	# Des Flétris dans le noir : seuls leurs yeux ; l'un annonce son coup (éclairé, annonce lisible).
	# Flétri, Cendreux, Rejeton ; le Chargeur (data/enemies.json) annonce sa charge.
	var kinds := [0, 1, 9, 7]
	var spots := [Vector2(-230, -40), Vector2(240, 30), Vector2(-150, 150), Vector2(170, -120)]
	var foes := []
	for i in spots.size():
		var e = main.spawn_enemy_at(north + spots[i], kinds[i])
		foes.append(e)
	await r._frames(2)
	for e in foes:
		e.set_physics_process(false)
	var striker = foes[3]
	striker.state = "windup"
	striker.state_t = float(striker.data.get("windup", 1.0)) * 0.3
	striker.attack_dir = (main.player.position - striker.position).normalized()
	await _at(north)
	await r._shot("humus_fletris", "jeu")
	for e in foes:
		e.dead = true
		e.queue_free()
	main.enemies = []
	# Un coup porté éclaire un instant.
	Nuit.add_light(north + Vector2(140, 20), 140.0, 5.0)
	await _at(north)
	await r._shot("humus_eclair", "jeu")
	# La lumière du puits (on arrive là).
	await _at(em.landing())
	await r._shot("humus_puits", "jeu")
	# Réglage d'accessibilité : nuit plus claire.
	Settings.bright_night = true
	await _at(north)
	await r._shot("humus_nuit_claire", "jeu")
	Settings.bright_night = false


func _at(pos: Vector2) -> void:
	var p = main.player
	p.position = pos
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	await r._frames(4)
	# Carreaux du décor et atlas des régions cuits.
	for i in 400:
		if main.etage_map.decor.tiles_ready() and not main.DecorBake.pending():
			break
		await r._frames(1)
	await r._frames(6)
