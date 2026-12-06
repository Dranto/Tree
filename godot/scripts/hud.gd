## Interface en jeu : vie, expérience, points à placer, compétences et état du monde.
## Construite en nœuds Control ancrés aux bords : elle suit la taille de la fenêtre.
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Content = preload("res://scripts/content.gd")
const DeathScreen = preload("res://scripts/death_screen.gd")
const EdgeMarkers = preload("res://scripts/edge_markers.gd")

## Part du monde qu'il est possible de raviver (disque de l'arbre sur la carte carrée).
const REVIVABLE := 0.67
## Emplacements de compétences : toujours MAX_SLOTS affichés, dont skill_slots débloqués
## (4 au départ) ; un emplacement vide est « libre », un emplacement pas encore débloqué « verrouillé ».
const MAX_SLOTS := 6
## Les deux premiers emplacements sont les compétences principales, lancées par les clics de la souris ;
## les suivants sont les compétences secondaires, lancées par une touche.
const MOUSE_SLOTS := 2
const MARGIN := 20

## Durée d'affichage d'une annonce (s), dont une seconde de fondu à la fin.
const BANNER_TIME := 3.0
## Une annonce de combat attend au plus ce temps qu'une annonce ordinaire ait été lue.
const BANNER_MIN := 1.2

var main
var banner_text := ""
var banner_time := 0.0
## Sorte de l'annonce affichée : « info » (objectifs, points, niveaux…) ou « combat ».
var banner_kind := "info"
## Annonces en attente, dans l'ordre : [texte, sorte]. Une seule annonce est visible à la fois.
## Pendant un combat de boss et l'écran de mort, les annonces ordinaires attendent la fin.
var banner_queue: Array = []
## Tutoriel discret : glyphes de touches qui apparaissent au bon moment (tutorial_glyphs.gd).
var glyphs
## Interface masquée par la touche « masquer_interface » ; opacité courante et durée du fondu.
var ui_hidden := false
var ui_alpha := 1.0
const UI_FADE := 0.25
var edge_markers
## Fiche des statistiques, visible tant qu'on tient la touche (stats_card.gd).
var stats_card

var _labels := {}
var _corner
var _vital
## Formes de l'attaque (principale et échos) et synergies actives, au-dessus de la vie.
var _attack_strip
var _banner: Label
var _slots: Array = []
var _slot_row: HBoxContainer
## Compétences acquises hors de la barre, à droite de celle-ci (Widgets.Reserve).
var _reserve
## Écran de mort et flèche vers la sève perdue (death_screen.gd).
var death_screen


