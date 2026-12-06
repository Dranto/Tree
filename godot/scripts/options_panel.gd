## Panneau d'options (direction « Herbier ») : cadre orné et quatre onglets (Son, Affichage, Jeu,
## Commandes). Volume, plein écran, glyphes du tutoriel, zoom de la caméra, accessibilité (contraste, taille du texte, mode
## daltonien, secousse, éclats, micro-pauses), rafales de vent, difficulté, déplacement, visée,
## pause hors focus, toutes les commandes. Les changements s'appliquent et s'enregistrent aussitôt.
extends PanelContainer

signal closed

const UiTheme = preload("res://scripts/ui_theme.gd")
const Difficulty = preload("res://scripts/difficulty.gd")

var volume_slider: HSlider
var music_slider: HSlider
var sfx_slider: HSlider
var ambience_slider: HSlider
var fullscreen_box: CheckBox
var hints_box: CheckBox
var numbers_select: OptionButton
var zoom_select: OptionButton
var shake_slider: HSlider
var shake_label: Label
var wind_slider: HSlider
var wind_label: Label
var reduce_box: CheckBox
var flash_slider: HSlider
var hitstop_slider: HSlider
var contrast_box: CheckBox
var night_box: CheckBox
var text_select: OptionButton
var colorblind_select: OptionButton
var access_hint: Label
var focus_box: CheckBox
## Signaler un problème (Signalement) : rapport à joindre, ou résumé copié.
var report_button: Button
var copy_report_button: Button
var report_hint: Label
## Boutons des commandes du jeu (Settings.GAME_ACTIONS), écoutés à partir de ACTION_ROW0.
var action_buttons: Array = []
const ACTION_ROW0 := 100
var difficulty_select: OptionButton
var difficulty_hint: Label
var back_button: Button
var move_select: OptionButton
var move_hint: Label
var aim_select: OptionButton
var aim_hint: Label
## Boutons des commandes de la barre (un par emplacement, plus la touche du clic droit en mode
## « moba », MOBA_ROW) et emplacement en attente d'une touche ou d'un clic.
var slot_buttons: Array = []
var listening := -1
var keys_hint: Label
## Le texte d'aide des commandes demande une touche (à effacer quand l'attente finit).
var _asking := false
var language_select: OptionButton
var _scroll: ScrollContainer
var _content: VBoxContainer
const MOBA_ROW := 6
## Manette : boutons de la barre (PAD_ROW0 + emplacement) et des commandes du jeu (PAD_ACTION_ROW0 + i,
## Settings.PAD_ACTIONS), et choix du style des glyphes.
const PAD_ROW0 := 200
const PAD_ACTION_ROW0 := 300
var pad_slot_buttons: Array = []
var pad_action_buttons: Array = []
var pad_style_select: OptionButton
var rumble_slider: HSlider
const TAB_NAMES := ["Son", "Affichage", "Jeu", "Commandes"] # i18n
## Largeur des libellés devant les curseurs et les listes.
const LABEL_W := 170.0
var pages: Array = []
var tab_buttons: Array = []
var tab := 0
# i18n (début)
const SLOT_LABELS := ["Compétence principale 1", "Compétence principale 2", "Compétence secondaire 1", "Compétence secondaire 2", "Compétence secondaire 3", "Compétence secondaire 4"]
# i18n (fin)


