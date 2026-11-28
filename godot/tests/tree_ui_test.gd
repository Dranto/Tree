## Contrôles de lisibilité de l'écran de l'Arbre de vie, à la résolution de la fenêtre :
## à l'ouverture, en vue moyenne et en vue proche, aucun libellé hors de l'écran ni sur un autre,
## les six noms de branches visibles à l'ouverture, et une infobulle toujours dans l'écran.
## Lancer : tools/godot.sh --xvfb --resolution 1600x900 -s res://tests/tree_ui_test.gd [-- --shots=DOSSIER]
## Avec --shots, enregistre une capture de chaque vue dans DOSSIER.
extends SceneTree

var failures := 0
var shots := ""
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
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.get_slice("=", 1)
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(5)
	var game = root.get_node("Game")
	game.add_xp(300.0)
	var ui = main.tree_ui
	var res := "%dx%d" % [root.size.x, root.size.y]
	print("Arbre de vie à %s (zone d'interface %s)" % [res, ui.size])
	ui.toggle()
	await _frames(3)
	check(not main.hud.is_visible_in_tree(), "le HUD est masqué quand l'arbre est ouvert")
	await _view(ui, "ouverture", res, 6)
	var zooms := {"moyen": 0.5, "proche": 1.1}
	for z in zooms:
		ui.zoom = zooms[z]
		ui.cam = game.tree.nodes[0]["pos"] + Vector2(260, 120)
		await _view(ui, z, res, 0)
	ui.zoom = 0.1
	check(ui.zoom >= ui.fit_zoom() * 0.8, "le zoom ne descend pas sous la vue d'ensemble")
	ui.cam = Vector2(100000, 0)
	check(ui.cam.length() <= ui._extent() + 1.0, "on ne peut pas s'éloigner de l'arbre")
	# Infobulles aux quatre coins et sur un nœud clé au texte long.
	ui.fit_view()
	for m in [Vector2(5, 70), Vector2(ui.size.x - 5, 70), Vector2(5, ui.size.y - 5), ui.size - Vector2(5, 5)]:
		for id in [1, _keystone(game)]:
			ui.hover = id
			ui.mouse = m
			var lines: Array = ui.tooltip_lines(game.tree.nodes[id], ui._states[id])
			var r: Rect2 = ui.tooltip_rect(lines)
			check(Rect2(Vector2.ZERO, ui.size).encloses(r), "infobulle du nœud %d dans l'écran (souris en %s)" % [id, m])
	ui.hover = _keystone(game)
	ui.mouse = ui.size - Vector2(5, 5)
	await _frames(4)
	await _shot("infobulle_coin", res)
	await _legend_checks(ui, game)
	await _detail_checks(ui, game)
	await _wheel_checks(ui)
	ui.toggle()
	await _frames(2)
	check(main.hud.is_visible_in_tree(), "le HUD réapparaît à la fermeture")
	print("RÉSULTAT ", "ok" if failures == 0 else "%d échec(s)" % failures)
	quit(1 if failures > 0 else 0)


## Légende des formes (jalon 14.5 L) : ouverte à la première ouverture de l'arbre, dans l'écran sans
## toucher la couronne de greffes, repliée ensuite ; un clic la rouvre ; Maj maintenue la déplie.
func _legend_checks(ui, game) -> void:
	var lg = ui.legend
	var flag: String = lg.FLAG
	var screen := Rect2(Vector2.ZERO, ui.size)
	check(lg.visible and lg.expanded(), "la légende des formes est ouverte à la première ouverture de l'arbre")
	check(screen.encloses(lg.get_rect()), "la légende tient dans l'écran (%s)" % lg.get_rect())
	if ui.grafts_panel.visible:
		check(not lg.get_global_rect().intersects(ui.grafts_panel.get_global_rect()), "la légende ne recouvre pas la couronne de greffes")
	check(lg.get_rect().position.y > ui.HEADER_H + ui.TOOLBAR_H, "la légende reste sous le bandeau des outils")
	ui.toggle()
	await _frames(2)
	check(bool(game.flags.get(flag, false)), "fermer l'arbre replie la légende pour les fois suivantes")
	ui.toggle()
	await _frames(2)
	check(not lg.expanded(), "à la réouverture, la légende est repliée (titre seul)")
	check(screen.encloses(lg.get_rect()), "la légende repliée tient dans l'écran")
	ui.set_detail_key(true)
	check(lg.expanded(), "Maj maintenue déplie la légende")
	ui.set_detail_key(false)
	check(not lg.expanded(), "Maj relâchée la replie")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	lg._gui_input(click)
	check(lg.expanded() and not bool(game.flags.get(flag, true)), "un clic sur la légende la rouvre (choix gardé)")
	lg._gui_input(click)
	check(not lg.expanded(), "un second clic la replie")


