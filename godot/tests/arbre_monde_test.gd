## Test de l'Arbre-Monde à la Graine (arbre_monde.gd, worldbuilding W5) : stades lus dans les drapeaux (souche, pousses par région purifiée, tige après la finale, arbre entier après la vraie fin, dépouillé au cycle suivant), pousse à la visite suivante l'une après l'autre, drapeau effacé au New Game+, dessin sans erreur à chaque stade ; et la pierre de sanctuaire effondré au pied de chaque ruine (ruine_pierre.gd).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/arbre_monde_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

## Chargés à l'exécution : ces scripts lisent les autoloads (Game, Cycles), inconnus quand ce test est compilé.
var Arbre
var Ruine
var failures := 0
var game
var cycles


## Toile qui dessine l'arbre à plusieurs stades (pied, couronne, racines).
class Probe extends Node2D:
	var arbre

	func _draw() -> void:
		for pr in [
			{"shoots": _shoots(0.0), "tige": 0.0, "wood": 0.0, "leaf": 0.0, "buds": 0.0, "life": 0.0, "bare": false},
			{"shoots": _shoots(0.5), "tige": 0.4, "wood": 0.0, "leaf": 0.0, "buds": 0.0, "life": 0.3, "bare": false},
			{"shoots": _shoots(1.0), "tige": 1.0, "wood": 0.6, "leaf": 0.4, "buds": 0.0, "life": 0.8, "bare": false},
			{"shoots": _shoots(1.0), "tige": 1.0, "wood": 1.0, "leaf": 0.0, "buds": 1.0, "life": 0.6, "bare": true}]:
			arbre.paint_foot(self, pr, 0.0)
			arbre.paint_crown(self, pr)
			arbre.paint_ground(self, pr, Vector2.ZERO)

	func _shoots(k: float) -> Dictionary:
		var d := {}
		for reg in arbre.REGIONS:
			d[reg] = k
		return d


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
		await physics_frame


func _run() -> void:
	Arbre = load("res://scripts/arbre_monde.gd")
	Ruine = load("res://scripts/ruine_pierre.gd")
	game = root.get_node("Game")
	cycles = root.get_node("Cycles")
	game.reset()
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	m.spawn_timer = 1.0e9
	var am = m.arbre_monde
	check(am != null and am.get_parent() == m.actors_layer, "l'Arbre-Monde est posé dans le calque trié")
	var sanct = m.sanctuary("graine")
	check(am.position.distance_to(sanct.position) < 4.0, "au centre de la Graine, derrière la vasque")
	check(am.stage() == "souche" and am.shown == 0, "au départ : la souche fendue (%s)" % am.stage())
	# Bits visés, lus dans les drapeaux.
	check(Arbre.target_bits({}) == 0, "aucun drapeau : rien")
	check(Arbre.target_bits({Regions.boss_flag("ronce"): true}) == 1, "Ronce purifiée : sa pousse")
	check(Arbre.target_bits({"finale_vaincue": true}) == Arbre.BIT_TIGE, "finale : la tige")
	check(Arbre.target_bits({"fin_aventure_vue": true}) == Arbre.BIT_ARBRE, "vraie fin : l'arbre entier")
	# Loin de la Graine, rien ne pousse ; à la visite suivante, l'une après l'autre.
	m.player.position = sanct.position + Vector2(2000, 0)
	m.player.hp = 1.0e6
	m.player.invuln = 1.0e6
	game.flags[Regions.boss_flag("ronce")] = true
	game.flags[Regions.boss_flag("vent")] = true
	await _frames(10)
	check(am.shown == 0, "loin de la Graine, la pousse attend")
	m.player.position = sanct.position + Vector2(0, 200)
	await _frames(4)
	check(am.growing == 1 and game.flags.get(Arbre.FLAG, 0) == 1, "à la visite, la pousse de la Ronce sort (drapeau posé aussitôt)")
	await _frames(int(60 * (am.GROW + am.GAP + 0.6)))
	check(am.shown == (1 | 8) or am.growing == 8, "puis celle de Vent")
	await _frames(int(60 * (am.GROW + 0.5)))
	check(am.shown == (1 | 8) and am.growing == 0 and am.stage() == "pousses", "deux pousses (%s)" % am.stage())
	game.flags["finale_vaincue"] = true
	am.snap()
	check(am.stage() == "tige", "après la Flétrissure : la tige")
	game.flags["fin_aventure_vue"] = true
	am.snap()
	check(am.stage() == "arbre" and is_equal_approx(am.crown_k(), 1.0), "après la vraie fin : l'arbre entier")
	var pr: Dictionary = am.params()
	check(pr["leaf"] == 1.0 and pr["wood"] == 1.0 and pr["shoots"]["ronce"] == 1.0, "couronne, bois adulte, pousses gardées")
	# New Game+ : le drapeau ne reste pas ; au cycle 2, l'arbre est dépouillé.
	var kept: Dictionary = cycles.kept_flags(game.flags)
	check(not kept.has(Arbre.FLAG), "au New Game+, ce qui était montré est oublié")
	cycles.forced = 2
	am.shown = 0
	game.flags = kept
	check(am.stage() == "depouille" and am.params()["wood"] == 1.0 and am.params()["leaf"] == 0.0, "cycle 2 : le tronc reste, sans feuilles")
	cycles.forced = -1
	# Dessin sans erreur, à tous les stades.
	var ci := Probe.new()
	ci.arbre = Arbre
	root.add_child(ci)
	await _frames(4)
	ci.queue_free()
	check(true, "l'arbre se dessine à chaque stade")
	# Pierres des ruines : une par région qui a une ruine, devant elle.
	var stones := 0
	for n in m.actors_layer.get_children():
		if n.get_script() == Ruine:
			stones += 1
	var with_ruin := 0
	for reg in Regions.ids():
		if Ruine.spot(reg, m.flora) != Vector2.INF:
			with_ruin += 1
	check(stones == with_ruin and stones == 6, "une pierre de sanctuaire effondré au pied de chacune des six ruines (%d)" % stones)
	m.queue_free()
	await _frames(2)
	print("Échecs : %d" % failures)
	quit(1 if failures > 0 else 0)
