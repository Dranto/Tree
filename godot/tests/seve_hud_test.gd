## Test de la sève dans le HUD (jalon 14.5, « la sève n'est pas intuitive ») : la sève est l'expérience,
## et tout se voit sur l'anneau du niveau (hud_widgets.Corner) sans chiffre ni phrase :
## gouttes ramassées qui filent jusqu'à l'anneau, coup qui en vide une part, sève au sol en pointillés,
## découverte (« tuto_seve », « tuto_seve_perte ») coupée par « Afficher les aides » ; filet de soin
## et goutte grise du soin bloqué sur la barre de vie (Widgets.Vital).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/seve_hud_test.gd
## Ne lit ni n'écrit la sauvegarde par défaut.
extends SceneTree

# Chargés à l'exécution : leurs scripts lisent les autoloads (Game, Settings).
var Widgets
var Orb

var failures := 0
var main
var game


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _steps(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	game = root.get_node("Game")
	Widgets = load("res://scripts/hud_widgets.gd")
	Orb = load("res://scripts/orb.gd")
	var settings = root.get_node("Settings")
	settings.show_hints = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	main.spawn_paused = true
	await _steps(3)
	game.flags.erase("tuto_seve")
	game.flags.erase("tuto_seve_perte")
	var corner = main.hud._corner
	var p = main.player
	p.invuln = 1.0e6

	print("Gouttes ramassées → anneau du niveau")
	var orb = Orb.new()
	orb.main = main
	orb.value = 2.0
	orb.position = p.position + Vector2(10, 0)
	main.orbs_layer.add_child(orb)
	await _steps(4)
	check(not is_instance_valid(orb) or orb.is_queued_for_deletion(), "la goutte est ramassée")
	check(corner.drops.size() == 1, "une goutte vole vers l'anneau (%d)" % corner.drops.size())
	check(corner.drops.size() == 1 and corner.drops[0]["big"], "découverte : la goutte est plus grosse avant le premier niveau")
	await _steps(40)
	check(corner.drops.is_empty() and corner.gain_t < 1.0, "arrivée : l'anneau s'éclaire")
	for i in 30:
		corner.add_drop(Vector2(400, 300))
	check(corner.drops.size() <= Widgets.Corner.DROP_MAX, "au plus %d gouttes en vol" % Widgets.Corner.DROP_MAX)

	print("Coup qui coûte de la sève")
	game.add_xp(game.xp_to_next() * 0.5)
	await _steps(2)
	var before: float = corner.xp
	p.invuln = 0.0
	p.take_hit(game.stats["max_hp"] * 0.2, null)
	p.invuln = 1.0e6
	await _steps(2)
	check(corner.xp < before, "l'anneau a baissé (%.3f → %.3f)" % [before, corner.xp])
	check(corner.loss_t < 1.0 and corner.loss_to > corner.loss_from, "la part perdue est marquée en rouge sève")
	check(corner.loss_strong and game.flags.get("tuto_seve_perte", false), "première perte : marque renforcée, drapeau posé")
	await _steps(200)
	p.hp = game.stats["max_hp"]
	p.invuln = 0.0
	p.take_hit(game.stats["max_hp"] * 0.2, null)
	p.invuln = 1.0e6
	await _steps(2)
	check(corner.loss_t < 1.0 and not corner.loss_strong, "perte suivante : marque ordinaire")

	print("Premier niveau : fin de la découverte")
	game.add_xp(game.xp_to_next())
	await _steps(2)
	check(game.flags.get("tuto_seve", false), "drapeau « tuto_seve » posé au premier niveau")
	corner.drops.clear()
	corner.add_drop(Vector2(400, 300))
	check(not corner.drops[0]["big"], "ensuite les gouttes sont ordinaires")

	print("Sève restée au sol")
	game.add_xp(game.xp_to_next() * 0.4)
	await _steps(2)
	p.hp = game.stats["max_hp"]
	# Loin du point de renaissance : sinon la sève tombée serait reprise aussitôt.
	p.position = main.respawn_point() + Vector2(-900, -300)
	p.invuln = 0.0
	p.take_hit(1.0e6, null)
	p.invuln = 1.0e6
	await _steps(3)
	check(main.lost_sap != null and corner.ground > 0.3, "après la mort, la part au sol est en pointillés (%.2f)" % corner.ground)
	main.player.position = main.lost_sap.position
	corner.drops.clear()
	await _steps(3)
	check(main.lost_sap == null and corner.ground == 0.0, "reprise : les pointillés disparaissent")
	check(corner.drops.size() >= 6, "une gerbe de gouttes rejoint l'anneau (%d)" % corner.drops.size())

	print("Aides coupées")
	settings.show_hints = false
	game.flags.erase("tuto_seve")
	corner.drops.clear()
	corner.add_drop(Vector2(400, 300))
	check(not corner.drops[0]["big"], "« Afficher les aides » coupé : pas de gouttes de découverte")
	settings.show_hints = true

	print("Barre de vie : filet de soin, soin bloqué")
	var vital = Widgets.Vital.new()
	root.add_child(vital)
	vital.set_value(0.5, "a")
	vital.set_value(0.6, "b")
	check(vital.heal_from <= 0.5 + 0.001, "le soin se voit en vert entre 0,5 et 0,6")
	for i in 30:
		vital._process(0.1)
	check(vital.heal_from >= 0.6 - 0.001, "puis le filet se fond dans la barre")
	vital.set_value(0.4, "c", true)
	check(vital.blocked and vital.heal_from <= 0.4 + 0.001, "un coup : soin bloqué, filet remis au niveau de la vie")
	vital.queue_free()

	print("Anneau du monde ravivé : or, plus vert")
	var src := FileAccess.get_file_as_string("res://scripts/hud_widgets.gd")
	check(src.contains("clampf(world, 0.0, 1.0), 32, Art.c(\"or\")"), "l'anneau du monde est doré")

	print("")
	print("ÉCHECS : %d" % failures if failures > 0 else "Tout est bon.")
	quit(1 if failures > 0 else 0)