const Widgets = preload("res://scripts/hud_widgets.gd")
const Controls = preload("res://scripts/controls_text.gd")
const Glyphs = preload("res://scripts/tutorial_glyphs.gd")
## Drapeau : nombre de greffes déjà vues dans l'Arbre (la feuille d'or du coin signale les suivantes).
const GRAFTS_SEEN := "greffes_vues"
const StatsCard = preload("res://scripts/stats_card.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.make()
	# Greffes déjà possédées à l'ouverture (partie chargée) : vues, seules les suivantes se signalent.
	if not Game.flags.has(GRAFTS_SEEN):
		Game.flags[GRAFTS_SEEN] = Game.graft_inventory.size()
	Game.graft_found.connect(_on_graft_found)
	_build_top_left()
	_build_bottom_left()
	_build_bottom_center()
	_build_banner()
	# Repères des Flétris hors de l'écran (caméra rapprochée) : sous le reste du HUD.
	edge_markers = EdgeMarkers.new()
	edge_markers.main = main
	add_child(edge_markers)
	glyphs = Glyphs.new()
	glyphs.main = main
	add_child(glyphs)
	stats_card = StatsCard.new()
	add_child(stats_card)
	death_screen = DeathScreen.new()
	death_screen.main = main
	add_child(death_screen)
	Settings.changed.connect(func(): _labels.clear())
	Settings.device_changed.connect(func(): _labels.clear())
	_refresh()


## Affiche une annonce en haut de l'écran, ou la met dans la file si une autre est visible.
## « kind » : « combat » pour les annonces d'un combat en cours (boss, siège du Cœur), qui passent
## devant les autres ; « info » pour le reste, qui attend la fin d'un combat de boss.
func banner(s: String, kind := "info") -> void:
	if (banner_text == s and banner_time > 0.0) or banner_queue.any(func(b): return b[0] == s):
		return
	if kind == "combat":
		# Devant les annonces ordinaires en attente, derrière les autres annonces de combat.
		var at := 0
		while at < banner_queue.size() and banner_queue[at][1] == "combat":
			at += 1
		banner_queue.insert(at, [s, kind])
	else:
		banner_queue.append([s, kind])
	_next_banner()


## Les annonces ordinaires attendent : combat de boss (seules les informations du combat restent)
## ou écran de mort.
func holds_info() -> bool:
	return in_boss_fight() or (death_screen != null and death_screen.is_showing())


func in_boss_fight() -> bool:
	return main != null and main.get("arena") != null and main.in_boss_fight()


## Passe à l'annonce suivante quand celle qui est affichée a fait son temps. Une annonce de
## combat abrège une annonce ordinaire déjà lue.
func _next_banner() -> void:
	if banner_queue.is_empty():
		return
	var showing := banner_time > 0.2
	if death_screen != null and death_screen.is_showing():
		return
	var pick := -1
	for i in banner_queue.size():
		if banner_queue[i][1] == "combat" or not holds_info():
			pick = i
			break
	if pick < 0:
		return
	if showing:
		var urgent: bool = banner_queue[pick][1] == "combat" and banner_kind != "combat"
		if not urgent or BANNER_TIME - banner_time < BANNER_MIN:
			return
	var b: Array = banner_queue.pop_at(pick)
	banner_text = b[0]
	banner_kind = b[1]
	banner_time = BANNER_TIME


## Retire les annonces de combat en attente (le combat vient de se finir par une mort).
func drop_combat_banners() -> void:
	banner_queue = banner_queue.filter(func(b): return b[1] != "combat")
	if banner_kind == "combat":
		banner_time = minf(banner_time, 0.0)


## Annonce visible à l'écran (texte vide s'il n'y en a pas).
func visible_banner() -> String:
	return banner_text if banner_time > 0.0 and _banner.visible else ""


## Vrai quand aucune annonce n'est affichée ni en attente.
func banners_idle() -> bool:
	return banner_time <= 0.0 and banner_queue.is_empty()


## Un glyphe du tutoriel est-il à l'écran ?
func hint_visible() -> bool:
	return glyphs != null and glyphs.visible_step() != ""


## Écran de mort (voir death_screen.gd et main.player_died).
func show_death(info: Dictionary) -> void:
	if glyphs != null:
		glyphs.hide_now()
	# Rien par-dessus l'écran de mort : une annonce ordinaire pas encore lue reprendra ensuite.
	if banner_time > 1.0 and banner_kind != "combat":
		banner_queue.push_front([banner_text, banner_kind])
	banner_time = 0.0
	_banner.visible = false
	death_screen.show_death(info)
## Nom de la touche selon la disposition du clavier du joueur (Z sur AZERTY pour « avancer »).
## À la manette : « pad:<code> », que les éléments du HUD dessinent en glyphe (pad_glyphs.gd).
func key_label(action: String) -> String:
	if Settings.pad_active():
		return "pad:%d" % Settings.pad_code(action)
	if not _labels.has(action):
		_labels[action] = Controls.action_label(action, true)
	return _labels[action]


func _label(parent: Node, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", UiTheme.fs(size_px))
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _build_top_left() -> void:
	# Pas de cadre : le coin n'est qu'un médaillon et trois repères sur le jeu.
	_corner = Widgets.Corner.new()
	_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, MARGIN)
	add_child(_corner)


func _build_bottom_left() -> void:
	_vital = Widgets.Vital.new()
	_vital.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, MARGIN)
	_vital.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_vital)
	_attack_strip = Widgets.AttackStrip.new()
	_attack_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, MARGIN)
	_attack_strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_attack_strip.offset_bottom = -(MARGIN + _vital.custom_minimum_size.y + 10.0)
	_attack_strip.offset_top = _attack_strip.offset_bottom - _attack_strip.custom_minimum_size.y
	add_child(_attack_strip)


