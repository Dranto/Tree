## Écran de mort (direction « Herbier », piste A « étiquette d'herbier », 30/11) : une étiquette
## posée sous le héros dit en clair ce qui s'est passé (« Tombé »), ce qu'il faut faire (aller
## reprendre sa sève avant de retomber) et ce qui est gardé (arbre, greffes, points). Un sentier
## d'encre pointillé relie le héros à sa sève pendant que l'étiquette est là. Le jeu continue
## derrière (ennemis dissipés, joueur invulnérable un instant) : l'étiquette s'efface dès que le
## joueur s'éloigne de son point de renaissance, une fois le temps de la lire passé, et au plus
## tard au bout de DURATION. Ensuite, tant que la sève n'est pas reprise, une flèche au bord de
## l'écran montre où elle est (sans nombre : la quantité n'est dite que dans l'étiquette).
##
## Créé par hud.gd ; rempli par main.player_died via hud.show_death(info).
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Controls = preload("res://scripts/controls_text.gd")

## Durée maximale de l'étiquette (s), dont FADE_OUT de fondu à la fin.
const DURATION := 8.0
const FADE_IN := 0.3
const FADE_OUT := 0.8
## Temps de lecture garanti avant qu'un pas du joueur ne fasse partir l'étiquette.
const READ_TIME := 2.0
## Distance au point de renaissance (px du monde) qui compte comme « le joueur repart ».
const MOVE_AWAY := 48.0
const EDGE := 56.0
## Largeur des lignes de l'étiquette (vue de base 1600×900).
const TEXT_WIDTH := 560.0

var main
var time_left := 0.0
var _veil: ColorRect
var _panel: PanelContainer
var _rows: VBoxContainer
var info: Dictionary = {}
var _pointer: Control
## Position de la flèche à l'écran et direction (vers la sève).
var _arrow_pos := Vector2.ZERO
var _arrow_dir := Vector2.RIGHT
## Point de renaissance : s'en éloigner fait partir l'étiquette.
var _home := Vector2.ZERO
var _alpha := 0.0
## Attente avant l'étiquette (s réelles) : le moment de la mort (hero_fall.gd, info « delay ») se joue d'abord.
var delay := 0.0
var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Voile léger : le monde reste visible, la sève et le sentier aussi.
	_veil = ColorRect.new()
	_veil.color = Color(0.16, 0.07, 0.045, 0.3)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_veil)
	_pointer = Control.new()
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pointer.draw.connect(_draw_pointer)
	add_child(_pointer)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UiTheme.cadre(false, Color(UiTheme.PAPER, 0.94), UiTheme.GOLD, 24.0))
	add_child(_panel)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	_panel.add_child(_rows)
	_veil.hide()
	_panel.hide()


## Affiche l'écran. info : {"place", "dropped", "lost", "reset", "where", "points"} (voir
## main.player_died ; « points » : points d'arbre pas encore dépensés).
func show_death(i: Dictionary) -> void:
	info = i
	time_left = DURATION
	delay = float(i.get("delay", 0.0))
	_home = main.player.position if main != null and main.player != null else Vector2.ZERO
	_build()
	_veil.show()
	_panel.show()
	_layout()


## Lignes de l'étiquette sous le titre, de haut en bas (voir _build) : sève au sol à reprendre,
## sève d'une chute précédente perdue, siège ou boss à reprendre, points d'arbre en attente (retour du
## 2e testeur : il était tombé contre la Mère-Ronce avec 5 points à placer), Arbre intact.
func icon_list() -> Array:
	var out: Array = []
	if roundi(float(info.get("dropped", 0.0))) > 0:
		out.append("seve")
	if roundi(float(info.get("lost", 0.0))) > 0:
		out.append("seve_perdue")
	if str(info.get("reset", "")) in ["coeur", "boss"]:
		out.append("reprise")
	if int(info.get("points", 0)) > 0:
		out.append("points")
	out.append("arbre")
	return out


## Textes de chaque ligne : [phrase, précision ou ""].
func row_texts(kind: String) -> Array:
	var green := Art.ec("seve").to_html(false)
	match kind:
		"seve":
			var n := "[color=#%s]%s[/color]" % [green, Loc.num(roundf(float(info.get("dropped", 0.0))), 0)] # i18n: non
			var line: String
			match str(info.get("where", "chute")):
				"arene":
					line = Loc.t("%s sève t'attend devant l'arène.") % n
				"ancienne":
					line = Loc.t("%s sève t'attend toujours au sol.") % n
				_:
					line = Loc.t("%s sève t'attend là où tu es tombé.") % n
			return [line, Loc.t("Reprends-la avant de retomber, sinon tu risques de la perdre.")]
		"seve_perdue":
			return [Loc.t("%s sève d'une chute précédente est perdue.") % Loc.num(roundf(float(info.get("lost", 0.0))), 0), ""]
		"reprise":
			if str(info.get("reset", "")) == "boss":
				return [Loc.t("Le gardien se rendort : le combat recommence."), ""]
			return [Loc.t("Le siège du Cœur recommence."), ""]
		"points":
			var gold := UiTheme.GOLD.to_html(false)
			var k := "[color=#%s]%d[/color]" % [gold, int(info.get("points", 0))] # i18n: non
			var line: String = Loc.t("Un point d'arbre attend d'être placé.") if int(info.get("points", 0)) == 1 \
				else Loc.t("%s points d'arbre attendent d'être placés.") % k
			return [line, Loc.t("Ouvre l'Arbre de vie (%s) avant de repartir.") % tree_key()]
		"arbre":
			return [Loc.t("Ton arbre, tes greffes et tes points sont gardés."), ""]
	return ["", ""]


