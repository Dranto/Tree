## Test des souvenirs d'un cycle à l'autre (worldbuilding W4, 5/12) : le masque du héros noté à la fin du cycle (masques.gd › cycle_note) et posé intact au pied de la pierre de la Flétrissure au cycle suivant, portable sans les dix, hors de tout compte ; le stade des arènes guéries gardé (descente_traces.gd › note_cycle, souvenir fané dans l'arène) ; le nom pâle sous le chiffre du cycle (world_ending.gd).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/cycle_souvenirs_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const HeroLook = preload("res://scripts/hero_look.gd")
const Traces = preload("res://scripts/world_art/descente_traces.gd")
const Regions = preload("res://scripts/regions.gd")

var failures := 0
var game
var cycles
var etages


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
	game = root.get_node("Game")
	cycles = root.get_node("Cycles")
	etages = root.get_node("Etages")
	game.reset()
	_note()
	_traces()
	await _cycle_deux()
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _note() -> void:
	print("Fin de cycle : le masque et les arènes sont notés")
	var look := {"voie": {"seve": 0.7, "ronce": 0.3}, "evol": 0.72}
	var flags := {}
	Masques.cycle_note(1, look, flags)
	check(str(flags.get("masque_cycle_1", "")) == "seve:0.72", "branche dominante et palier : %s" % str(flags.get("masque_cycle_1", "")))
	check(Masques.cycle_ids(flags) == ["cycle_1"], "un masque du héros")
	check(not Masques.hung("cycle_1", flags) and Masques.cycles_to_lay(flags) == ["cycle_1"], "pas encore posé")
	flags["masque_cycle_1_pierre"] = true
	check(Masques.cycle_ids(flags) == ["cycle_1"], "le drapeau de pose n'est pas un second masque")
	check(Masques.cycles_laid(flags) == ["cycle_1"], "posé")
	var lk := Masques.cycle_look("cycle_1", flags)
	check(lk["voie"] == {"seve": 1.0} and is_equal_approx(lk["evol"], 0.72), "son apparence se relit")
	check(Masques.cycle_look("cycle_9", flags)["voie"].is_empty(), "inconnu : le masque de départ")
	check(Masques.found_count(flags) == 0 and Masques.hung_count(flags) == 0, "hors des dix : aucun compte ne bouge")
	check(Masques.wear_open(flags) and not Masques.can_wear(flags), "porter est ouvert sans les dix")
	var kept: Dictionary = cycles.kept_flags({"masque_cycle_1": "seve:0.72", "masque_cycle_1_pierre": true, "trace_ronce": 2, "boss": true})
	check(kept.has("masque_cycle_1") and kept.has("masque_cycle_1_pierre") and kept.has("trace_ronce") and not kept.has("boss"), "gardés au New Game+")


func _traces() -> void:
	print("Souvenir des arènes")
	var flags := {}
	Traces.note_cycle(flags)
	check(Traces.souvenir("ronce", flags) == 0, "rien de guéri, rien de noté")
	flags[Regions.boss_flag("ronce")] = true
	Traces.note_cycle(flags)
	check(Traces.souvenir("ronce", flags) == 1, "arène guérie : stade 1")
	check(Traces.souvenir("spore", flags) == 0, "les autres régions : rien")
	flags[Traces.true_form_flag("ronce")] = true
	Traces.note_cycle(flags)
	check(Traces.souvenir("ronce", flags) == 2, "sa vraie forme vaincue aussi : stade 2")
	flags.erase(Traces.true_form_flag("ronce"))
	Traces.note_cycle(flags)
	check(Traces.souvenir("ronce", flags) == 2, "un cycle moins avancé ne baisse pas le souvenir")


func _cycle_deux() -> void:
	print("Au cycle 2 : la Graine")
	etages.forced = 0
	game.reset()
	game.cycle = 1
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	# Le cycle 1 fini : le passage au cycle 2 note le masque et les arènes.
	game.flags[Regions.boss_flag("vent")] = true
	var n: int = cycles.advance_state()
	check(n == 2 and game.flags.has("masque_cycle_1"), "le passage au cycle 2 note le masque du cycle 1")
	check(Traces.souvenir("vent") >= 1, "et l'arène de Vent guérie")
	check(not game.flags.has(Regions.boss_flag("vent")), "le reste de l'aventure est remis à zéro")
	var mg = m.masques_graine
	mg.sync_cycles()
	var sanct = m.sanctuary("graine")
	check(mg != null and mg.where.has("cycle_1"), "la pierre de la Flétrissure attend le masque du héros")
	var kinds: Array = sanct.guardian_kinds
	check(int(mg.where["cycle_1"][0]) == kinds.find("fletrissure"), "c'est la pierre de la Flétrissure")
	m.player.position = sanct.position + Vector2(0, 40)
	m.player.hp = 1.0e6
	m.player.invuln = 1.0e6
	await _frames(60 * 4)
	check(Masques.hung("cycle_1"), "à la visite, il se pose")
	check(Masques.hung_count() == 0 and Masques.found_count() == 0, "sans toucher aux dix masques")
	check(not game.flags.get(Masques.GRAFT_FLAG, false), "ni à la greffe des masques")
	check(mg.wearable_on(int(mg.where["cycle_1"][0])) == ["cycle_1"], "il se porte")
	var i: int = mg.where["cycle_1"][0]
	var before: String = HeroLook.body_key(HeroLook.current())
	m.player.position = sanct.position + mg.spot_pos(i)
	await _frames(int(60 * (mg.HOLD + 0.3)))
	check(Masques.worn() == "cycle_1", "se tenir devant la pierre le fait porter (%s)" % Masques.worn())
	check(HeroLook.current().get("masque", "") == "cycle_1" and HeroLook.body_key(HeroLook.current()) != before, "l'apparence du héros le porte")
	await _frames(2)
	m.player.queue_redraw()
	mg.queue_redraw()
	for h in mg.hooks:
		h.queue_redraw()
	await _frames(3)
	mg.wear("")
	check(Masques.worn() == "", "le masque du build revient")
	print("Au cycle 2 : le nom pâle sous le chiffre")
	var ending = m.quest_ui.world_ending
	game.flags["cycle_wave"] = 2
	ending.setup_numeral()
	cycles.end_wave()
	ending.t = ending.TITLE_AT + ending.GROW + 1.0
	check(ending.numeral and ending.title == "II", "le chiffre II est écrit")
	ending.queue_redraw()
	await _frames(3)
	check(ending.MEMORY_SIZE < ending.NUMERAL_SIZE and ending.MEMORY_ALPHA < 0.5, "le nom du jeu est pâle et plus petit")
	print("Au cycle 2 : l'arène garde l'empreinte")
	var arena = m.arenas.get("vent")
	check(arena != null and Traces.souvenir("vent") == 1, "l'arène de Vent a son souvenir")
	if arena != null:
		arena.queue_redraw()
		await _frames(3)
	m.queue_free()
	await _frames(2)
