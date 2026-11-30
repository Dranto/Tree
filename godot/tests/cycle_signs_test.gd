## Test des signes du New Game+ (30/11, « la présence du New Game+ n'est pas assez évidente ») : la
## veine de sève mène au fruit de la graine une fois la fin vue, le fruit porte la graine du cycle
## suivant, le chiffre du cycle s'écrit dans l'herbe à la place du nom et se pose au HUD, la planche du
## titre suit le cycle.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/cycle_signs_test.gd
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
	var game = root.get_node("Game")
	var cycles = root.get_node("Cycles")
	print("Chiffres romains")
	check(cycles.roman(1) == "I" and cycles.roman(2) == "II" and cycles.roman(4) == "IV" and cycles.roman(9) == "IX" and cycles.roman(14) == "XIV", "I, II, IV, IX, XIV")

	game.cycle = 1
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _frames(5)
	var vein = main.quest_ui.vein
	var fruit = main.cycle_fruit
	var ending = main.quest_ui.world_ending

	print("Avant la fin")
	check(vein.fruit_target() == null, "pas de fruit, la veine suit l'aventure")
	check(not ending.numeral, "cycle 1 : pas de chiffre dans l'herbe")

	print("Fin vue : la veine mène au fruit")
	game.flags["fin_aventure_vue"] = true
	fruit.grown = 1.0
	main.player.position = fruit.position + Vector2(900, 400)
	for e in main.enemies_near(main.player.position, 2000.0):
		e.queue_free()
	await _frames(40)
	check(vein.fruit_target() == fruit.position, "la cible de la veine est le fruit")
	check(vein._calm and vein.alpha > 0.1, "la veine se rallume après la fin")
	check(fruit.next_cycle() == 2, "le fruit porte la graine du cycle II")
	game.flags.erase("tuto_fruit")

	print("Cycle 2 : le chiffre dans l'herbe")
	main.queue_free()
	await _frames(2)
	cycles.forced = 2
	var main2 = load("res://scenes/main.tscn").instantiate()
	root.add_child(main2)
	main2.autosave_enabled = false
	await _frames(5)
	var e2 = main2.quest_ui.world_ending
	game.flags["cycle_wave"] = 2
	e2.setup_numeral()
	check(e2.numeral and e2.title == "II", "« II » remplace le nom")
	check(e2.t < 0.0, "il attend la fin de la vague")
	cycles.end_wave()
	await _frames(3)
	check(e2.t >= 0.0, "la vague passée, il pousse")
	e2.begin(main2)
	check(not e2.numeral and e2.title != "II", "la fin du cycle remet le nom")
	main2.autosave_enabled = false

	print("Titre")
	var title = load("res://scenes/title.tscn").instantiate()
	title.plate_cycle = 3
	check(tr("PLANCHE %s  ·  L'ARBRE DE VIE") % cycles.roman(title.plate_cycle) != "", "légende de planche au chiffre du cycle")
	title.free()

	cycles.forced = -1
	game.cycle = 1
	game.flags = {}
	print("Échecs : %d" % failures)
	quit(1 if failures > 0 else 0)