func _build_bottom_center() -> void:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 10)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, MARGIN)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(v)
	var row := HBoxContainer.new()
	_slot_row = row
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for i in MAX_SLOTS:
		if i == MOUSE_SLOTS:
			# Un espace sépare les deux compétences de la souris des compétences secondaires.
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(14, 0)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(gap)
		var s := Widgets.Slot.new()
		s.index = i
		s.set_kind(Widgets.Slot.MOUSE_LEFT if i == 0 else (Widgets.Slot.MOUSE_RIGHT if i == 1 else Widgets.Slot.KEY))
		s.size_flags_vertical = Control.SIZE_SHRINK_END
		s.gui_input.connect(_on_slot_input.bind(i))
		s.swap_requested.connect(_on_slot_swap)
		s.place_requested.connect(_on_reserve_place)
		row.add_child(s)
		_slots.append(s)
	# La réserve ne fait pas partie de la rangée : la barre reste centrée quel que soit son contenu.
	_reserve = Widgets.Reserve.new()
	_reserve.visible = false
	_reserve.picked.connect(_on_reserve_pick)
	add_child(_reserve)


## Clic sur un emplacement débloqué : y poser la compétence prise dans la réserve, sinon y mettre
## une compétence acquise restée sans place.
func _on_slot_input(event: InputEvent, i: int) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and main and main.player:
		if main.player.pick_id != "":
			main.player.place_skill(i, main.player.pick_id)
		else:
			main.player.cycle_slot(i)


## Clic sur une compétence de la réserve : elle est prise (ou reposée si elle l'était déjà).
func _on_reserve_pick(id: String) -> void:
	if main and main.player:
		main.player.pick(id)


## Compétence de la réserve glissée sur un emplacement.
func _on_reserve_place(id: String, i: int) -> void:
	if main and main.player:
		main.player.place_skill(i, id)


## Touche d'un emplacement (« A · 1 ») ; vide pour un clic de souris, que l'emplacement dessine lui-même.
## En mode MOBA, le clic droit sert à marcher : la compétence principale 2 se lance alors à la touche.
func slot_keys_text(i: int) -> String:
	if Settings.pad_active():
		var code: int = Settings.pad_bindings[i]
		return "" if code == JOY_BUTTON_INVALID else "pad:%d" % code
	if i < MOUSE_SLOTS:
		return Controls.main_label(i + 1) if slot_is_key(i) else ""
	var digit := Settings.key_name(Settings.SLOT_DIGITS[i])
	return digit if Settings.effective_binding(i) == KEY_NONE else "%s · %s" % [Settings.binding_name(i), digit]


## Commande d'un emplacement : « Clic gauche », « Clic droit » ou la touche secondaire.
func slot_control(i: int) -> String:
	if Settings.pad_active():
		return Settings.pad_name_of(Settings.pad_bindings[i])
	return Settings.binding_name(i)


## Nom d'un emplacement pour l'infobulle : « Compétence principale 1 (Clic gauche) ».
func slot_title(i: int) -> String:
	if i < MOUSE_SLOTS:
		return Loc.t("Compétence principale %d (%s)") % [i + 1, slot_control(i)]
	return Loc.t("Compétence secondaire %d (%s)") % [i - MOUSE_SLOTS + 1, slot_control(i)]


## Un emplacement « souris » dont l'entrée est une touche (compétence 2 en mode MOBA) s'affiche comme une touche.
func slot_is_key(i: int) -> bool:
	return i < MOUSE_SLOTS and (Settings.pad_active() or not Settings.binding_is_mouse(i))


## Glisser une compétence sur un autre emplacement échange les deux (voir Widgets.Slot).
func _on_slot_swap(from: int, to: int) -> void:
	if main and main.player:
		main.player.swap_slots(from, to)

func _build_banner() -> void:
	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", UiTheme.fs(24))
	_banner.add_theme_color_override("font_color", Color(0.95, 0.92, 0.75))
	# Le cadre épouse le texte, centré : un cadre pleine largeur passait sous le suivi des
	# objectifs (en haut à droite) et l'audit d'interface y voyait un chevauchement.
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 140
	_banner.offset_bottom = 180
	add_child(_banner)


