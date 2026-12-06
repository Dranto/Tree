## Outils de l'écran de l'Arbre de vie : recherche, chemin au survol, aperçu des statistiques,
## résumé du build, mode plan et annulation. La logique est dans tree_planner.gd ; ici, seulement
## l'interface (nœuds Control avec UiTheme) et ce que l'écran de l'arbre doit dessiner en plus.
##
## Branchement dans tree_ui.gd (quelques appels) :
##   panels.click(id) / panels.right_click(id)   au lieu de Game.allocate / Game.refund
##   panels.draw_overlay(c)                       sur la couche animée de l'arbre (repère de l'arbre)
##   panels.tooltip_lines(n, st)                  lignes ajoutées à l'infobulle
##   panels.captures_keys()                       vrai pendant la saisie dans la recherche
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const TreePlanner = preload("res://scripts/tree_planner.gd")
const Demo = preload("res://scripts/demo.gd")
const TreeBuilds = preload("res://scripts/tree_builds.gd")
const TreeHero = preload("res://scripts/tree_hero.gd")

const PATH_OK := Color("7fd36b")
const PATH_SHORT := Color("e0675e")
const PLAN := Color("f2d06b")
const MATCH := Color("8fd8ff")
const DIM := Color(0.731, 0.683, 0.574)

## Écran de l'arbre (tree_ui.gd) : on lit hover, zoom, cam et t, et on dessine sur sa couche animée.
var ui
## Calque où dessiner pendant draw_overlay (repère de l'arbre).
var _c: CanvasItem
var planner
var plan_mode := false
var matches: Array = []
var match_set: Dictionary = {}
var match_index := -1

var search: LineEdit
var count_label: Label
var plan_button: Button
## Boutons de la barre d'outils, dans l'ordre (zone « outils » de la manette, tree_pad.gd).
var _bar_buttons: Array = []
var clear_button: Button
var undo_button: Button
var summary_button: Button
var builds_button: Button
## Builds enregistrés (tree_builds.gd), à la place du résumé en haut à droite.
var builds_panel: PanelContainer
var hero_button: Button
## Le héros et ce que changerait le nœud survolé (tree_hero.gd), même place que le résumé.
var hero_panel: PanelContainer
var plan_bar: PanelContainer
var plan_label: Label
var commit_button: Button
var summary_panel: PanelContainer
var summary_box: VBoxContainer
var message: Label
var message_time := 0.0