func _ready() -> void:
	theme = UiTheme.make()
	add_theme_stylebox_override("panel", UiTheme.cadre(true, Color(UiTheme.PAPER, 0.97), UiTheme.GOLD, 44))
	custom_minimum_size = Vector2(680, 0)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	add_child(outer)
	var title := Label.new()
	title.text = "Options"
	title.add_theme_font_override("font", UiTheme.display(600, 2))
	title.add_theme_font_size_override("font_size", UiTheme.fs(46))
	title.add_theme_color_override("font_color", UiTheme.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)
	# Onglets : Son, Affichage, Jeu, Commandes (un seul visible à la fois).
	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 8)
	outer.add_child(tab_row)
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(0, 8)
	rule.draw.connect(func(): rule.draw_line(Vector2(0, 0), Vector2(rule.size.x, 0), Color(UiTheme.GOLD, 0.25), 1.0))
	outer.add_child(rule)
	# Le contenu défile si besoin : à 1280 x 720 une page longue peut ne pas tenir.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	outer.add_child(_scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(col)
	_content = col
	get_viewport().size_changed.connect(_fit)
	var group := ButtonGroup.new()
	for i in TAB_NAMES.size():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 16)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(page)
		pages.append(page)
		var tb := _tab_button(TAB_NAMES[i], group)
		tb.pressed.connect(show_tab.bind(i))
		tab_row.add_child(tb)
		tab_buttons.append(tb)
	var p_son: VBoxContainer = pages[0]
	var p_aff: VBoxContainer = pages[1]
	var p_jeu: VBoxContainer = pages[2]
	var p_cmd: VBoxContainer = pages[3]

	volume_slider = _slider_row(p_son, Loc.key("Volume général"), Settings.volume, _on_volume)
	music_slider = _slider_row(p_son, Loc.key("Musique"), Settings.music_volume, func(v): Settings.set_music_volume(v); Settings.save_settings(); _update_labels())
	sfx_slider = _slider_row(p_son, Loc.key("Effets"), Settings.sfx_volume, func(v): Settings.set_sfx_volume(v); Settings.save_settings(); _update_labels())
	ambience_slider = _slider_row(p_son, Loc.key("Ambiance"), Settings.ambience_volume, func(v): Settings.set_ambience_volume(v); Settings.save_settings(); _update_labels())
	_update_labels()
	_build_rhythm_row(p_son)

	fullscreen_box = CheckBox.new()
	fullscreen_box.text = "Plein écran"
	fullscreen_box.button_pressed = Settings.fullscreen
	fullscreen_box.toggled.connect(func(on): Settings.set_fullscreen(on); Settings.save_settings())
	p_aff.add_child(fullscreen_box)
	hints_box = CheckBox.new()
	hints_box.text = "Afficher les glyphes de touches (tutoriel)"
	hints_box.button_pressed = Settings.show_hints
	hints_box.toggled.connect(func(on): Settings.set_show_hints(on); Settings.save_settings())
	p_aff.add_child(hints_box)
	numbers_select = _select_row(p_aff, Loc.key("Chiffres de dégâts"))
	for id in Settings.DAMAGE_NUMBERS:
		numbers_select.add_item(Settings.DAMAGE_NUMBERS_NAMES[id])
	numbers_select.select(Settings.DAMAGE_NUMBERS.find(Settings.damage_numbers))
	numbers_select.item_selected.connect(func(i): Settings.set_damage_numbers(Settings.DAMAGE_NUMBERS[i]); Settings.save_settings())
	# Zoom de la caméra (trois crans) : héros et boss plus grands, ou plus de terrain à l'écran.
	zoom_select = _select_row(p_aff, Loc.key("Zoom de la caméra"))
	for id in Settings.CAMERA_ZOOMS:
		zoom_select.add_item(Settings.CAMERA_ZOOM_NAMES[id])
	zoom_select.select(Settings.CAMERA_ZOOMS.find(Settings.camera_zoom))
	zoom_select.item_selected.connect(func(i): Settings.set_camera_zoom(Settings.CAMERA_ZOOMS[i]); Settings.save_settings())
	reduce_box = CheckBox.new()
	reduce_box.text = "Réduire les effets (secousse, micro-pause, particules)"
	reduce_box.button_pressed = Settings.reduce_effects
	reduce_box.toggled.connect(func(on): Settings.set_reduce_effects(on); Settings.save_settings())
	p_aff.add_child(reduce_box)
	shake_slider = _slider_row(p_aff, Loc.key("Secousse"), Settings.shake_scale, _on_shake, 0.1)
	shake_label = shake_slider.get_meta("label")
	_update_shake_label()
	flash_slider = _slider_row(p_aff, Loc.key("Éclats lumineux"), Settings.flash_scale, func(v): Settings.set_flash(v); Settings.save_settings(); _update_pct(flash_slider, Loc.key("Aucun")), 0.1)
	hitstop_slider = _slider_row(p_aff, Loc.key("Micro-pauses"), Settings.hitstop_scale, func(v): Settings.hitstop_scale = v; Settings.save_settings(); _update_pct(hitstop_slider, Loc.key("Aucune")), 0.1)
	_update_pct(flash_slider, Loc.key("Aucun"))
	_update_pct(hitstop_slider, Loc.key("Aucune"))
	# Accessibilité : contraste, taille du texte, mode daltonien.
	contrast_box = CheckBox.new()
	contrast_box.text = "Contraste renforcé"
	contrast_box.button_pressed = Settings.high_contrast
	contrast_box.toggled.connect(func(on): Settings.set_high_contrast(on); Settings.save_settings(); _update_access())
	p_aff.add_child(contrast_box)
	night_box = CheckBox.new()
	night_box.text = "Nuit plus claire (étages de la descente)"
	night_box.button_pressed = Settings.bright_night
	night_box.toggled.connect(func(on): Settings.set_bright_night(on); Settings.save_settings())
	p_aff.add_child(night_box)
	text_select = _select_row(p_aff, Loc.key("Taille du texte"))
	for n in Settings.TEXT_SCALE_NAMES:
		text_select.add_item(n)
	text_select.item_selected.connect(func(i): Settings.set_text_scale(Settings.TEXT_SCALES[i]); Settings.save_settings(); _update_access())
	colorblind_select = _select_row(p_aff, Loc.key("Mode daltonien"))
	for id in Settings.COLORBLIND_MODES:
		colorblind_select.add_item(Settings.COLORBLIND_NAMES[id])
	colorblind_select.item_selected.connect(func(i): Settings.set_colorblind_mode(Settings.COLORBLIND_MODES[i]); Settings.save_settings(); _update_access())
	access_hint = _hint(p_aff)
	_update_access()

	# Langue (jalon 12 A) : celle du système par défaut ; chaque langue écrite dans sa langue.
	language_select = _select_row(p_jeu, Loc.key("Langue"))
	language_select.add_item(Loc.key("Langue du système"))
	for id in Loc.LOCALES:
		language_select.add_item(Loc.NAMES[id])
		language_select.set_item_auto_translate_mode(language_select.item_count - 1, Node.AUTO_TRANSLATE_MODE_DISABLED)
	language_select.item_selected.connect(_on_language)
	_update_language()
	# Difficulté : vie et dégâts des ennemis (Normal par défaut).
	difficulty_select = _select_row(p_jeu, Loc.key("Difficulté"))
	for id in Settings.DIFFICULTIES:
		difficulty_select.add_item(Difficulty.mode_name(id))
	difficulty_select.item_selected.connect(_on_difficulty)
	difficulty_hint = _hint(p_jeu)
	_update_difficulty()
	# Déplacement : suivre le curseur (par défaut), clic droit façon MOBA, ou clavier.
	move_select = _select_row(p_jeu, Loc.key("Déplacement"))
	for id in Settings.MOVE_MODES:
		move_select.add_item(Settings.MOVE_MODE_NAMES[id])
	move_select.item_selected.connect(_on_move_mode)
	move_hint = _hint(p_jeu)
	_update_move_mode()
	# Visée de l'attaque automatique : l'ennemi le plus proche du curseur, ou toujours le curseur.
	aim_select = _select_row(p_jeu, Loc.key("Visée"))
	for id in Settings.AIM_MODES:
		aim_select.add_item(Settings.AIM_MODE_NAMES[id])
	aim_select.item_selected.connect(_on_aim_mode)
	aim_hint = _hint(p_jeu)
	_update_aim_mode()
	# Rafales de la région de Vent (wind.gd) : elles poussent le joueur et dévient les projectiles.
	wind_slider = _slider_row(p_jeu, Loc.key("Rafales"), Settings.wind, _on_wind, 0.1)
	wind_label = wind_slider.get_meta("label")
	_update_wind_label()
	focus_box = CheckBox.new()
	focus_box.text = "Mettre en pause quand la fenêtre perd le focus"
	focus_box.button_pressed = Settings.pause_on_focus_loss
	focus_box.toggled.connect(func(on): Settings.set_pause_on_focus_loss(on); Settings.save_settings())
	p_jeu.add_child(focus_box)
	_build_report_rows(p_jeu)

	var keys_title := Label.new()
	keys_title.text = "Commandes des compétences"
	keys_title.add_theme_color_override("font_color", UiTheme.GOLD)
	p_cmd.add_child(keys_title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	p_cmd.add_child(grid)
	for i in Settings.SLOT_COUNT + 1:
		var l := Label.new()
		l.text = Loc.key("Principale 2, mode MOBA") if i == MOBA_ROW else SLOT_LABELS[i]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 0)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_listen.bind(i))
		grid.add_child(b)
		slot_buttons.append(b)
	var game_title := Label.new()
	game_title.text = "Commandes du jeu"
	game_title.add_theme_color_override("font_color", UiTheme.GOLD)
	p_cmd.add_child(game_title)
	var grid2 := GridContainer.new()
	grid2.columns = 2
	grid2.add_theme_constant_override("h_separation", 16)
	grid2.add_theme_constant_override("v_separation", 8)
	p_cmd.add_child(grid2)
	for i in Settings.GAME_ACTIONS.size():
		var l := Label.new()
		l.text = Settings.GAME_ACTION_NAMES[Settings.GAME_ACTIONS[i]]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid2.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 0)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_listen.bind(ACTION_ROW0 + i))
		grid2.add_child(b)
		action_buttons.append(b)
	# Manette : mêmes commandes, sur les boutons (le stick gauche marche, le stick droit vise, Start met
	# en pause, A valide, B revient).
	var pad_title := Label.new()
	pad_title.text = "Manette"
	pad_title.add_theme_color_override("font_color", UiTheme.GOLD)
	p_cmd.add_child(pad_title)
	pad_style_select = _select_row(p_cmd, Loc.key("Glyphes"))
	for id in Settings.PAD_STYLES:
		pad_style_select.add_item(Settings.PAD_STYLE_NAMES[id])
	pad_style_select.item_selected.connect(func(i): Settings.set_pad_style(Settings.PAD_STYLES[i]); Settings.save_settings(); _update_keys())
	rumble_slider = _slider_row(p_cmd, Loc.key("Vibration"), Settings.rumble_scale, func(v): Settings.set_rumble(v); Settings.save_settings(); _update_pct(rumble_slider, Loc.key("Aucune")); Rumble.preview(), 0.1)
	_update_pct(rumble_slider, Loc.key("Aucune"))
	var grid3 := GridContainer.new()
	grid3.columns = 2
	grid3.add_theme_constant_override("h_separation", 16)
	grid3.add_theme_constant_override("v_separation", 8)
	p_cmd.add_child(grid3)
	for i in Settings.SLOT_COUNT + Settings.PAD_ACTIONS.size():
		var l := Label.new()
		l.text = SLOT_LABELS[i] if i < Settings.SLOT_COUNT else Settings.GAME_ACTION_NAMES[Settings.PAD_ACTIONS[i - Settings.SLOT_COUNT]]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid3.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 0)
		b.focus_mode = Control.FOCUS_ALL
		grid3.add_child(b)
		if i < Settings.SLOT_COUNT:
			b.pressed.connect(_listen.bind(PAD_ROW0 + i))
			pad_slot_buttons.append(b)
		else:
			b.pressed.connect(_listen.bind(PAD_ACTION_ROW0 + i - Settings.SLOT_COUNT))
			pad_action_buttons.append(b)
	var pad_fixed := _hint(p_cmd)
	pad_fixed.text = "Stick gauche : marcher. Stick droit : viser (lâché, la visée va à la cible la plus proche). Start : pause. A valide et B revient dans les menus ; LB et RB changent d'onglet."
	keys_hint = _hint(p_cmd)
	var reset := Button.new()
	reset.text = "Rétablir les commandes par défaut"
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.focus_mode = Control.FOCUS_ALL
	reset.pressed.connect(func(): Settings.reset_bindings(); Settings.save_settings(); listening = -1; _update_keys(); _update_move_mode())
	p_cmd.add_child(reset)
	_update_keys()

	back_button = UiTheme.menu_item(Loc.key("Retour"), 28, HORIZONTAL_ALIGNMENT_CENTER, 240)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(close)
	outer.add_child(back_button)
	show_tab(0)


