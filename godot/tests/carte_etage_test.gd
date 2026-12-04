## Test de la carte (touche M) pour les trouvailles, les masques d'avant et les étages : en surface, une
## trouvaille vue paraît (signe creux) ; sous terre, la carte montre l'étage où l'on est (chambres, puits,
## gardiens, faille une fois ouverte) et ce qui y reste à trouver une fois l'étage fait.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/carte_etage_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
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


func _new_main():
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	return m


func _texts(n: Node, out: Array) -> Array:
	if n is Label:
		out.append(n.text)
	for c in n.get_children():
		_texts(c, out)
	return out


## Un masque d'avant posé comme le fera son thread : groupe « masque », « id » et « etage ».
func _mask(id: String, etage: int, at: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar id := \"\"\nvar etage := 0\n"
	s.reload()
	var n: Node2D = s.new()
	n.set("id", id)
	n.set("etage", etage)
	n.position = at
	n.add_to_group("masque")
	return n


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	await _surface()
	await _etage()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _surface() -> void:
	print("Surface : trouvailles et masques")
	game.reset()
	var m = await _new_main()
	var wm = m.quest_ui.world_map
	check(wm._etage() == 0, "en surface, la carte montre le monde")
	var curios: Array = m.get_tree().get_nodes_in_group("curiosite").filter(func(c): return c.etage == 0 and c.region == "ronce")
	check(curios.size() >= 1, "des trouvailles sont posées dans Ronce (%d)" % curios.size())
	check(not wm.shown_kinds(0).has("curio"), "aucune trouvaille vue : rien sur la carte")
	var c = curios[0]
	game.flags["curio_%s_vu" % c.id] = true
	check(wm.shown_kinds(0).has("curio") and not wm.shown_kinds(0).has("remaining"), "une trouvaille vue : son signe paraît, sans cercle")
	game.flags.erase("curio_%s_vu" % c.id)
	var mask := _mask("essai_masque", 0, c.position + Vector2(60, 0))
	m.add_child(mask)
	check(not wm.shown_kinds(0).has("mask"), "masque pas encore ramassé, boss debout : caché")
	game.flags["ronce_boss_vaincu"] = true
	var k: Dictionary = wm.shown_kinds(0)
	check(k.has("curio") and k.has("mask") and k.has("remaining"), "boss de Ronce vaincu : trouvailles et masque restants cerclés : %s" % [k])
	game.flags["masque_essai_masque"] = true
	check(wm._spot_state(mask, wm._spot_kinds()[4], 0) == 1, "masque ramassé : signe plein, plus restant")
	m.quest_ui.toggle("carte")
	await _frames(2)
	var texts := _texts(wm._legend, [])
	check("Trouvaille" in texts and "Masque d'avant" in texts and "Reste à trouver" in texts, "légende : trouvaille, masque, reste à trouver (%s)" % [texts.slice(-8)])
	m.quest_ui.close()
	m.queue_free()
	await _frames(2)
	game.reset()


func _etage() -> void:
	print("Sous terre : la carte de l'étage")
	etages.forced = 1
	var m = await _new_main()
	var wm = m.quest_ui.world_map
	var em = m.etage_map
	check(m.in_etage() and wm._etage() == 1, "à l'étage I, la carte montre l'étage")
	check(wm.etage_to_map(em.ORIGIN, Vector2(600, 600)).is_equal_approx(Vector2(300, 300)), "le puits au centre du cadre")
	for rm in em.rooms:
		var p: Vector2 = wm.etage_to_map(rm["pos"], Vector2(600, 600))
		check(Rect2(0, 0, 600, 600).has_point(p), "chambre « %s » dans le cadre" % rm["id"])
	# Une trouvaille et un masque posés dans une chambre de l'étage (les threads des étages en écriront).
	var cu: Node2D = load("res://scripts/curiosite.gd").new()
	cu.id = "essai_etage"
	cu.etage = 1
	cu.position = em.room("ronce")["pos"]
	em.add_child(cu)
	var mask := _mask("essai_etage_masque", 1, em.room("vent")["pos"])
	em.add_child(mask)
	var surface_mask := _mask("essai_surface", 0, Vector2(400, 0))
	m.add_child(surface_mask)
	game.flags["masque_essai_surface"] = true
	await _frames(1)
	check(wm.shown_kinds(1).is_empty(), "rien de vu ni d'étage fait : ni trouvaille ni masque (%s)" % [wm.shown_kinds(1)])
	game.flags["curio_essai_etage_vu"] = true
	check(wm.shown_kinds(1).has("curio") and not wm.shown_kinds(1).has("mask"), "trouvaille vue : son signe ; le masque de la surface n'y est pas")
	m.quest_ui.toggle("carte")
	await _frames(3)
	var texts := _texts(wm._legend, [])
	check("Étage I" in texts and "Puits de lumière" in texts and "Gardien" in texts, "légende de l'étage : %s" % [texts])
	check("0 / 2 gardiens" in texts, "avancement : gardiens vaincus")
	check(not "Faille" in texts and not "Reste à trouver" in texts and not "La graine" in texts, "pas de faille ni de restants, pas la légende de la surface")
	m.quest_ui.close()
	for g in etages.value("gardiens", [], 1):
		game.flags[etages.flag(1, str(g))] = true
	var req: Array = etages.requirements(1)
	for id in req:
		game.flags[etages.flag(1, str(id))] = true
	check(etages.done(1), "étage I fait")
	var k: Dictionary = wm.shown_kinds(1)
	check(k.has("mask") and k.has("remaining"), "étage fait : le masque restant paraît, cerclé : %s" % [k])
	m.quest_ui.toggle("carte")
	await _frames(3)
	texts = _texts(wm._legend, [])
	# L'avancement peut suivre les gardiens des trouvailles de l'étage (« · 0 / 2 trouvailles ») : début de ligne.
	var done_line: bool = texts.any(func(x): return str(x).begins_with("2 / 2 gardiens"))
	check("Faille" in texts and "Reste à trouver" in texts and done_line, "étage fait : faille, restants, gardiens : %s" % [texts])
	m.quest_ui.close()
	m.queue_free()
	await _frames(2)
	etages.forced = -1
	game.reset()