## Touche « masquer_interface » : l'interface (coin, vie, barre, barre de boss, objectifs, repères) se
## fond ; les annonces et l'écran de mort restent.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("masquer_interface") and not event.is_echo():
		if main != null and main.get("tree_ui") != null and main.tree_ui.visible:
			return
		ui_hidden = not ui_hidden
		get_viewport().set_input_as_handled()


## Éléments qui se fondent quand l'interface est masquée.
func _fading_nodes() -> Array:
	var out: Array = []
	for c in get_children():
		if c != _banner and c != death_screen:
			out.append(c)
	for c in get_parent().get_children():
		if c != self:
			out.append(c)
	if main != null and main.get("quest_ui") != null and main.quest_ui._tracker_layer != null:
		out.append_array(main.quest_ui._tracker_layer.get_children())
	return out


func _fade_ui(delta: float) -> void:
	var target := 0.0 if ui_hidden else 1.0
	if ui_alpha == target and not ui_hidden:
		return
	ui_alpha = move_toward(ui_alpha, target, delta / UI_FADE)
	for n in _fading_nodes():
		if n is CanvasItem:
			n.modulate.a = ui_alpha


func _process(delta: float) -> void:
	_fade_ui(delta)
	banner_time -= delta
	# Une annonce ordinaire en cours s'efface vite quand un combat de boss commence ou à la mort.
	if banner_kind != "combat" and holds_info() and banner_time > 0.4:
		banner_time = 0.4
	_next_banner()
	_refresh()


## Une greffe vient d'être trouvée : son nom flotte au-dessus du héros (la feuille d'or du coin reste jusqu'à l'Arbre).
func _on_graft_found(id: String) -> void:
	if main == null or main.player == null or not Content.grafts().has(id):
		return
	var name := Loc.data(str(Content.grafts()[id].get("name", id)))
	main.fx.text(main.player.position + Vector2(0, -56), name, Art.c("or"), 20, 2.2, 1)


## Une goutte de sève ramassée en « world_pos » (orb.gd, sève reprise) : elle file jusqu'à l'anneau
## du niveau, dans le coin (Widgets.Corner.add_drop). Rien pendant un combat de boss (coin masqué).
func sap_drop(world_pos: Vector2) -> void:
	if main == null or _corner == null or not _corner.visible:
		return
	var screen: Vector2 = main.get_viewport().get_canvas_transform() * world_pos
	_corner.add_drop(screen - _corner.global_position)


func _refresh() -> void:
	if main == null or main.player == null:
		return
	var s: Dictionary = Game.stats
	var p = main.player
	var hp_ratio: float = clampf(p.hp / s["max_hp"], 0.0, 1.0)
	_vital.set_value(hp_ratio, "%d / %d" % [roundi(p.hp), roundi(s["max_hp"])], p.heal_block > 0.0)
	var revived := minf(1.0, main.ground.ratio() / REVIVABLE)
	var on_ground := 0.0
	if main.lost_sap != null and is_instance_valid(main.lost_sap):
		on_ground = clampf(main.lost_sap.amount / Game.xp_to_next(), 0.0, 1.0)
	_corner.set_values(Game.level, clampf(Game.xp / Game.xp_to_next(), 0.0, 1.0), Game.points, key_label("toggle_tree"), revived, Game.kills, on_ground)

	_corner.set_new_graft(Game.graft_inventory.size() > int(Game.flags.get(GRAFTS_SEEN, 0)))

	var open: int = p.unlocked_slots()
	for s2 in _slots:
		var slot := s2 as Widgets.Slot
		var i: int = slot.index
		var id: String = p.bar[i] if i < p.bar.size() else ""
		if i >= open:
			slot.name_label.text = "verrouillé"
			slot.apply(Widgets.Slot.LOCKED, "", 0.0, 0.0, "", "")
		elif id == "":
			slot.name_label.text = Loc.key("libre")
			slot.as_key = _cached("slot_is_key:%d" % i, slot_is_key.bind(i))
			slot.apply(Widgets.Slot.FREE, "", 0.0, 0.0, _cached("slot_keys:%d" % i, slot_keys_text.bind(i)), _cached("slot_free:%d" % i, _free_tip.bind(i)))
		else:
			var cd: float = p.cds.get(id, 0.0)
			var maxcd: float = maxf(0.01, p.skill_cd.get(id, 1.0))
			slot.name_label.text = _cached("short:" + id, func(): return Loc.data(str(Content.skills()[id].get("short", id))))
			slot.apply(Widgets.Slot.SKILL, id, cd / maxcd if cd > 0.0 else 0.0, cd, _cached("slot_keys:%d" % i, slot_keys_text.bind(i)), _cached("slot_tip:%d:%s" % [i, id], _skill_tip.bind(i, id)))

	_refresh_reserve(p, open)
	_refresh_attack()

	if _banner.text != banner_text:
		_banner.text = banner_text
		var w := _banner.get_minimum_size().x
		_banner.offset_left = -w / 2.0
		_banner.offset_right = w / 2.0
	_banner.modulate.a = clampf(banner_time, 0.0, 1.0)
	_banner.visible = banner_time > 0.0

	# Pendant le combat de boss, seules les informations du combat restent (vie, compétences, barre du boss).
	_corner.visible = not in_boss_fight()