var _preview_key := ""
var _preview := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _theme()
	planner = TreePlanner.new(Game)
	planner.plan_changed.connect(_on_plan_changed)
	Game.tree_changed.connect(_on_tree_changed)

	var column := VBoxContainer.new()
	column.position = Vector2(16, 74)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bar)
	search = LineEdit.new()
	search.placeholder_text = "Rechercher : nom, statistique, effet…"
	search.custom_minimum_size = Vector2(330, 0)
	search.clear_button_enabled = true
	search.context_menu_enabled = false
	search.text_changed.connect(_on_search_changed)
	search.text_submitted.connect(func(_t): next_match(-1 if Input.is_key_pressed(KEY_SHIFT) else 1))
	bar.add_child(search)
	count_label = Label.new()
	count_label.custom_minimum_size = Vector2(96, 0)
	count_label.add_theme_color_override("font_color", DIM)
	bar.add_child(count_label)
	_bar_buttons.append(_button(bar, Loc.key("Précédent"), func(): next_match(-1)))
	_bar_buttons.append(_button(bar, Loc.key("Suivant"), func(): next_match(1)))
	plan_button = _button(bar, Loc.key("Mode plan"), Callable())
	plan_button.toggle_mode = true
	plan_button.toggled.connect(set_plan_mode)
	_bar_buttons.append(plan_button)
	undo_button = _button(bar, Loc.key("Annuler"), undo)
	_bar_buttons.append(undo_button)
	summary_button = _button(bar, Loc.key("Statistiques"), Callable())
	summary_button.toggle_mode = true
	summary_button.toggled.connect(set_summary_visible)
	_bar_buttons.append(summary_button)
	builds_button = _button(bar, Loc.key("Builds"), Callable())
	builds_button.toggle_mode = true
	builds_button.toggled.connect(set_builds_visible)
	_bar_buttons.append(builds_button)
	hero_button = _button(bar, Loc.key("Héros"), Callable())
	hero_button.toggle_mode = true
	hero_button.toggled.connect(set_hero_visible)
	_bar_buttons.append(hero_button)
	# Avec près de 900 nœuds, on se perd vite en zoomant : un bouton (et la touche Origine) recadre l'arbre entier.
	_bar_buttons.append(_button(bar, Loc.key("Vue d'ensemble"), func(): ui.glide_fit()))

	plan_bar = PanelContainer.new()
	plan_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(plan_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	plan_bar.add_child(row)
	plan_label = Label.new()
	row.add_child(plan_label)
	commit_button = _button(row, Loc.key("Valider le plan"), commit_plan)
	clear_button = _button(row, Loc.key("Effacer"), func(): planner.plan_clear())

	message = Label.new()
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message.add_theme_color_override("font_color", UiTheme.GOLD)
	message.add_theme_font_size_override("font_size", 18)
	column.add_child(message)

	summary_panel = PanelContainer.new()
	summary_panel.visible = false
	summary_panel.anchor_left = 1.0
	summary_panel.anchor_right = 1.0
	summary_panel.anchor_bottom = 1.0
	summary_panel.offset_left = -396.0
	summary_panel.offset_right = -16.0
	summary_panel.offset_top = 74.0
	summary_panel.offset_bottom = -16.0
	add_child(summary_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	summary_panel.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 16)
	scroll.add_child(margin)
	summary_box = VBoxContainer.new()
	summary_box.add_theme_constant_override("separation", 4)
	margin.add_child(summary_box)

	builds_panel = TreeBuilds.new()
	builds_panel.ui = ui
	builds_panel.panels = self
	builds_panel.visible = false
	add_child(builds_panel)
	hero_panel = TreeHero.new()
	hero_panel.ui = ui
	hero_panel.panels = self
	hero_panel.visible = false
	add_child(hero_panel)
	Game.build_switched.connect(func(_i): planner.clear_undo())
	# Défaire un apprentissage est gratuit tant que l'arbre reste ouvert : la pile se vide à la fermeture.
	if ui != null and ui.has_signal("toggled"):
		ui.toggled.connect(_on_tree_toggled)

	_refresh()


func _theme() -> Theme:
	var t: Theme = UiTheme.make()
	t.default_font_size = 15
	var normal: StyleBoxFlat = UiTheme.box(Color(UiTheme.PAPER.lightened(0.04), 0.95), Color(UiTheme.GOLD, 0.25))
	var focus: StyleBoxFlat = UiTheme.box(Color(UiTheme.PAPER.lightened(0.04), 0.95), UiTheme.GOLD)
	for sb in [normal, focus]:
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
	t.set_stylebox("normal", "LineEdit", normal)
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", UiTheme.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.671, 0.627, 0.526, 0.8))
	t.set_color("caret_color", "LineEdit", UiTheme.GOLD)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb: StyleBoxFlat = t.get_stylebox(state, "Button").duplicate()
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		t.set_stylebox(state, "Button", sb)
	var panel: StyleBoxFlat = UiTheme.box(Color(UiTheme.PAPER, 0.96), Color(UiTheme.GOLD, 0.3), 1, 8)
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	panel.content_margin_top = 8
	panel.content_margin_bottom = 8
	t.set_stylebox("panel", "PanelContainer", panel)
	return t


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if action.is_valid():
		b.pressed.connect(action)
	parent.add_child(b)
	return b


## Contrôles de la zone « outils » à la manette : la recherche, les boutons de la barre, puis ceux
## de la barre du plan quand elle est visible.
func pad_controls() -> Array:
	var out: Array = [search]
	out.append_array(_bar_buttons)
	if plan_bar.visible:
		out.append_array([commit_button, clear_button])
	return out


# --- Clavier ---

## Vrai pendant la saisie dans la recherche : l'écran de l'arbre ne doit pas se fermer sur « T ».
func captures_keys() -> bool:
	if not is_visible_in_tree():
		return false
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit and is_ancestor_of(f)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var mb := event as InputEventMouseButton
	var focused := get_viewport().gui_get_focus_owner()
	if mb and mb.pressed and focused is LineEdit and is_ancestor_of(focused) and not focused.get_global_rect().has_point(mb.position):
		focused.release_focus()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if focused is LineEdit and is_ancestor_of(focused):
		if key.keycode == KEY_ESCAPE:
			focused.release_focus()
			get_viewport().set_input_as_handled()
		return
	if key.is_command_or_control_pressed() and key.keycode == KEY_F:
		search.grab_focus()
		search.select_all()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_HOME:
		ui.glide_fit()
		get_viewport().set_input_as_handled()
	elif key.is_command_or_control_pressed() and key.keycode == KEY_Z:
		undo()
		get_viewport().set_input_as_handled()
	elif (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER) and not matches.is_empty():
		next_match(-1 if key.shift_pressed else 1)
		get_viewport().set_input_as_handled()


## Découverte discrète des boutons de l'arbre (jalon 14.5, lot U) : un anneau de sève pulse autour de
## « Statistiques », puis de « Builds », jusqu'au premier clic (drapeaux « tuto_resume », « tuto_builds »
## dans Game.flags). Jamais de texte, jamais de pause ; « Afficher les aides » coupe tout.
const HINT_MIN_NODES := 4
const HINT_BUILDS_NODES := 12
const HINT_MAX_SHOW := 20.0
var _hint_step := ""
var _hint_shown := 0.0
var _hint_alpha := 0.0
var _hint_t := 0.0
var _hint_layer: Control


## Étape de découverte due ("" : aucune) : le résumé d'abord, puis les builds.
func hint_due() -> String:
	if not Settings.show_hints:
		return ""
	if not bool(Game.flags.get("tuto_resume", false)):
		return "resume" if Game.allocated.size() >= HINT_MIN_NODES else ""
	if not bool(Game.flags.get("tuto_builds", false)) and Game.allocated.size() >= HINT_BUILDS_NODES:
		return "builds"
	return ""


func hint_button(step: String) -> Button:
	return summary_button if step == "resume" else builds_button


func _update_hint(delta: float) -> void:
	if not bool(Game.flags.get("tuto_resume", false)) and summary_panel.visible:
		Game.flags["tuto_resume"] = true
	if not bool(Game.flags.get("tuto_builds", false)) and builds_panel.visible:
		Game.flags["tuto_builds"] = true
	var due := hint_due() if is_visible_in_tree() else ""
	if due != _hint_step:
		_hint_step = due
		_hint_shown = 0.0
	if _hint_step != "":
		_hint_shown += delta
		if _hint_shown > HINT_MAX_SHOW:
			# Montré assez longtemps : on ne harcèle pas.
			Game.flags["tuto_" + _hint_step] = true
			_hint_step = ""
	_hint_alpha = move_toward(_hint_alpha, 1.0 if _hint_step != "" else 0.0, delta * 3.0)
	_hint_t += delta
	if _hint_layer == null:
		_hint_layer = Control.new()
		_hint_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_hint_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint_layer.draw.connect(_draw_hint)
		add_child(_hint_layer)
	if _hint_alpha > 0.01 or _hint_layer.get_meta("on", false):
		_hint_layer.set_meta("on", _hint_alpha > 0.01)
		_hint_layer.queue_redraw()


func _draw_hint() -> void:
	var step := _hint_step
	if step == "" or _hint_alpha <= 0.01:
		return
	var b := hint_button(step)
	var r := b.get_global_rect()
	r.position -= _hint_layer.get_global_rect().position
	var pulse := 0.5 + 0.5 * sin(_hint_t * 3.6)
	var col: Color = Art.ec("seve", "clair")
	var grow := 3.0 + 3.0 * pulse
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color(0, 0, 0, 0)
	ring.border_color = Color(col, _hint_alpha * (0.35 + 0.5 * pulse))
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(8)
	_hint_layer.draw_style_box(ring, r.grow(grow))


func _process(delta: float) -> void:
	_update_hint(delta)
	if is_visible_in_tree():
		undo_button.disabled = not planner.can_undo()
	if message_time > 0.0:
		message_time -= delta
		message.modulate.a = clampf(message_time, 0.0, 1.0)
		if message_time <= 0.0:
			message.text = ""


func say(text: String) -> void:
	message.text = text
	message.modulate.a = 1.0
	message_time = 3.5


# --- Recherche ---

func set_query(text: String) -> void:
	search.text = text
	_on_search_changed(text)


func _on_search_changed(text: String) -> void:
	# Démo : les nœuds sous la ronce ne se trouvent pas (on ne lit pas ce qu'ils font).
	matches = _sweep(planner.search(text).filter(func(id): return not Demo.node_closed(Game.tree.nodes[id])))
	match_set = {}
	for id in matches:
		match_set[id] = true
	match_index = -1
	_refresh()
	_redraw()


## Résultats rangés comme on parcourt l'arbre : branche par branche dans le sens des aiguilles d'une
## montre (en partant du haut), de la graine vers l'extérieur dans chaque tranche de 10°.
func _sweep(ids: Array) -> Array:
	var nodes: Array = Game.tree.nodes
	var key := func(id: int) -> Array:
		var p: Vector2 = nodes[id]["pos"]
		return [floori(fposmod(p.angle() + PI / 2.0, TAU) / deg_to_rad(10.0)), p.length_squared(), id]
	var out := ids.duplicate()
	out.sort_custom(func(a, b): return key.call(a) < key.call(b))
	return out


## Centre la caméra sur le résultat suivant (ou précédent) de la recherche. Le premier est le plus
## proche du centre de la vue ; les suivants font le tour de l'arbre (voir _sweep).
func next_match(step := 1) -> void:
	if matches.is_empty():
		return
	if match_index >= 0:
		match_index = posmod(match_index + step, matches.size())
	else:
		var best := INF
		for i in matches.size():
			var d: float = Game.tree.nodes[matches[i]]["pos"].distance_squared_to(ui.cam)
			if d < best:
				best = d
				match_index = i
	var n: Dictionary = Game.tree.nodes[matches[match_index]]
	ui.glide_to(n["pos"], 0.8 if ui.zoom < 0.5 else ui.zoom)
	_refresh()
	_redraw()


# --- Clics relayés par l'écran de l'arbre ---

func click(id: int) -> void:
	if Game.allocated.has(id):
		return
	if plan_mode:
		if planner.plan_has(id):
			var removed: int = planner.plan_remove(id)
			say(Loc.t("%d nœud(s) retiré(s) du plan") % removed)
		else:
			var added: int = planner.plan_add(id)
			say(Loc.t("%d nœud(s) ajouté(s) au plan") % added)
		return
	var path: Array = planner.path_to(id)
	if path.is_empty():
		return
	if not planner.learn_path(path):
		var missing: int = path.size() - Game.points
		say(Loc.t("Il manque %d point(s) pour ce chemin de %d nœud(s). Le mode plan permet de le préparer.") % [missing, path.size()])
	elif path.size() > 1:
		say(Loc.t("%d nœuds appris d'un coup") % path.size())


func right_click(id: int) -> void:
	if planner.plan_has(id):
		planner.plan_remove(id)
	elif Game.allocated.has(id):
		var cost: int = Game.refund_cost(id)
		if planner.forget(id):
			Sfx.play("noeud_oublie")
			if cost > 0:
				say(Loc.t("Nœud oublié : %d essence") % cost)
		elif id != 0:
			var lone: int = Game.lone_mutation_of(id)
			if lone >= 0:
				say(Loc.t("Ce nœud porte la compétence de la mutation « %s » : oublie d'abord la mutation.") % Game.SkillTree.node_name(Game.tree.nodes[lone]))
			elif not Game.can_refund(id):
				say(Loc.t("Ce nœud en relie d'autres à la graine : oublie d'abord ceux-là."))
			else:
				say(Loc.t("Oublier ce nœud coûte %d essence : il t'en manque %d. Au sanctuaire, c'est gratuit.") % [cost, cost - Game.essence()])


func undo() -> void:
	var what: String = planner.undo_label()
	if planner.undo():
		say(Loc.t("Annulé : %s") % what)


func set_plan_mode(on: bool) -> void:
	plan_mode = on
	plan_button.set_pressed_no_signal(on)
	_preview_key = ""
	_refresh()
	_redraw()


func commit_plan() -> void:
	var n: int = planner.plan_cost()
	if planner.plan_commit():
		say(Loc.t("Plan validé : %d nœuds appris") % n)
		set_plan_mode(false)


func set_summary_visible(on: bool) -> void:
	summary_panel.visible = on
	summary_button.set_pressed_no_signal(on)
	if on:
		builds_panel.visible = false
		builds_button.set_pressed_no_signal(false)
		_hide_hero()
	_refresh()


## Panneau des builds enregistrés (même place que le résumé : l'un ferme l'autre).
func set_builds_visible(on: bool) -> void:
	builds_panel.visible = on
	builds_button.set_pressed_no_signal(on)
	if on:
		summary_panel.visible = false
		summary_button.set_pressed_no_signal(false)
		_hide_hero()
		builds_panel.refresh()
	elif ui.pad != null:
		ui.pad.builds_refreshed()
	_refresh()


## Bord gauche (x global) du panneau ouvert à droite (Statistiques, Builds ou Héros), INF sans panneau :
## l'infobulle d'un nœud reste à sa gauche (tree_ui.gd, tooltip_rect).
func right_panel_left() -> float:
	var x := INF
	for p in [summary_panel, builds_panel, hero_panel]:
		if p != null and p.is_visible_in_tree():
			x = minf(x, p.get_global_rect().position.x)
	return x


## Panneau du héros (même place que le résumé et les builds : l'un ferme les autres).
func set_hero_visible(on: bool) -> void:
	hero_panel.visible = on
	hero_button.set_pressed_no_signal(on)
	if on:
		summary_panel.visible = false
		summary_button.set_pressed_no_signal(false)
		if builds_panel.visible:
			set_builds_visible(false)
	_refresh()


func _hide_hero() -> void:
	hero_panel.visible = false
	hero_button.set_pressed_no_signal(false)


func _on_tree_toggled(open: bool) -> void:
	if not open:
		planner.clear_undo()


func _on_tree_changed() -> void:
	planner.sync()
	_preview_key = ""
	_refresh()


func _on_plan_changed() -> void:
	_preview_key = ""
	_refresh()
	if ui != null:
		_redraw()
	# Le plan vit dans Game.flags : on demande une sauvegarde automatique à la scène de jeu.
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene != null and scene.has_method("request_autosave"):
		scene.request_autosave()


# --- Aperçu du nœud survolé ---

## Chemin et différences de statistiques pour le nœud survolé, recalculés seulement quand
## le survol, l'arbre ou le plan changent.
func _preview_for(id: int) -> Dictionary:
	var key := "%d/%d/%d/%d/%s" % [id, Game.allocated.size(), Game.points, planner.plan.size(), plan_mode]
	if key == _preview_key:
		return _preview
	_preview_key = key
	_preview = {"route": [], "path": [], "changes": []}
	if id < 0 or Game.allocated.has(id) or Demo.node_closed(Game.tree.nodes[id]):
		return _preview
	if planner.plan_has(id):
		_preview["changes"] = planner.preview(planner.plan)
		return _preview
	var route: Array = planner.route_to(id, plan_mode)
	_preview["route"] = route
	_preview["path"] = route.slice(1)
	_preview["changes"] = planner.preview((planner.plan if plan_mode else []) + _preview["path"])
	return _preview


## Vrai si l'infobulle détaillée du nœud montrerait des différences de statistiques (avant → après).
func has_changes(n: Dictionary, st: String) -> bool:
	return st != "owned" and not _preview_for(n["id"])["changes"].is_empty()


## Lignes [texte, taille, couleur, coloré ?] ajoutées à l'infobulle d'un nœud : différences de
## statistiques (avant → après, au détail seulement : full), coût du chemin et ce que fait le clic.
func tooltip_lines(n: Dictionary, st: String, full := true) -> Array:
	var lines: Array = []
	var id: int = n["id"]
	if st == "owned":
		var ok: bool = Game.can_refund(id)
		var how := ""
		if ok:
			var cost: int = Game.refund_cost(id)
			how = Loc.t("  ·  clic droit pour l'oublier (%d essence)") % cost if cost > 0 else Loc.t("  ·  clic droit pour l'oublier (gratuit)")
		lines.append([Loc.t("Appris%s") % how, 15, UiTheme.LEAF])
		return lines
	var p := _preview_for(id)
	var count: int = p["path"].size()
	var planned: bool = planner.plan_has(id)
	if full and not p["changes"].is_empty():
		var title := Loc.t("Après ce nœud :")
		if planned:
			title = Loc.t("Après tout le plan (%d nœuds) :") % planner.plan_cost()
		elif plan_mode and planner.plan_cost() > 0:
			title = Loc.t("Après le plan et ce chemin (%d nœuds) :") % (planner.plan_cost() + count)
		elif count > 1:
			title = Loc.t("Après ce chemin (%d nœuds) :") % count
		lines.append([title, 15, DIM])
		for c in p["changes"]:
			lines.append(["   " + c["text"], 14, PLAN, true])
	if planned:
		lines.append([Loc.t("Dans le plan  ·  clic pour l'en retirer"), 15, PLAN])
	elif plan_mode:
		lines.append([Loc.t("Clic pour ajouter au plan (%d nœud(s), %d point(s))") % [count, count], 15, PLAN])
	elif count <= Game.points:
		if count == 1:
			lines.append([Loc.t("Clic pour apprendre (1 point)"), 15, UiTheme.GOLD])
		else:
			lines.append([Loc.t("Chemin de %d nœuds, %d points  ·  clic pour tout apprendre") % [count, count], 15, UiTheme.GOLD])
	elif Game.points <= 0 and count == 1:
		lines.append([Loc.t("Pas de point disponible : monte de niveau"), 15, PATH_SHORT])
	else:
		lines.append([Loc.t("Chemin de %d nœuds : il te manque %d point(s)") % [count, count - Game.points], 15, PATH_SHORT])
	return lines


# --- Dessin sur l'écran de l'arbre ---

## L'écran de l'arbre dessine en plusieurs couches : tout redessiner (plan, chemin, recherche).
func _redraw() -> void:
	if ui != null:
		ui._redraw_all()


## Appelé par la couche animée de tree_ui (repère de l'arbre), après les nœuds :
## dessine le plan, le chemin vers le nœud survolé et les résultats de la recherche.
func draw_overlay(c: CanvasItem) -> void:
	_c = c
	var nodes: Array = Game.tree.nodes
	var z: float = ui.zoom
	var w := maxf(4.0, 3.0 / z)
	# Plan : tirets dorés.
	for id in planner.plan:
		_link(nodes[planner.plan_parent(id)], nodes[id], PLAN, w, true)
	for id in planner.plan:
		_ring(nodes[id], 5.0, PLAN, w)
	# Chemin vers le nœud survolé.
	var hover: int = ui.hover
	if hover >= 0:
		var p := _preview_for(hover)
		var route: Array = p["route"]
		if route.size() > 2 or (plan_mode and route.size() > 1):
			var col := PLAN if plan_mode else (PATH_OK if route.size() - 1 <= Game.points else PATH_SHORT)
			for i in range(1, route.size()):
				_link(nodes[route[i - 1]], nodes[route[i]], col, w, false)
				_ring(nodes[route[i]], 5.0, col, w)
	# Résultats de la recherche.
	# Résultats : anneau fin (2 px à l'écran), pour ne pas recouvrir les icônes ni les libellés.
	var mw := maxf(2.0, 2.0 / z)
	for id in matches:
		_ring(nodes[id], 6.0, MATCH, mw)
	if match_index >= 0 and match_index < matches.size():
		var pulse: float = 0.5 + 0.5 * sin(ui.t * 5.0)
		_ring(nodes[matches[match_index]], 16.0 + 6.0 * pulse, Color.WHITE, w)


func _radius(n: Dictionary) -> float:
	return ui._radius(n, ui.zoom)


func _ring(n: Dictionary, margin: float, col: Color, w: float) -> void:
	_c.draw_arc(n["pos"], _radius(n) + margin + w * 0.5, 0.0, TAU, 40, col, w, true)


## Trait entre deux nœuds, arrêté au bord de chacun pour ne pas les recouvrir.
func _link(a: Dictionary, b: Dictionary, col: Color, w: float, dashed: bool) -> void:
	var d: Vector2 = b["pos"] - a["pos"]
	var l := d.length()
	var ra := _radius(a) + 3.0
	var rb := _radius(b) + 3.0
	if l <= ra + rb:
		return
	var from: Vector2 = a["pos"] + d / l * ra
	var to: Vector2 = b["pos"] - d / l * rb
	if dashed:
		_c.draw_dashed_line(from, to, col, w, maxf(10.0, 8.0 / ui.zoom))
	else:
		_c.draw_line(from, to, col, w, true)


# --- Mise à jour des panneaux ---

func _refresh() -> void:
	if count_label == null:
		return
	if search.text.strip_edges() == "":
		count_label.text = ""
	elif matches.is_empty():
		count_label.text = Loc.key("aucun")
	elif match_index >= 0:
		count_label.text = "%d / %d" % [match_index + 1, matches.size()]
	else:
		count_label.text = Loc.t("%d trouvé(s)") % matches.size()
	undo_button.disabled = not planner.can_undo()
	var cost: int = planner.plan_cost()
	plan_bar.visible = plan_mode or cost > 0
	commit_button.disabled = cost == 0 or planner.plan_missing() > 0
	if cost == 0:
		plan_label.text = "Mode plan : clique des nœuds pour tracer un chemin sans dépenser de points."
	elif planner.plan_missing() > 0:
		plan_label.text = Loc.t("Plan : %d nœuds, %d points. Il t'en manque %d.") % [cost, cost, planner.plan_missing()]
	else:
		plan_label.text = Loc.t("Plan : %d nœuds, %d points. Tu as de quoi le valider.") % [cost, cost]
	if summary_panel.visible:
		_fill_summary()


func _fill_summary() -> void:
	for c in summary_box.get_children():
		summary_box.remove_child(c)
		c.queue_free()
	var now: Dictionary = planner.summary()
	var with_plan: bool = planner.plan_cost() > 0
	var later: Dictionary = planner.summary(planner.plan) if with_plan else now

	_text(Loc.t("Statistiques du build"), 20, UiTheme.GOLD)
	var head := Loc.t("%d nœuds appris sur %d  ·  %d point(s) à placer") % [now["nodes"], now["total"], now["points"]]
	_text(head, 15, DIM)
	if with_plan:
		_text(Loc.t("Les valeurs après « → » tiennent compte du plan (%d nœuds).") % planner.plan_cost(), 15, PLAN)

	_section(Loc.t("Branches"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	summary_box.add_child(grid)
	for i in now["branches"].size():
		var b: Dictionary = now["branches"][i]
		var planned: int = later["branches"][i]["count"]
		var name := Label.new()
		name.text = b["name"]
		name.add_theme_color_override("font_color", b["color"])
		name.custom_minimum_size = Vector2(70, 0)
		grid.add_child(name)
		var gauge := ProgressBar.new()
		gauge.show_percentage = false
		gauge.max_value = maxi(1, b["total"])
		gauge.value = planned
		gauge.custom_minimum_size = Vector2(150, 10)
		gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.143, 0.133, 0.112)
		var fill := StyleBoxFlat.new()
		fill.bg_color = b["color"]
		gauge.add_theme_stylebox_override("background", bg)
		gauge.add_theme_stylebox_override("fill", fill)
		grid.add_child(gauge)
		var num := Label.new()
		num.text = "%d → %d / %d" % [b["count"], planned, b["total"]] if planned != b["count"] else "%d / %d" % [b["count"], b["total"]]
		num.add_theme_color_override("font_color", PLAN if planned != b["count"] else UiTheme.INK)
		grid.add_child(num)

	_section(Loc.t("Compétences"))
	if later["skills"].is_empty():
		_text(Loc.t("Aucune pour l'instant : elles viennent des nœuds clés."), 14, DIM)
	for s in later["skills"]:
		_text(s + ("" if now["skills"].has(s) else Loc.t("  (plan)")), 14, UiTheme.INK if now["skills"].has(s) else PLAN)

	_section(Loc.t("Nœuds clés"))
	if later["keystones"].is_empty():
		_text(Loc.t("Aucun pour l'instant."), 14, DIM)
	for i in later["keystones"].size():
		var k: Dictionary = later["keystones"][i]
		var owned: bool = now["keystones"].any(func(o): return o["name"] == k["name"])
		_text(k["name"] + ("" if owned else Loc.t("  (plan)")), 14, Game.tree.branch_color(k["branch"]))

	_section(Loc.t("Statistiques"))
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 12)
	summary_box.add_child(stats)
	for i in now["stats"].size():
		var s: Dictionary = now["stats"][i]
		var after: String = later["stats"][i]["value"]
		var label := Label.new()
		label.text = s["label"]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(200, 0)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", UiTheme.legible(14))
		label.add_theme_color_override("font_color", UiTheme.INK if s["changed"] or after != s["value"] else DIM)
		stats.add_child(label)
		var value := Label.new()
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.add_theme_font_size_override("font_size", UiTheme.legible(14))
		if after != s["value"]:
			value.text = "%s → %s" % [s["value"], after]
			value.add_theme_color_override("font_color", PLAN)
		else:
			value.text = s["value"]
			value.add_theme_color_override("font_color", UiTheme.LEAF if s["changed"] else DIM)
		stats.add_child(value)


func _section(title: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	summary_box.add_child(gap)
	_text(title, 16, UiTheme.GOLD)


func _text(text: String, font_size: int, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UiTheme.legible(font_size))
	l.add_theme_color_override("font_color", col)
	summary_box.add_child(l)