## Nom de la touche (ou du bouton de manette) qui ouvre l'Arbre de vie.
static func tree_key() -> String:
	if Settings.pad_active():
		return Settings.pad_name_of(Settings.pad_code("toggle_tree"))
	return Controls.action_label("toggle_tree", true)


func _build() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var title := Label.new()
	title.text = Loc.t("Tombé")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.display(700, 2))
	title.add_theme_font_size_override("font_size", UiTheme.fs(40))
	title.add_theme_color_override("font_color", UiTheme.INK)
	_rows.add_child(title)
	var sub := Label.new()
	sub.text = Loc.t("Tu renais au sanctuaire.")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", UiTheme.fs(19))
	sub.add_theme_color_override("font_color", UiTheme.SOFT_NORMAL)
	_rows.add_child(sub)
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(0, 18)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func(): UiTheme.draw_divider(rule, rule.size.x / 2.0, 9.0, 90.0))
	_rows.add_child(rule)
	for kind in icon_list():
		_rows.add_child(_row(str(kind)))


## Une ligne : son icône à gauche, la phrase et sa précision à droite.
func _row(kind: String) -> Control:
	var texts := row_texts(kind)
	var h := HBoxContainer.new()
	h.name = "Ligne_" + kind
	h.add_theme_constant_override("separation", 14)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(28, 28)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_icon.bind(icon, kind))
	h.add_child(icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var main_line := RichTextLabel.new()
	main_line.bbcode_enabled = true
	main_line.fit_content = true
	main_line.scroll_active = false
	main_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_line.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	main_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_line.add_theme_font_override("normal_font", UiTheme.serif(UiTheme.WEIGHT_BOLD))
	main_line.add_theme_font_size_override("normal_font_size", UiTheme.fs(21))
	var col := Color(UiTheme.RED, 0.95) if kind == "seve_perdue" else UiTheme.INK
	main_line.add_theme_color_override("default_color", col)
	main_line.text = str(texts[0])
	v.add_child(main_line)
	if str(texts[1]) != "":
		var note := Label.new()
		note.text = str(texts[1])
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
		note.add_theme_font_size_override("font_size", UiTheme.fs(17))
		note.add_theme_color_override("font_color", UiTheme.INK if kind == "points" else UiTheme.RED)
		v.add_child(note)
	return h


func _draw_icon(c: Control, kind: String) -> void:
	var p := Vector2(14, 15)
	match kind:
		"seve":
			_drop(c, p, Art.ec("seve"))
		"seve_perdue":
			_drop(c, p, Color(UiTheme.RED, 0.7))
			c.draw_line(p + Vector2(-11, -11), p + Vector2(11, 11), UiTheme.RED, 2.5, true)
		"reprise":
			# Une flèche qui revient sur elle-même : le siège ou le combat repart de zéro.
			c.draw_arc(p, 10.0, 0.4, TAU - 0.4, 24, UiTheme.RED, 2.2, true)
			var tip := p + Vector2.from_angle(0.4) * 10.0
			c.draw_colored_polygon(PackedVector2Array([tip + Vector2(-2, -7), tip + Vector2(6, 2), tip + Vector2(-5, 4)]), UiTheme.RED)
		"points":
			# Une graine dorée qui pousse : un point d'arbre à placer.
			c.draw_circle(p + Vector2(0, 3), 7.0, Color(UiTheme.GOLD, 0.9))
			c.draw_line(p + Vector2(0, -4), p + Vector2(0, -11), UiTheme.GOLD, 2.0, true)
			UiTheme.draw_leaf(c, p + Vector2(0, -9), -0.6, 10.0, 4.0, UiTheme.GOLD, Color(UiTheme.GOLD, 0.35), 1.2)
		"arbre":
			# Une feuille saine : l'Arbre de vie est intact.
			UiTheme.draw_leaf(c, p + Vector2(-9, 7), -0.7, 24.0, 8.0, UiTheme.LEAF, Color(UiTheme.LEAF, 0.35), 1.4)


## Goutte de sève : rond en bas, pointe en haut (comme la sève au sol, lost_sap.gd).
func _drop(c: CanvasItem, p: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		var up := maxf(0.0, -sin(a))
		pts.append(p + Vector2(0, 3) + Vector2(cos(a) * 8.0 * (1.0 - 0.45 * up * up), sin(a) * 8.0 * (1.0 + 0.7 * up)))
	c.draw_colored_polygon(pts, col)


func is_showing() -> bool:
	return time_left > 0.0


## L'étiquette se pose sous le héros (au centre de l'écran), dans le tiers bas, au-dessus de la barre
## des compétences.
func _layout() -> void:
	_panel.reset_size()
	var y := size.y * 0.58
	y = minf(y, size.y - _panel.size.y - 120.0)
	y = maxf(y, size.y / 2.0 + 40.0)
	# Étiquette haute (4 lignes et plus, textes longs d'une autre langue, petit écran) : elle remonte
	# sur le héros plutôt que d'être coupée par le bas de l'écran.
	if y + _panel.size.y > size.y - 16.0:
		y = maxf(16.0, size.y - _panel.size.y - 16.0)
	_panel.position = Vector2((size.x - _panel.size.x) / 2.0, y).floor()


func _process(delta: float) -> void:
	t += delta
	if delay > 0.0:
		# Temps réel : le moment de la mort ralentit le jeu.
		delay -= clampf(delta / maxf(Engine.time_scale, 0.01), 0.0, 0.1)
		_veil.modulate.a = 0.0
		_panel.modulate.a = 0.0
		return
	if time_left > 0.0:
		time_left = maxf(0.0, time_left - delta)
		var shown := DURATION - time_left
		# Le joueur repart : l'étiquette s'efface (une fois le temps de la lire passé).
		if shown >= READ_TIME and time_left > FADE_OUT and main != null and main.player != null \
				and main.player.position.distance_to(_home) > MOVE_AWAY:
			time_left = FADE_OUT
		_alpha = minf(1.0, shown / FADE_IN) * minf(1.0, time_left / FADE_OUT)
		_veil.modulate.a = _alpha
		_panel.modulate.a = _alpha
		_layout()
		if time_left <= 0.0:
			_veil.hide()
			_panel.hide()
			_alpha = 0.0
	_update_pointer()


## Flèche au bord de l'écran vers la sève perdue, quand elle est hors de vue ; sentier d'encre du
## héros à la sève tant que l'étiquette est là.
func _update_pointer() -> void:
	var sap = main.lost_sap if main != null else null
	var show := false
	if sap != null and is_instance_valid(sap):
		var screen: Vector2 = main.get_viewport().get_canvas_transform() * sap.global_position
		var inner := Rect2(Vector2.ZERO, size).grow(-EDGE)
		_pointer.set_meta("sap", screen)
		if not inner.has_point(screen):
			show = true
			var mid := size / 2.0
			var d := screen - mid
			# Point du bord intérieur sur la droite qui va du centre de l'écran à la sève.
			var sx := (inner.size.x / 2.0) / maxf(absf(d.x), 0.001)
			var sy := (inner.size.y / 2.0) / maxf(absf(d.y), 0.001)
			_arrow_pos = mid + d * minf(sx, sy)
			_arrow_dir = d.normalized()
	else:
		_pointer.remove_meta("sap")
	_pointer.set_meta("show", show)
	_pointer.queue_redraw()


func _draw_pointer() -> void:
	var green := Art.ec("seve")
	# Sentier d'encre : des points qui filent du héros vers sa sève.
	if _alpha > 0.0 and _pointer.has_meta("sap") and main != null and main.player != null:
		var from: Vector2 = main.get_viewport().get_canvas_transform() * main.player.global_position
		var to: Vector2 = _pointer.get_meta("sap")
		if _pointer.get_meta("show", false):
			to = _arrow_pos - _arrow_dir * 18.0
		var length := from.distance_to(to)
		if length > 40.0:
			var d := (to - from) / length
			var bend := d.orthogonal() * minf(60.0, length * 0.12)
			var step := 13.0
			var off := fmod(t * 26.0, step)
			var s := 22.0 + off
			while s < length - 10.0:
				var k := s / length
				var p := from.lerp(to, k) + bend * sin(PI * k)
				var fade := minf(1.0, (length - s) / 60.0) * minf(1.0, (s - 18.0) / 40.0)
				_pointer.draw_circle(p, 3.2, Color(UiTheme.HALO, 0.6 * _alpha * fade))
				_pointer.draw_circle(p, 2.2, Color(green, 0.95 * _alpha * fade))
				s += step
	if not _pointer.get_meta("show", false):
		return
	var p := _arrow_pos
	var d := _arrow_dir
	var side := d.orthogonal()
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	_pointer.draw_circle(p - d * 8.0, 20.0, Color(green, 0.15 + 0.1 * pulse))
	_pointer.draw_colored_polygon(PackedVector2Array([p + d * 14.0, p - d * 10.0 + side * 11.0, p - d * 4.0, p - d * 10.0 - side * 11.0]), green)
