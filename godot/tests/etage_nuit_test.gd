## Test de l'étage I, l'humus (jalon 15, tâche N) : la loi « nuit » (etage_nuit.gd, API Nuit.active,
## light_at, lit, add_light) avec ses sources (masque du héros, puits, champignons, éclairs, Flétri qui
## frappe, projectiles), le réglage « nuit plus claire », les annonces signalées par Art.telegraph ; la loi
## qui ne vaut qu'à l'humus ; le décor commun des chambres (etage_decor.gd) posé dans les chambres, avec
## les atlas de leurs régions, et retiré en quittant l'étage.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_nuit_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0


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
		await process_frame


func _run() -> void:
	# Chargée à l'exécution (elle lit les autoloads, absents quand ce script se compile).
	var Nuit = load("res://scripts/etage_nuit.gd")
	var game = root.get_node("Game")
	var settings = root.get_node("Settings")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.enemies = []
	m.spawn_paused = true
	settings.bright_night = false
	var em = m.etage_map
	game.flags["puits_ouvert"] = true

	print("Surface : pas de nuit")
	check(not Nuit.active() and Nuit.light_at(m.player.position) == 1.0, "en surface, pas de nuit (lumière pleine)")

	print("L'humus")
	em.go_to(1)
	await _frames(3)
	check(em.nuit != null and Nuit.active(), "la loi « nuit » tombe sur l'étage I")
	var p: Vector2 = m.player.position
	check(Nuit.light_at(p) > 0.9 and Nuit.lit(p), "le masque du héros éclaire autour de lui")
	check(Nuit.lit(em.shaft_point()), "la lumière du puits éclaire le centre")
	var spore: Dictionary = em.room("spore")
	var dark: Vector2 = spore["pos"]
	# Le héros loin de la chambre : son milieu est dans le noir (les champignons sont au bord).
	check(Nuit.light_at(dark) < Nuit.LIT and not Nuit.lit(dark), "le milieu d'une chambre lointaine est dans le noir")
	check(Nuit.light_at(dark) >= Nuit.AMBIENT - 0.001, "le noir garde la lumière minimale")
	var decor = em.decor
	check(decor.glows.size() >= 6 * 5, "des grappes de champignons phosphorescents dans chaque chambre")
	var gl: Dictionary = decor.glows[0]
	m.player.position = gl["pos"] + Vector2(200, 0)
	await _frames(2)
	check(Nuit.lit(gl["pos"] + Vector2(0, -16)), "un champignon phosphorescent éclaire autour de lui")
	m.player.position = p
	await _frames(2)

	print("Masque du héros")
	Nuit.dim_mask(0.0, 0.3)
	await _frames(2)
	check(Nuit.mask_factor() == 0.0 and Nuit.light_at(m.player.position + Vector2(0, 120)) < Nuit.LIT, "dim_mask(0) éteint le masque du héros")
	await _frames(60)
	check(Nuit.mask_factor() > 0.99 and Nuit.lit(m.player.position), "puis il revient")

	print("Éclairs, Flétris, projectiles")
	Nuit.add_light(dark, 120.0, 0.2)
	await _frames(2)
	check(Nuit.lit(dark), "un éclair (coup, compétence) ouvre le noir")
	await _frames(20)
	check(not Nuit.lit(dark), "puis le noir revient")
	var e = m.spawn_enemy_at(dark, 7)
	e.set_physics_process(false)
	await _frames(2)
	check(not Nuit.lit(e.position), "un Flétri qui rôde reste dans le noir")
	e.state = "windup"
	e.state_t = float(e.data.get("windup", 1.0)) * 0.2
	await _frames(2)
	check(Nuit.lit(e.position), "un Flétri qui annonce son coup est éclairé")
	e.state = ""
	e.strike_t = -1.0
	e.dead = true
	e.queue_free()
	m.enemies = []
	await _frames(2)
	var Thorn = load("res://scripts/enemy_thorn.gd")
	if Thorn != null:
		var th = Thorn.new()
		th.main = m
		th.position = dark + Vector2(40, 0)
		th.vel = Vector2.ZERO
		th.life = 10.0
		m.projectiles_layer.add_child(th)
		th.set_physics_process(false)
		await _frames(2)
		check(Nuit.lit(th.position), "un projectile de Flétri luit")
		th.queue_free()
		await _frames(1)

	print("Annonces, réglage")
	var ci := Node2D.new()
	m.add_child(ci)
	ci.position = dark
	var before: int = em.nuit._teles.size()
	# Le crochet qu'Art.telegraph appelle à chaque annonce dessinée (le dessin lui-même demande un _draw).
	check(Art.night_hook.is_valid(), "Art.telegraph a le crochet de la nuit")
	Art.night_hook.call(ci, {"type": "cercle", "centre": Vector2.ZERO, "rayon": 60.0}, 0.5, -1.0)
	check(em.nuit._teles.size() == before + 1 and (em.nuit._teles[-1][0] as PackedVector2Array)[0].distance_to(dark) < 80.0, "Art.telegraph signale l'annonce à la nuit (redessinée par-dessus le noir)")
	ci.queue_free()
	await _frames(2)
	var base: float = Nuit.light_at(dark)
	settings.bright_night = true
	await _frames(2)
	check(Nuit.light_at(dark) >= Nuit.AMBIENT_BRIGHT - 0.001 and Nuit.light_at(dark) > base, "« nuit plus claire » : le noir laisse voir le sol")
	settings.bright_night = false

	print("Décor commun des chambres")
	check(decor.decor.size() >= 6 * 20, "le décor de région est posé dans les six chambres (%d éléments)" % decor.decor.size())
	var inside := true
	for t in decor.decor:
		if em.keep_inside(t.position, 0.0).distance_to(t.position) > 1.0:
			inside = false
	check(inside, "chaque élément est dans une chambre")
	var regs: Dictionary = m.flora.extra_regions
	check(regs.size() == 6 and regs.has("spore") and regs.has("aube"), "les atlas des six régions restent prêts sous terre")
	var some = decor.decor[0]
	check(m.flora.trees.has(some) and not some.alive, "le décor est trié avec les acteurs (flora), dans son état flétri")

	print("Remontée, autres étages")
	em.go_to(0)
	await _frames(3)
	check(not Nuit.active() and em.nuit == null, "à la surface, plus de nuit")
	check(decor.decor.is_empty() and not m.flora.trees.has(some) and m.flora.extra_regions.is_empty(), "le décor de l'étage est retiré")
	em.go_to(2)
	await _frames(3)
	check(not Nuit.active(), "la nuit ne vaut qu'à l'humus")
	em.go_to(0)
	await _frames(2)

	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
