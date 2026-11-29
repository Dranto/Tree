## Test des aides de découverte dans l'arbre (jalon 14.5, lot U) : un anneau pulse autour de
## « Statistiques » puis de « Builds » jusqu'au premier clic, la touche de détail est apprise à
## la première pression, et « Afficher les aides » coupe tout.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/hints_test.gd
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
	var settings = root.get_node("Settings")
	var game = root.get_node("Game")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _frames(5)
	var ui = main.tree_ui
	var panels = ui.panels
	game.flags.erase("tuto_resume")
	game.flags.erase("tuto_builds")
	game.flags.erase("tuto_detail")
	settings.show_hints = true

	print("Résumé")
	var keep: Dictionary = game.allocated.duplicate()
	game.allocated.clear()
	check(panels.hint_due() == "", "rien tant que l'arbre est presque vide")
	for i in 5:
		game.allocated[1 + i] = true
	check(panels.hint_due() == "resume", "le résumé est montré une fois quelques nœuds pris")
	ui.toggle()
	await _frames(30)
	check(panels._hint_step == "resume" and panels._hint_alpha > 0.9, "l'anneau pulse autour de « Statistiques »")
	panels.set_summary_visible(true)
	await _frames(5)
	check(bool(game.flags.get("tuto_resume", false)) and panels.hint_due() == "", "ouvrir le résumé l'apprend : il ne revient plus")

	print("Builds")
	check(panels.hint_due() == "", "pas de builds avant 12 nœuds")
	for i in 10:
		game.allocated[10 + i] = true
	check(panels.hint_due() == "builds", "les builds viennent ensuite")
	await _frames(10)
	check(panels.hint_button("builds") == panels.builds_button, "l'anneau vise le bouton Builds")
	panels.set_builds_visible(true)
	await _frames(5)
	check(bool(game.flags.get("tuto_builds", false)) and panels.hint_due() == "", "ouvrir les builds l'apprend")

	print("Détail (Maj)")
	check(not bool(game.flags.get("tuto_detail", false)), "pas encore appris")
	ui.set_detail_key(true)
	ui.set_detail_key(false)
	check(bool(game.flags.get("tuto_detail", false)), "Maj tenue : appris")
	check(ui.detail_hint(false, true) != "", "le rappel « Maj : détails » est là")

	print("Aides coupées")
	game.flags.erase("tuto_resume")
	settings.show_hints = false
	check(panels.hint_due() == "" and ui.detail_hint(false, true) == "", "« Afficher les aides » coupe anneaux et rappel")
	settings.show_hints = true

	game.allocated = keep
	main.queue_free()
	await _frames(2)
	if failures == 0:
		print("AIDES DE L'ARBRE : tout est bon")
	else:
		print("AIDES DE L'ARBRE : %d échec(s)" % failures)
	quit(1 if failures > 0 else 0)