## Onglet : texte seul, en or et souligné quand il est ouvert.
## « Signaler un problème » : le rapport reste sur l'ordinateur du joueur, qui choisit de le joindre.
func _build_report_rows(parent: Control) -> void:
	var title := Label.new()
	title.text = "Signaler un problème"
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	parent.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	report_button = Button.new()
	report_button.text = "Préparer un rapport"
	report_button.focus_mode = Control.FOCUS_ALL
	report_button.pressed.connect(_on_report)
	row.add_child(report_button)
	copy_report_button = Button.new()
	copy_report_button.text = "Copier un résumé"
	copy_report_button.focus_mode = Control.FOCUS_ALL
	copy_report_button.pressed.connect(_on_copy_report)
	row.add_child(copy_report_button)
	report_hint = _hint(parent)
	_update_report_hint()


func _update_report_hint() -> void:
	var txt := tr("Le rapport (journal, machine, partie en cours) reste sur ton ordinateur : joins-le à ton message, rien n'est envoyé.")
	if Signalement.previous_crashed:
		txt = tr("La dernière session s'est arrêtée brusquement : un rapport aidera à corriger le problème.") + " " + txt
	report_hint.text = txt


func _on_report() -> void:
	var path := Signalement.open_report()
	report_hint.text = tr("Rapport écrit : %s") % path if path != "" else tr("Le rapport n'a pas pu être écrit.")


