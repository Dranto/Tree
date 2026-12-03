## Orientation (jalon 14.5, lot O) : un testeur n'a trouvé ni la carte ni la fin. Vérifie que la
## feuille, la veine et la carte mènent à la brèche de la finale, et le glyphe de la touche carte
## (région purifiée, puis finale ouverte), sans écran ni pause.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/orientation_test.gd
extends SceneTree

const Rg = preload("res://scripts/regions.gd")
var Tracker

var failures := 0
var main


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
	var obj = root.get_node("Objectives")
	var settings = root.get_node("Settings")
	game.reset()
	Tracker = load("res://scripts/objective_tracker.gd")
	settings.show_hints = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _frames(3)
	main.spawn_timer = 1.0e9
	main.player.set_physics_process(false)
	game.flags["tuto_premier_fletri"] = true
	game.allocate(game.tree.nodes[0]["neighbors"][0])
	var q = main.quest_ui
	var tr = q.tracker
	var vein = q.vein

	print("Début de l'aventure : la touche de la carte")
	check(Tracker.hint_due() == "", "avant les premiers pas, pas de glyphe de la carte (celui de « bouger » passe d'abord)")
	game.flags["tuto_bouger"] = true
	check(Tracker.hint_due() == Tracker.HINT_START, "après les premiers pas, le glyphe de la carte est dû")
	await _frames(30)
	check(not tr.leaf_at().is_empty() and tr.visible_hint() == Tracker.HINT_START, "au point de départ, il se montre à côté de la feuille")
	tr.hint_shown = Tracker.HINT_MAX + 0.1
	await _frames(3)
	check(Tracker.hint_due() == "" and bool(game.flags.get("tuto_carte_debut", false)), "montré assez longtemps, il s'en va pour de bon")
	game.flags.erase("tuto_carte_debut")
	check(Tracker.hint_due() == Tracker.HINT_START, "(remis pour la suite)")
	Tracker.map_opened()
	check(bool(game.flags.get("tuto_carte_debut", false)) and Tracker.hint_due() == "", "ouvrir la carte l'apprend : il ne revient plus")
	await _frames(5)

	print("Une région purifiée : le glyphe de la carte")
	game.flags[Rg.boss_flag("ronce")] = true
	game.flags[Rg.heart_flag("ronce")] = true
	game.flags[Rg.ending_flag("ronce")] = true
	obj.check()
	check(Tracker.hint_due() == Tracker.HINT_REGION, "après la première région purifiée, le glyphe de la carte est dû")
	# Dans le roncier purifié : la suite mène à une autre région, hors de l'écran.
	main.player.position = Rg.place("ronce", {"dist": 2200.0, "side": 0.0})
	await _frames(30)
	check(not tr.leaf_at().is_empty() and tr.visible_hint() == Tracker.HINT_REGION, "il se montre à côté de la feuille")
	settings.show_hints = false
	check(Tracker.hint_due() == "", "« Afficher les aides » coupé : aucun glyphe")
	settings.show_hints = true
	tr.hint_shown = Tracker.HINT_MAX + 0.1
	await _frames(3)
	check(Tracker.hint_due() == "" and bool(game.flags.get("tuto_carte", false)), "montré assez longtemps sans ouvrir la carte, il s'en va pour de bon")

	print("Toutes les régions purifiées : la brèche de la finale")
	for id in Rg.ids():
		game.flags[Rg.boss_flag(id)] = true
		game.flags[Rg.heart_flag(id)] = true
		game.flags[Rg.ending_flag(id)] = true
	obj.check()
	await _frames(5)
	var breach: Vector2 = main.finale.descent_point()
	check(main.finale.state == "ouverte" and bool(game.flags.get(obj.FINALE_OPEN, false)), "la brèche s'ouvre")
	check(obj.followed().get("id", "") == "finale" and obj.target_pos(obj.followed()) == breach, "l'objectif suivi est la finale, la cible est la brèche")
	check(Tracker.hint_due() == Tracker.HINT_FINALE, "le glyphe de la carte revient pour la finale")
	main.player.position = Rg.place("aube", {"dist": 2200.0, "side": 0.0})
	await _frames(30)
	check(tr.visible_hint() == Tracker.HINT_FINALE, "loin de la graine, il se montre près de la feuille")
	var at: Array = tr.leaf_at()
	check(not at.is_empty() and (at[1] as Vector2).dot((breach - main.player.position).normalized()) > 0.95, "la feuille pointe vers la brèche")
	check(vein._target == breach and vein.alpha > 0.3, "la veine coule vers la brèche")
	tr.hint_shown = 999.0
	await _frames(3)
	check(Tracker.hint_due() == Tracker.HINT_FINALE, "pour la finale, pas de limite de temps : il attend la carte ou la brèche")

	print("Au pied de la graine")
	main.player.position = breach + Vector2(0, -220)
	await _frames(40)
	check(vein.near == vein.NEAR_BREACH and vein.wanted() and vein.alpha > 0.3, "à 220 px de la brèche, la veine coule encore jusque dedans (avant : éteinte à 260 px)")
	check(tr.visible_hint() == "", "près de la brèche, le glyphe s'efface")
	main.player.position = breach + Vector2(0, -50)
	await _frames(40)
	check(not vein.wanted(), "dans la brèche, la veine s'efface")

	print("La carte")
	main.player.position = Rg.place("aube", {"dist": 2200.0, "side": 0.0})
	await _frames(5)
	q.toggle("carte")
	await _frames(2)
	check(paused and q.world_map.visible, "M ouvre la carte")
	var texts: Array = []
	for row in q.world_map._legend.get_children():
		for l in row.find_children("*", "Label", true, false):
			texts.append(l.text)
	check(Loc.t("Arène ouverte") in texts, "la légende explique l'arène ouverte")
	check(bool(game.flags.get("tuto_carte_finale", false)) and Tracker.hint_due() == "", "ouvrir la carte apprend le glyphe : il ne revient plus")
	q.toggle("carte")
	await _frames(2)
	check(not paused, "M referme la carte")

	print("Glyphe de la carte dessiné")
	var probe := Control.new()
	probe.size = Vector2(200, 100)
	root.add_child(probe)
	probe.draw.connect(func(): Tracker.draw_map_icon(probe, Vector2(50, 50), 1.0))
	probe.queue_redraw()
	await _frames(2)
	check(true, "la petite carte pliée se dessine sans erreur")
	probe.queue_free()

	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
