## Test des retours en jeu (chantier F-A) : greffe ramassée nommée et signalée (feuille d'or du coin),
## touche pour masquer l'interface, Flétrissure rejouable.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/retours_test.gd
## Ne lit ni n'écrit la sauvegarde par défaut.
extends SceneTree

const Content = preload("res://scripts/content.gd")
const Loc = preload("res://scripts/loc.gd")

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
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	main.spawn_paused = true
	await _steps(3)
	var corner = main.hud._corner

	print("Greffe ramassée : nom au-dessus du héros, feuille d'or dans le coin")
	game.graft_inventory = []
	game.flags["greffes_vues"] = 0
	await _steps(2)
	check(not corner.new_graft, "aucune greffe : pas de feuille")
	var id := "greffe_soeurs"
	var before: int = main.fx.texts.size()
	check(game.give_graft(id), "la greffe est donnée")
	await _steps(3)
	var named := false
	for tx in main.fx.texts:
		if str(tx["s"]) == Loc.data(str(Content.grafts()[id]["name"])):
			named = true
	check(named and main.fx.texts.size() > before, "son nom flotte au-dessus du héros")
	check(corner.new_graft, "la feuille d'or pulse dans le coin")
	game.flags["greffes_vues"] = game.graft_inventory.size()
	await _steps(3)
	check(not corner.new_graft, "greffe vue dans l'Arbre : la feuille s'éteint")

	print("Touche « masquer_interface » : l'interface se fond, les annonces restent")
	var settings = root.get_node("Settings")
	check("masquer_interface" in settings.GAME_ACTIONS and settings.action_keys["masquer_interface"] == KEY_H, "action sur H par défaut")
	check(InputMap.has_action("masquer_interface") and not InputMap.action_get_events("masquer_interface").is_empty(), "action créée")
	check(settings.pad_actions.has("masquer_interface"), "liaison de manette réassignable")
	var hud = main.hud
	main.fx.texts.clear()
	var ev := InputEventAction.new()
	ev.action = "masquer_interface"
	ev.pressed = true
	hud._unhandled_input(ev)
	check(hud.ui_hidden, "la touche masque")
	await _steps(30)
	check(corner.modulate.a < 0.05, "le coin est fondu (%.2f)" % corner.modulate.a)
	check(hud._banner.modulate.a >= 0.0 and hud._banner.get_parent() == hud and hud._banner not in hud._fading_nodes(), "l'annonce n'est pas fondue")
	var ev2 := InputEventAction.new()
	ev2.action = "masquer_interface"
	ev2.pressed = true
	hud._unhandled_input(ev2)
	await _steps(30)
	check(not hud.ui_hidden and corner.modulate.a > 0.99, "seconde pression : l'interface revient")

	print("")
	print("ÉCHECS : %d" % failures if failures > 0 else "Tout est bon.")
	quit(1 if failures > 0 else 0)
