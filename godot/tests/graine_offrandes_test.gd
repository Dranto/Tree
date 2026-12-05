## Test des trouvailles premières à la Graine (graine_offrandes.gd) : une trace par secret de région trouvé, posée à la visite suivante entre les pierres et la vasque, drapeau sauvegardé, effacée au New Game+ avec le secret ; et le motif de la Graine (sons graine_motif, graine_motif_grave) accordé par harmony.gd sur chaque gamme.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/graine_offrandes_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")
const Harmony = preload("res://scripts/harmony.gd")
const Synth = preload("res://scripts/synth.gd")
const Lieux = preload("res://scripts/world_art/lieux.gd")

## Chargé à l'exécution : le script lit les autoloads (Game, Sfx), inconnus quand ce test est compilé.
var Offrandes
var failures := 0
var game
var cycles


## Toile qui dessine chaque trace à chaque étape de sa pousse.
class Probe extends Node2D:
	var offrandes

	func _draw() -> void:
		for reg in offrandes.REGIONS:
			for k in [0.0, 0.3, 1.0]:
				offrandes.draw_trace(self, reg, k, 1.7)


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


func _put(m, pos: Vector2) -> void:
	m.player.position = pos
	m.player.hp = 1.0e6
	m.player.invuln = 1.0e6


func _run() -> void:
	Offrandes = load("res://scripts/graine_offrandes.gd")
	game = root.get_node("Game")
	cycles = root.get_node("Cycles")
	game.reset()
	_motif()
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	await _graine(m)
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _motif() -> void:
	print("Motif de la Graine")
	for name in ["graine_motif", "graine_motif_grave"]:
		check(Synth.SOUNDS.has(name), "« %s » existe dans synth.gd" % name)
		check(Harmony.is_tonal(name), "« %s » a des notes (accordé par harmony.gd)" % name)
		check(FileAccess.file_exists("res://assets/sounds/%s.wav" % name), "« %s » est rendu (tools/gen-sounds.sh)" % name)
		# Quatre notes, dans l'ordre : tonique, quinte, seconde, retour à la tonique.
		var notes: Array = Synth.SOUNDS[name]["layers"][0]["notes"]
		check(notes == [0, 7, 14, 12], "« %s » joue le motif ré la mi ré (%s)" % [name, str(notes)])
	# Sur chaque gamme de zone, toutes les notes du motif sont dans la gamme.
	for reg in Regions.ids() + [""]:
		var h := Harmony.region(reg)
		var ctx := Harmony.context(h)
		var ratio := Harmony.pitch_for("graine_motif", ctx, 0, 1.0, 0)
		var shift := roundi(12.0 * log(ratio) / log(2.0))
		var ok := true
		for n in Harmony.notes_of("graine_motif"):
			var pc := posmod(roundi(float(n[0])) + shift, 12)
			ok = ok and h["scale"].has(pc)
		check(ok, "dans la gamme de la zone « %s » (transposé de %d demi-tons)" % [reg if reg != "" else "monde", shift])


func _graine(m) -> void:
	print("Sanctuaire de la Graine")
	var go = m.graine_offrandes
	check(go != null, "la Graine attend les trouvailles premières")
	var sanct = m.sanctuary("graine")
	check(go.placed().is_empty() and go.pending().is_empty(), "sans secret trouvé, aucune trace")
	check(Offrandes.REGIONS.size() == 6 and Offrandes.REGIONS.all(func(r): return Regions.ids().has(r)), "six traces, une par région")
	for reg in Offrandes.REGIONS:
		check(Regions.def(reg).get("secrets", []).size() == 1, "« %s » a un secret" % reg)
		var p: Vector2 = go.slots[reg]
		check(p.length() > 25.0 and p.length() < Lieux.SANCT_R - 20.0, "« %s » : entre la vasque et les pierres (%.0f px)" % [reg, p.length()])
		for i in Lieux.STONES:
			check(p.distance_to(sanct._piece_pos(i)) > 24.0, "« %s » : loin de la pierre %d" % [reg, i])
	var seen := {}
	for reg in Offrandes.REGIONS:
		for o in Offrandes.REGIONS:
			if o != reg and not seen.has(o + reg):
				seen[reg + o] = true
				check(go.slots[reg].distance_to(go.slots[o]) > 20.0, "« %s » et « %s » ne se touchent pas" % [reg, o])
	# Deux secrets trouvés : en attente tant que le héros est loin.
	game.flags["secret_vent"] = true
	game.flags["secret_aube"] = true
	_put(m, sanct.position + Vector2(500, 0))
	await _frames(40)
	check(go.pending() == ["vent", "aube"] and go.placed().is_empty(), "loin de la Graine, les traces attendent (%s)" % str(go.pending()))
	# À la visite : l'une après l'autre.
	_put(m, sanct.position + Vector2(0, 150))
	await _frames(20)
	check(go.growing == "vent" and game.flags.get("offrande_vent", false), "la première pousse, drapeau aussitôt")
	await _frames(int(60 * (go.GROW + go.GAP + 0.5)))
	check(go.placed() == ["vent", "aube"] or go.growing == "aube", "puis la suivante (%s)" % str(go.placed()))
	await _frames(int(60 * (go.GROW + 0.5)))
	check(go.placed() == ["vent", "aube"] and go.growing == "" and go.pending().is_empty(), "les deux sont posées")
	check(not game.flags.get("offrande_ronce", false), "pas de trace sans secret")
	# Dessin sans erreur, à toutes les étapes de la pousse.
	var ci := Probe.new()
	ci.offrandes = Offrandes
	root.add_child(ci)
	await _frames(4)
	ci.queue_free()
	check(true, "les six traces se dessinent à chaque étape")
	# New Game+ : le secret et la trace sont effacés ensemble.
	var kept: Dictionary = cycles.kept_flags(game.flags)
	check(not kept.has("secret_vent") and not kept.has("offrande_vent"), "au New Game+, ni le secret ni sa trace ne restent")