func _on_copy_report() -> void:
	Signalement.copy_report()
	report_hint.text = tr("Résumé copié : colle-le dans ton message.")


func _tab_button(text: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(140, 40)
	b.add_theme_font_size_override("font_size", UiTheme.fs(25))
	var pad := StyleBoxEmpty.new()
	pad.content_margin_bottom = 6
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, pad)
	b.add_theme_color_override("font_color", UiTheme.SOFT)
	b.add_theme_color_override("font_hover_color", UiTheme.INK)
	b.add_theme_color_override("font_focus_color", UiTheme.INK)
	b.add_theme_color_override("font_pressed_color", UiTheme.GOLD)
	b.add_theme_color_override("font_hover_pressed_color", UiTheme.GOLD)
	b.draw.connect(func():
		var w := b.get_theme_font("font").get_string_size(b.atr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(25)).x
		var y := b.size.y - 2.0
		if b.button_pressed:
			b.draw_line(Vector2((b.size.x - w) / 2.0 - 6, y), Vector2((b.size.x + w) / 2.0 + 6, y), UiTheme.GOLD, 1.5, true)
		elif b.has_focus():
			b.draw_line(Vector2((b.size.x - w) / 2.0, y), Vector2((b.size.x + w) / 2.0, y), Color(UiTheme.GOLD, 0.5), 1.0, true))
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	b.mouse_entered.connect(func(): Sfx.play("survol"))
	b.pressed.connect(func(): Sfx.play("clic"))
	return b