## Détail de l'infobulle (jalon 14.5 L) : courte par défaut, avec le rappel « Maj : détails » ; Maj
## maintenue (ou L3 à la manette) déplie synergies, grappe, résonance et statistiques avant → après.
## Les mots-clés y sont colorés (segments RichText).
func _detail_checks(ui, game) -> void:
	var nodes: Array = game.tree.nodes
	var target := -1
	for n in nodes:
		if n["branch"] >= 0 and n["cluster"] != "" and not game.allocated.has(n["id"]) and not ui._locks.has(n["id"]):
			target = n["id"]
			break
	check(target >= 0, "un nœud de grappe à apprendre pour l'infobulle")
	if target < 0:
		return
	var n: Dictionary = nodes[target]
	var st: String = ui._state(target)
	var short: Array = ui.tooltip_lines(n, st, false)
	var full: Array = ui.tooltip_lines(n, st, true)
	check(full.size() > short.size(), "l'infobulle détaillée est plus longue (%d > %d lignes)" % [full.size(), short.size()])
	var last: Array = short[-1]
	check(last.size() > 4 and last[4] == "touche" and ui._key_part(last[0]) != "", "l'infobulle courte finit par le rappel de la touche (« %s »)" % last[0])
	check(not full.any(func(l): return l.size() > 4), "pas de rappel dans l'infobulle détaillée (clavier)")
	var texts := full.map(func(l): return l[0])
	check(texts.any(func(t): return t.begins_with(Loc.t("Grappe"))), "le détail montre la grappe")
	check(not short.any(func(l): return l[0].begins_with(Loc.t("Grappe"))), "l'infobulle courte ne la montre pas")
	var colored := false
	for id in range(mini(200, nodes.size())):
		for l in ui.tooltip_lines(nodes[id], ui._state(id), true):
			if l.size() > 3 and l[3].size() > 1:
				colored = true
	check(colored, "des mots-clés sont colorés dans les infobulles de l'arbre")
	var too_wide: Array = full.filter(func(l): return ui._line_width(l) > ui.TOOLTIP_MAX_W + 1.0)
	check(too_wide.is_empty(), "lignes du détail dans la largeur de l'infobulle (%s)" % str(too_wide.map(func(l): return l[0])))
	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.physical_keycode = KEY_SHIFT
	key.pressed = true
	ui._input(key)
	check(ui.detail, "Maj enfoncée déplie l'infobulle")
	key.pressed = false
	ui._input(key)
	check(not ui.detail, "Maj relâchée la replie")
	ui.toggle_detail_pad()
	check(ui.detail, "L3 (manette) déplie l'infobulle")
	ui.toggle_detail_pad()
	check(not ui.detail, "L3 à nouveau la replie")
	ui.toggle_detail_pad()
	ui.toggle()
	ui.toggle()
	await _frames(2)
	check(not ui.detail, "fermer l'arbre replie le détail")


## Molette (retour du premier testeur) : elle zoome sur l'arbre, mais pas sur un panneau posé par-dessus.
func _wheel_checks(ui) -> void:
	ui.hover = -1
	check(await _wheel_zooms(ui, Vector2(ui.size.x * 0.5, ui.size.y * 0.6)), "la molette zoome sur l'arbre")
	for which in ["summary", "builds"]:
		if which == "summary":
			ui.panels.set_summary_visible(true)
		else:
			ui.panels.set_builds_visible(true)
		await _frames(3)
		var panel: Control = ui.panels.summary_panel if which == "summary" else ui.panels.builds_panel
		var r := panel.get_global_rect()
		var any := false
		for k in [0.15, 0.5, 0.85]:
			if await _wheel_zooms(ui, r.position + r.size * Vector2(0.5, k)):
				any = true
		check(not any, "la molette sur le panneau %s ne zoome pas l'arbre" % which)
	ui.panels.set_builds_visible(false)
	ui.panels.set_summary_visible(false)
	await _frames(2)


func _wheel_zooms(ui, canvas_pos: Vector2) -> bool:
	var z: float = ui.zoom
	ui._zoom_goal = 0.0
	var pos: Vector2 = root.get_final_transform() * canvas_pos
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	root.push_input(mm)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev)
	await _frames(2)
	var moved: bool = ui._zoom_goal != 0.0 or absf(ui.zoom - z) > 0.0001
	ui._zoom_goal = 0.0
	ui.zoom = z
	return moved


func _keystone(game) -> int:
	for n in game.tree.nodes:
		if n["type"] == "keystone" and n["key"] == "pas_du_vent":
			return n["id"]
	return 1


func _view(ui, view_name: String, res: String, branches: int) -> void:
	await _frames(3)
	var rects: Array = ui.label_rects
	var area: Rect2 = ui._view_area()
	var inside := true
	var overlap := 0
	for i in rects.size():
		if not area.encloses(rects[i]):
			inside = false
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				overlap += 1
	print("  vue %s : zoom %.3f, %d libellés" % [view_name, ui.zoom, rects.size()])
	check(rects.size() > 0, "vue %s : des libellés sont affichés" % view_name)
	check(inside, "vue %s : aucun libellé hors de l'écran" % view_name)
	check(overlap == 0, "vue %s : aucun libellé sur un autre (%d chevauchements)" % [view_name, overlap])
	if branches > 0:
		var names := 0
		for l in ui.layout_labels():
			if l[2] == ui.FONT_BRANCH:
				names += 1
		check(names == branches, "vue %s : les %d noms de branches sont visibles (%d)" % [view_name, branches, names])
	await _shot(view_name, res)


func _shot(shot_name: String, res: String) -> void:
	if shots == "":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shots)
	img.save_png("%s/arbre_%s_%s.png" % [shots, res, shot_name])
