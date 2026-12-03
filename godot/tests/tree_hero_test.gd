## Test du panneau « Héros » de l'Arbre de vie (scripts/tree_hero.gd) : il s'ouvre à la place du résumé et des builds, montre l'apparence du build, et au survol d'un nœud, ce qu'il changerait ; l'infobulle d'un nœud ne passe pas sous un panneau de droite.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/tree_hero_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

## Chargé à l'exécution : le script lit l'autoload Game, inconnu à la compilation du test.
var TreeHero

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
	TreeHero = load("res://scripts/tree_hero.gd")
	# Textes vérifiés en français (langue source), quelle que soit la langue du système.
	TranslationServer.set_locale("fr")
	print("Textes")
	var a := {"voie": {}, "evol": 0.0, "forme": "graine", "mods": []}
	var b := {"voie": {"ronce": 1.0}, "evol": 0.4, "forme": "echarde", "mods": ["fourche"]}
	var lines: Array = TreeHero.changes(a, b)
	check(lines.size() == 4, "palier, branche dominante, arme et ornement : %s" % [lines])
	check(TreeHero.changes(b, b).is_empty(), "même apparence : rien ne change")
	var c := {"voie": {"ronce": 0.6, "vent": 0.4}, "evol": 0.4, "forme": "echarde", "mods": []}
	var lc: Array = TreeHero.changes(b, c)
	check(lc.size() == 2 and lc[0].contains("Vent") and lc[1].contains("fourche"), "une branche s'y mêle, un ornement s'en va : %s" % [lc])
	check(TreeHero.palier(c) == 1 and TreeHero.palier({"evol": 1.0}) == 3, "paliers lus depuis evol")
	check(TreeHero.describe(a).begins_with("Sans branche"), "départ : sans branche (%s)" % TreeHero.describe(a))
	check(TreeHero.describe(c).begins_with("Ronce + Vent"), "hybride : les deux branches (%s)" % TreeHero.describe(c))

	print("Panneau")
	var game = root.get_node("Game")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _frames(5)
	var ui = main.tree_ui
	var panels = ui.panels
	var keep: Dictionary = game.allocated.duplicate()
	ui.toggle()
	await _frames(3)
	panels.set_summary_visible(true)
	panels.set_hero_visible(true)
	await _frames(3)
	var hero = panels.hero_panel
	check(hero.visible and not panels.summary_panel.visible and not panels.builds_panel.visible, "le héros remplace le résumé")
	panels.set_builds_visible(true)
	check(not hero.visible and not panels.hero_button.button_pressed, "les builds ferment le héros")
	panels.set_hero_visible(true)
	await _frames(2)
	check(not hero.now.is_empty() and hero.next.is_empty(), "sans survol : le héros seul")
	# Un nœud lointain (anneau 8 ou plus) d'une branche : le chemin pour y aller fait monter la tenue.
	var far := -1
	for n in game.tree.nodes:
		if int(n.get("ring", 0)) >= 8 and int(n.get("branch", -1)) >= 0 and int(n.get("border", -1)) < 0 and not game.allocated.has(n["id"]) and panels.planner.route_to(n["id"]).size() > 1:
			far = n["id"]
			break
	check(far >= 0, "un nœud lointain à survoler")
	ui.hover = far
	await _frames(2)
	check(not hero.next.is_empty(), "au survol : l'apparence après le chemin")
	check(TreeHero.palier(hero.next) >= 2 and TreeHero.palier(hero.next) > TreeHero.palier(hero.now), "le chemin fait passer un palier de tenue")
	check(not hero.lines.is_empty(), "ce qui change est dit (%s)" % [hero.lines])
	var some: int = game.allocated.keys()[0]
	ui.hover = some
	await _frames(2)
	check(hero.next.is_empty(), "nœud déjà appris : pas d'aperçu")
	ui.hover = -1
	await _frames(2)
	check(hero.next.is_empty(), "plus de survol : plus d'aperçu")

	print("Infobulle")
	# Souris juste à gauche du panneau : l'infobulle reste à gauche du panneau, pas dessous.
	var ui_x: float = ui.get_global_rect().position.x
	var left: float = panels.right_panel_left() - ui_x
	for p in [hero, panels.summary_panel]:
		if p == panels.summary_panel:
			panels.set_summary_visible(true)
		await _frames(2)
		left = panels.right_panel_left() - ui_x
		ui.mouse = Vector2(left - 30.0, ui.size.y * 0.4)
		var r: Rect2 = ui.tooltip_rect(ui.tooltip_lines(game.tree.nodes[far], "available"))
		check(r.end.x <= left, "infobulle à gauche du panneau %s (%d ≤ %d)" % ["Héros" if p == hero else "Statistiques", r.end.x, left])
	panels.set_summary_visible(false)
	ui.mouse = Vector2(ui.size.x * 0.5, ui.size.y * 0.4)
	var r2: Rect2 = ui.tooltip_rect(ui.tooltip_lines(game.tree.nodes[far], "available"))
	check(r2.position.x > ui.size.x * 0.5, "sans panneau : l'infobulle reste à droite de la souris")

	game.allocated = keep
	main.queue_free()
	await _frames(2)
	if failures == 0:
		print("HÉROS DANS L'ARBRE : tout est bon")
	else:
		print("HÉROS DANS L'ARBRE : %d échec(s)" % failures)
	quit(1 if failures > 0 else 0)