## Ouvre l'onglet i (0 Son, 1 Affichage, 2 Jeu, 3 Commandes).
func show_tab(i: int) -> void:
	tab = i
	for k in pages.size():
		pages[k].visible = k == i
		tab_buttons[k].set_pressed_no_signal(k == i)
		tab_buttons[k].queue_redraw()
	_fit.call_deferred()


func _select_row(parent: Control, text: String) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var name := Label.new()
	name.text = text
	name.custom_minimum_size = Vector2(LABEL_W, 0)
	row.add_child(name)
	var sel := OptionButton.new()
	sel.focus_mode = Control.FOCUS_ALL
	sel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sel)
	return sel


func _hint(parent: Control) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", UiTheme.fs(17))
	l.add_theme_color_override("font_color", UiTheme.SOFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


## Une ligne « nom, curseur, pourcentage ». Le libellé du pourcentage est rangé dans la méta « label » du curseur.
func _slider_row(parent: Control, text: String, value: float, on_change: Callable, step := 0.05) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = text
	lbl.custom_minimum_size = Vector2(LABEL_W, 0)
	row.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = step
	sl.value = value
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_ALL
	sl.value_changed.connect(on_change)
	row.add_child(sl)
	var pct := Label.new()
	pct.custom_minimum_size = Vector2(76, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.add_theme_color_override("font_color", UiTheme.GOLD)
	row.add_child(pct)
	sl.set_meta("label", pct)
	return sl


func _on_volume(v: float) -> void:
	Settings.set_volume(v)
	Settings.save_settings()
	_update_labels()


## Décalage du rythme (esquive en mesure) : curseur en ms et essai sur place. Le battement sonne toutes
## les 0,6 s, le joueur appuie sur la touche d'esquive ; la moyenne de ses écarts s'affiche et « Caler »
## la reporte dans le curseur.
const RHYTHM_PERIOD := 0.6
const RHYTHM_KEEP := 8
var rhythm_slider: HSlider
var rhythm_label: Label
var rhythm_test_btn: Button
var rhythm_apply_btn: Button
var rhythm_info: Label
var rhythm_testing := false
var rhythm_t0 := 0.0
var rhythm_last_beat := -1
var rhythm_errors: Array = []
var rhythm_flash := 0.0


func _build_rhythm_row(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = Loc.key("Décalage du rythme")
	lbl.custom_minimum_size = Vector2(LABEL_W, 0)
	row.add_child(lbl)
	rhythm_slider = HSlider.new()
	rhythm_slider.min_value = -300
	rhythm_slider.max_value = 300
	rhythm_slider.step = 10
	rhythm_slider.value = Settings.rhythm_offset
	rhythm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rhythm_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rhythm_slider.focus_mode = Control.FOCUS_ALL
	rhythm_slider.value_changed.connect(func(v):
		Settings.set_rhythm_offset(int(v))
		Settings.save_settings()
		_update_rhythm())
	row.add_child(rhythm_slider)
	rhythm_label = Label.new()
	rhythm_label.custom_minimum_size = Vector2(76, 0)
	rhythm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rhythm_label.add_theme_color_override("font_color", UiTheme.GOLD)
	row.add_child(rhythm_label)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	parent.add_child(row2)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(LABEL_W, 0)
	row2.add_child(pad)
	rhythm_test_btn = Button.new()
	rhythm_test_btn.text = Loc.key("Essai")
	rhythm_test_btn.pressed.connect(_toggle_rhythm_test)
	row2.add_child(rhythm_test_btn)
	rhythm_apply_btn = Button.new()
	rhythm_apply_btn.text = Loc.key("Caler")
	rhythm_apply_btn.disabled = true
	rhythm_apply_btn.pressed.connect(_apply_rhythm_average)
	row2.add_child(rhythm_apply_btn)
	rhythm_info = Label.new()
	rhythm_info.add_theme_color_override("font_color", UiTheme.GOLD)
	row2.add_child(rhythm_info)
	_update_rhythm()


func _update_rhythm() -> void:
	if rhythm_label != null:
		rhythm_label.text = Loc.t("%+d ms") % Settings.rhythm_offset


func _toggle_rhythm_test() -> void:
	rhythm_testing = not rhythm_testing
	rhythm_errors.clear()
	rhythm_last_beat = -1
	rhythm_t0 = Time.get_ticks_usec() / 1e6
	rhythm_apply_btn.disabled = true
	rhythm_info.text = Loc.key("Appuyez sur la touche d'esquive sur chaque battement.") if rhythm_testing else ""
	rhythm_test_btn.text = Loc.key("Arrêter") if rhythm_testing else Loc.key("Essai")


## Écart moyen (ms) des appuis de l'essai sur les battements, ou INF sans appui.
func rhythm_average() -> float:
	if rhythm_errors.is_empty():
		return INF
	var sum := 0.0
	for e in rhythm_errors:
		sum += float(e)
	return sum / rhythm_errors.size()


## Note un appui à la date « now » (s) : écart signé au battement le plus proche, en ms (tard > 0).
func rhythm_press(now: float) -> void:
	var k := roundf((now - rhythm_t0) / RHYTHM_PERIOD)
	var err := ((now - rhythm_t0) - k * RHYTHM_PERIOD) * 1000.0
	if absf(err) > RHYTHM_PERIOD * 500.0:
		return
	rhythm_errors.append(err)
	if rhythm_errors.size() > RHYTHM_KEEP:
		rhythm_errors.pop_front()
	var avg := rhythm_average()
	rhythm_info.text = Loc.t("%d appuis, moyenne %+d ms") % [rhythm_errors.size(), roundi(avg)]
	rhythm_apply_btn.disabled = rhythm_errors.size() < 3


func _apply_rhythm_average() -> void:
	var avg := rhythm_average()
	if avg == INF:
		return
	rhythm_slider.value = clampf(roundf(avg / 10.0) * 10.0, -300.0, 300.0)


func _process(delta: float) -> void:
	if not rhythm_testing or not is_visible_in_tree():
		return
	var el := Time.get_ticks_usec() / 1e6 - rhythm_t0
	var k := int(floorf(el / RHYTHM_PERIOD))
	if k != rhythm_last_beat:
		rhythm_last_beat = k
		Sfx.play("esquive_mesure")
		rhythm_flash = 1.0
	rhythm_flash = maxf(0.0, rhythm_flash - delta * 5.0)
	rhythm_test_btn.modulate = Color(1, 1, 1).lerp(UiTheme.GOLD, rhythm_flash)


func _update_labels() -> void:
	for sl in [volume_slider, music_slider, sfx_slider, ambience_slider]:
		if sl != null:
			sl.get_meta("label").text = Loc.pct(roundi(sl.value * 100.0))


func _listen(i: int) -> void:
	listening = i
	_update_keys()


func _update_keys() -> void:
	for i in slot_buttons.size():
		var b: Button = slot_buttons[i]
		if listening == i:
			b.text = "…"
		elif i == MOBA_ROW:
			b.text = Settings.code_name(Settings.moba_main_2_key)
		else:
			var digit: int = Settings.SLOT_DIGITS[i]
			var name := Settings.code_name(Settings.bindings[i])
			b.text = name if digit == KEY_NONE else tr("%s (ou %s)") % [name, Settings.key_name(digit)]
	for i in action_buttons.size():
		var a: String = Settings.GAME_ACTIONS[i]
		var extra: Array = Settings.ACTION_EXTRAS.get(a, [])
		var txt := Settings.action_key_name(a)
		if not extra.is_empty():
			txt += tr(" (ou %s)") % tr(", ").join(extra.map(func(k): return Settings.key_name(k)))
		action_buttons[i].text = "…" if listening == ACTION_ROW0 + i else txt
	for i in pad_slot_buttons.size():
		pad_slot_buttons[i].text = "…" if listening == PAD_ROW0 + i else Settings.pad_name_of(Settings.pad_bindings[i])
	for i in pad_action_buttons.size():
		pad_action_buttons[i].text = "…" if listening == PAD_ACTION_ROW0 + i else Settings.pad_name_of(Settings.pad_actions[Settings.PAD_ACTIONS[i]])
	if pad_style_select != null:
		pad_style_select.select(maxi(0, Settings.PAD_STYLES.find(Settings.pad_style)))
	if listening >= PAD_ACTION_ROW0:
		keys_hint.text = tr("Appuie sur un bouton de la manette pour : %s (Start ou Échap : annuler).") % tr(Settings.GAME_ACTION_NAMES[Settings.PAD_ACTIONS[listening - PAD_ACTION_ROW0]]).to_lower()
	elif listening >= PAD_ROW0:
		keys_hint.text = tr("Appuie sur un bouton ou une gâchette de la manette pour : %s (Start ou Échap : annuler, %s : aucun).") % [tr(SLOT_LABELS[listening - PAD_ROW0]).to_lower(), Settings.pad_name_of(JOY_BUTTON_BACK)]
	elif listening >= ACTION_ROW0:
		keys_hint.text = tr("Appuie sur une touche pour : %s (Échap : annuler).") % tr(Settings.GAME_ACTION_NAMES[Settings.GAME_ACTIONS[listening - ACTION_ROW0]]).to_lower()
	elif listening == MOBA_ROW:
		keys_hint.text = "Appuie sur une touche pour la compétence principale 2 en mode MOBA (Échap : annuler)."
	elif listening >= 0:
		keys_hint.text = tr("Appuie sur une touche ou un bouton de la souris pour : %s (Échap : annuler, Retour arrière : aucune).") % tr(SLOT_LABELS[listening]).to_lower()
	elif _asking:
		keys_hint.text = ""
	_asking = listening >= 0


## Pendant l'attente d'une commande : la touche ou le bouton de souris pressé est assigné à
## l'emplacement, sauf si une autre commande du jeu (déplacement, esquive, arbre) l'utilise déjà.
## La ligne du mode MOBA n'accepte qu'une touche (le clic droit y sert à marcher).
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if rhythm_testing and event.is_action_pressed("dash") and not event.is_echo():
		rhythm_press(Time.get_ticks_usec() / 1e6)
	if listening < 0:
		# LB et RB : onglet précédent ou suivant.
		var jb := event as InputEventJoypadButton
		if jb != null and jb.pressed and (jb.button_index == JOY_BUTTON_LEFT_SHOULDER or jb.button_index == JOY_BUTTON_RIGHT_SHOULDER):
			get_viewport().set_input_as_handled()
			var n := TAB_NAMES.size()
			show_tab((tab + (1 if jb.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1) + n) % n)
			tab_buttons[tab].grab_focus()
			Sfx.play("clic")
		return
	if listening >= PAD_ROW0:
		_listen_pad(event)
		return
	var code := KEY_NONE
	var k := event as InputEventKey
	var m := event as InputEventMouseButton
	if k != null and k.pressed and not k.echo:
		code = k.physical_keycode
	elif m != null and m.pressed and listening < MOBA_ROW and m.button_index in Settings.MOUSE_BUTTONS:
		code = -m.button_index
	else:
		return
	get_viewport().set_input_as_handled()
	var i := listening
	listening = -1
	if code == KEY_ESCAPE:
		pass
	elif i >= ACTION_ROW0:
		var taken := Settings.set_action_key(Settings.GAME_ACTIONS[i - ACTION_ROW0], code)
		if taken == "":
			Settings.save_settings()
			keys_hint.text = ""
		else:
			keys_hint.text = tr("%s est déjà utilisée : %s.") % [Settings.code_name(code), taken]
	elif code == KEY_BACKSPACE and i != MOBA_ROW:
		Settings.set_binding(i, KEY_NONE)
		Settings.save_settings()
	elif code > 0 and Settings.key_owner(code) != "":
		keys_hint.text = tr("%s est déjà utilisée par une autre commande.") % Settings.code_name(code)
	elif i == MOBA_ROW:
		Settings.set_moba_main_2_key(code)
		Settings.save_settings()
		keys_hint.text = ""
	else:
		Settings.set_binding(i, code)
		Settings.save_settings()
		keys_hint.text = ""
	_update_keys()
	_update_move_mode()


## Attente d'un bouton de manette (barre ou commande du jeu). Start ou Échap annulent ; pour la barre,
## Affichage (Partage) retire la liaison.
func _listen_pad(event: InputEvent) -> void:
	var k := event as InputEventKey
	var code := Settings.pad_code_of(event)
	if k != null and k.pressed and k.physical_keycode == KEY_ESCAPE:
		code = JOY_BUTTON_START
	elif code == JOY_BUTTON_INVALID:
		return
	get_viewport().set_input_as_handled()
	var i := listening
	listening = -1
	var taken := ""
	if code == JOY_BUTTON_START:
		pass
	elif i >= PAD_ACTION_ROW0:
		taken = Settings.set_pad_action(Settings.PAD_ACTIONS[i - PAD_ACTION_ROW0], code)
	elif code == JOY_BUTTON_BACK:
		taken = Settings.set_pad_binding(i - PAD_ROW0, JOY_BUTTON_INVALID)
	else:
		taken = Settings.set_pad_binding(i - PAD_ROW0, code)
	if taken == "":
		Settings.save_settings()
		keys_hint.text = ""
	else:
		keys_hint.text = tr("%s est déjà utilisé : %s.") % [Settings.pad_name_of(code), taken]
	_update_keys()
	# Le bouton relâché ne doit pas relancer l'écoute : le focus reste sur la ligne.


func _on_language(index: int) -> void:
	Settings.set_locale("" if index == 0 else Loc.LOCALES[index - 1])
	Settings.save_settings()


func _update_language() -> void:
	language_select.select(0 if Settings.locale == "" else Loc.LOCALES.find(Settings.locale) + 1)


## Changement de langue à chaud : les Control se retraduisent seuls ; les textes composés ici sont
## refaits.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_update_labels()
		_update_shake_label()
		_update_pct(flash_slider, Loc.key("Aucun"))
		_update_pct(hitstop_slider, Loc.key("Aucune"))
		_update_pct(rumble_slider, Loc.key("Aucune"))
		_update_wind_label()
		_update_access()
		_update_difficulty()
		_update_move_mode()
		_update_aim_mode()
		_update_language()
		_update_keys()
		_fit.call_deferred()


func _on_difficulty(index: int) -> void:
	Settings.set_difficulty(Settings.DIFFICULTIES[index])
	Settings.save_settings()
	_update_difficulty()


func _update_difficulty() -> void:
	difficulty_select.select(maxi(0, Settings.DIFFICULTIES.find(Settings.difficulty)))
	difficulty_hint.text = Loc.data(str(Difficulty.mode(Settings.difficulty).get("text", "")))


func _on_move_mode(index: int) -> void:
	Settings.set_move_mode(Settings.MOVE_MODES[index])
	Settings.save_settings()
	_update_move_mode()


func _update_move_mode() -> void:
	move_select.select(maxi(0, Settings.MOVE_MODES.find(Settings.move_mode)))
	move_hint.text = Settings.move_mode_text(Settings.move_mode)


func _on_aim_mode(index: int) -> void:
	Settings.set_aim_mode(Settings.AIM_MODES[index])
	Settings.save_settings()
	_update_aim_mode()


func _update_aim_mode() -> void:
	aim_select.select(maxi(0, Settings.AIM_MODES.find(Settings.aim_mode)))
	aim_hint.text = Settings.aim_mode_text(Settings.aim_mode)


func _on_shake(v: float) -> void:
	Settings.set_shake(v)
	Settings.save_settings()
	_update_shake_label()


func _update_shake_label() -> void:
	shake_label.text = Loc.key("Aucune") if shake_slider.value <= 0.001 else Loc.pct(roundi(shake_slider.value * 100.0))


## Pourcentage d'un curseur, ou « zero » à 0.
func _update_pct(sl: HSlider, zero: String) -> void:
	if sl != null:
		sl.get_meta("label").text = zero if sl.value <= 0.001 else Loc.pct(roundi(sl.value * 100.0))


func _update_access() -> void:
	contrast_box.button_pressed = Settings.high_contrast
	text_select.select(maxi(0, Settings.TEXT_SCALES.find(Settings.text_scale)))
	colorblind_select.select(maxi(0, Settings.COLORBLIND_MODES.find(Settings.colorblind_mode)))
	var parts: Array = []
	if Settings.colorblind_mode != "aucun":
		parts.append(tr("Les dangers, les élites et le butin changent de teinte ; les zones d'attaque annoncées sont hachurées."))
	if Settings.high_contrast:
		parts.append(tr("Textes secondaires et filets plus marqués, zones de danger plus opaques."))
	if Settings.text_scale != 1.0:
		parts.append(tr("La taille du texte s'applique aux écrans ouverts ensuite."))
	access_hint.text = " ".join(parts)


func _on_wind(v: float) -> void:
	Settings.set_wind(v)
	Settings.save_settings()
	_update_wind_label()


func _update_wind_label() -> void:
	wind_label.text = Loc.key("Coupées") if wind_slider.value <= 0.001 else Loc.pct(roundi(wind_slider.value * 100.0))


## Hauteur du panneau : tout le contenu s'il tient, sinon 90 % de la fenêtre (le reste défile).
func _fit() -> void:
	if _scroll == null:
		return
	# Hauteur fixe, celle de l'onglet le plus long : le cadre ne saute pas d'un onglet à l'autre.
	var room := get_viewport().get_visible_rect().size.y * 0.9 - 250.0
	var tallest := 0.0
	for page in pages:
		tallest = maxf(tallest, page.get_combined_minimum_size().y)
	_scroll.custom_minimum_size = Vector2(0, minf(tallest, room))


func open() -> void:
	visible = true
	_fit.call_deferred()
	listening = -1
	keys_hint.text = ""
	_update_keys()
	volume_slider.value = Settings.volume
	music_slider.value = Settings.music_volume
	sfx_slider.value = Settings.sfx_volume
	ambience_slider.value = Settings.ambience_volume
	fullscreen_box.button_pressed = Settings.fullscreen
	hints_box.button_pressed = Settings.show_hints
	numbers_select.select(Settings.DAMAGE_NUMBERS.find(Settings.damage_numbers))
	zoom_select.select(maxi(0, Settings.CAMERA_ZOOMS.find(Settings.camera_zoom)))
	shake_slider.value = Settings.shake_scale
	flash_slider.value = Settings.flash_scale
	hitstop_slider.value = Settings.hitstop_scale
	rumble_slider.value = Settings.rumble_scale
	focus_box.button_pressed = Settings.pause_on_focus_loss
	_update_access()
	_update_report_hint()
	wind_slider.value = Settings.wind
	reduce_box.button_pressed = Settings.reduce_effects
	_update_difficulty()
	_update_move_mode()
	_update_aim_mode()
	show_tab(0)
	tab_buttons[0].grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