## Réserve à droite de la barre, et anneaux d'attente des emplacements quand une compétence est prise.
func _refresh_reserve(p, open: int) -> void:
	var ids: Array = p.unbarred_skills()
	var pad: int = Settings.pad_actions.get("bar_pick", JOY_BUTTON_INVALID) if Settings.pad_active() else JOY_BUTTON_INVALID
	var tips := {}
	for id in ids:
		tips[id] = _cached("reserve_tip:" + id, _reserve_tip.bind(id))
	_reserve.set_content(ids, p.pick_id, pad, tips)
	for s2 in _slots:
		s2.set_receiving(p.pick_id != "" and s2.index < open)
	if _reserve.visible:
		# Bas de la réserve au bas des médaillons de la barre, à sa droite.
		var r: Rect2 = _slot_row.get_global_rect()
		var right := 0.0
		for s2 in _slots:
			if s2.visible:
				right = maxf(right, s2.get_global_rect().end.x)
		var pos := Vector2(right + 22.0, r.position.y + Widgets.Slot.SIZE_MOUSE + 4.0 - _reserve.size.y)
		# Jamais hors de l'écran (fenêtre étroite) : la réserve remonte au-dessus de la barre s'il le faut.
		var limit := size.x - MARGIN
		if pos.x + _reserve.size.x > limit:
			pos = Vector2(limit - _reserve.size.x, r.position.y - _reserve.size.y - 8.0)
		if _reserve.position != pos:
			_reserve.position = pos


func _reserve_tip(id: String) -> String:
	var k: Dictionary = Content.skills()[id]
	return Loc.t("%s  (réserve)\n%s\nGlisse-la sur un emplacement, ou clique-la puis presse la commande de l'emplacement.") % [Loc.data(str(k.get("name", id))), Loc.data(str(k.get("desc", "")))]


## Formes de l'attaque et synergies : le bandeau au-dessus de la vie (sans annonce écrite).
func _refresh_attack() -> void:
	var st: Dictionary = Game.attack()
	var forms: Array = [st["form"]] + st.get("echoes", [])
	var syn: Array = st.get("synergies", [])
	if forms != _attack_strip.forms_shown or syn != _attack_strip.synergies_shown:
		_attack_strip.set_attack(forms, syn, "\n".join(Attack.describe(st)))
		_attack_strip.offset_top = _attack_strip.offset_bottom - _attack_strip.custom_minimum_size.y
		_attack_strip.offset_right = _attack_strip.offset_left + _attack_strip.custom_minimum_size.x


## Textes de l'interface qui ne dépendent que des réglages (touches, noms) : calculés une fois, puis
## gardés jusqu'au prochain changement des réglages (les noms des touches coûtent cher à chaque image).
func _cached(key: String, make: Callable):
	if not _labels.has(key):
		_labels[key] = make.call()
	return _labels[key]


func _free_tip(i: int) -> String:
	return Loc.t("%s : emplacement libre.\nClique pour y placer une compétence acquise, ou glisse-en une dessus.") % slot_title(i)


func _skill_tip(i: int, id: String) -> String:
	var k: Dictionary = Content.skills()[id]
	return Loc.t("%s  (%s)\n%s\nClique pour changer de compétence, ou glisse-la sur un autre emplacement.") % [Loc.data(str(k.get("name", id))), slot_control(i), Loc.data(str(k.get("desc", "")))]
