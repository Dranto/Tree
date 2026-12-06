## Builds enregistrés, sur l'écran de l'Arbre de vie (en haut à droite, à la place du résumé) :
## un panneau, pas un écran. La logique est dans game.gd (builds, switch_build, refund_cost).
##
## Une ligne par emplacement (data/respec.json, « slots ») : le nom (modifiable sur place), ce qu'il
## contient (nœuds appris, nœuds prévus, greffes posées) et ses actions :
## - « Charger » : bascule vers ce build. Gratuit dans le cercle d'un sanctuaire ravivé ; ailleurs, coûte
##   l'essence que coûterait l'oubli des nœuds qui disparaissent (le prix est écrit sur le bouton).
##   Un emplacement vide charge un build neuf : tous les points rendus, la couronne gardée.
## - « Copier ici » : enregistre le build actif, avec son plan, dans cet emplacement.
## - « Vider » : efface un emplacement qui n'est pas le build actif.
##
## En bas, le partage (build_share.gd) : « Copier le code » met le code du build actif dans le
## presse-papiers ; « Coller un code » range le build d'un code dans le premier emplacement vide (à
## charger ensuite, aux conditions habituelles) ; « Enregistrer l'image » range une image de l'arbre
## entier dans le dossier Images.
##
## Préparer un build sans dépenser : le mode plan (tree_panels.gd) trace des nœuds sans points ; le plan
## appartient au build actif et le suit d'un emplacement à l'autre. Un build qui demande plus de points
## que la partie n'en a garde ses nœuds en trop dans son plan.
extends PanelContainer

const UiTheme = preload("res://scripts/ui_theme.gd")
const BuildShare = preload("res://scripts/build_share.gd")
const HeroLook = preload("res://scripts/hero_look.gd")

const DIM := Color(0.731, 0.683, 0.574)
const PLAN := Color("f2d06b")
const SHORT := Color("e0675e")
const WIDTH := 372.0

## Écran de l'arbre (tree_ui.gd) et outils (tree_panels.gd), pour les messages et le plan.
var ui
var panels
var _rows: VBoxContainer
var _share: HFlowContainer
## Dernière image enregistrée (chemin complet), pour les tests.
var last_picture := ""
var _picturing := false
var _rule: Label
var _names: Array = []
var _sig := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -WIDTH - 16.0
	offset_right = -16.0
	# Sous la barre d'outils, qui va jusqu'au milieu de l'écran en 1280×720.
	offset_top = 104.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var title := Label.new()
	title.text = "Builds"
	title.add_theme_font_override("font", UiTheme.font(true))
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	box.add_child(title)
	_rule = Label.new()
	_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rule.custom_minimum_size = Vector2(WIDTH - 24.0, 0)
	_rule.add_theme_font_size_override("font_size", UiTheme.legible(14))
	_rule.add_theme_color_override("font_color", DIM)
	box.add_child(_rule)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	box.add_child(_rows)
	_share = HFlowContainer.new()
	_share.add_theme_constant_override("h_separation", 4)
	_share.add_theme_constant_override("v_separation", 6)
	_share.custom_minimum_size = Vector2(WIDTH - 24.0, 0)
	box.add_child(_share)
	_button(_share, Loc.key("Copier le code"), copy_code).tooltip_text = Loc.key("Met le code du build actif dans le presse-papiers, à envoyer à un ami.")
	_button(_share, Loc.key("Coller un code"), func(): paste_code(DisplayServer.clipboard_get())).tooltip_text = Loc.key("Range le build du presse-papiers dans un emplacement vide, à charger ensuite.")
	_button(_share, Loc.key("Enregistrer l'image"), save_picture).tooltip_text = Loc.key("Enregistre une image de l'arbre entier dans le dossier Images.")
	Game.tree_changed.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	# L'essence et le sanctuaire changent sans tree_changed (expérience gagnée, joueur qui bouge) :
	# le panneau se refait quand ce qu'il affiche change.
	if is_visible_in_tree() and _signature() != _sig:
		refresh()


func _signature() -> String:
	var parts := PackedStringArray([str(Game.active_build), str(Game.essence()), str(Game.at_sanctuary), str(Game.allocated.size())])
	for i in Game.build_slots():
		parts.append(str(Game.switch_cost(i)))
	return "/".join(parts)


## Texte de la règle d'oubli, selon l'endroit où se tient le joueur.
func rule_text() -> String:
	var r: Dictionary = preload("res://scripts/content.gd").respec()
	if Game.at_sanctuary and bool(r.get("free_at_sanctuary", true)):
		return Loc.t("Au sanctuaire : oublier des nœuds et changer de build est gratuit.\n« Nouveau » repart de la graine, « Copier ici » enregistre le build actif.")
	return Loc.t("Près de la graine (anneaux 1 à %d), oublier est gratuit. Plus loin, cela coûte de l'essence, prise sur le niveau en cours (%d en réserve). Au sanctuaire, tout est gratuit.\n« Nouveau » repart de la graine, « Copier ici » enregistre le build actif.") % [int(r.get("free_rings", 3)), Game.essence()]


func refresh() -> void:
	if _rows == null:
		return
	# Ne pas refaire les lignes pendant la saisie d'un nom.
	for e in _names:
		if is_instance_valid(e) and e.has_focus():
			return
	_sig = _signature()
	_rule.text = rule_text()
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_names = []
	for i in Game.build_slots():
		_rows.add_child(_row(i))
	if ui != null and ui.pad != null:
		ui.pad.builds_refreshed()


## Boutons du panneau, dans l'ordre de lecture, pour la manette (zone « builds » de tree_pad.gd).
## Les noms se renomment au clavier ; à la manette, avec le bouton « Renommer », présent seulement
## quand le clavier virtuel de Steam est là (Steam Deck, Big Picture).
func pad_controls() -> Array:
	var out: Array = []
	if _rows == null:
		return out
	for b in _rows.find_children("*", "Button", true, false) + _share.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion():
			out.append(b)
	return out


func _row(i: int) -> Control:
	var info: Dictionary = Game.build_info(i)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	var name_edit := LineEdit.new()
	name_edit.text = info["name"]
	name_edit.max_length = 24
	name_edit.custom_minimum_size = Vector2(150, 0)
	name_edit.context_menu_enabled = false
	name_edit.add_theme_color_override("font_color", UiTheme.GOLD if info["active"] else UiTheme.INK)
	name_edit.text_submitted.connect(func(t): _rename(i, t, name_edit))
	name_edit.focus_exited.connect(func(): _rename(i, name_edit.text, null))
	# Steam Deck : un toucher sur le nom ouvre le clavier flottant de Steam (sans effet ailleurs).
	name_edit.focus_entered.connect(func(): SteamBridge.show_keyboard(name_edit))
	_names.append(name_edit)
	head.add_child(name_edit)
	if SteamBridge.text_input_available():
		_button(head, Loc.key("Renommer"), func(): ask_name(i))
	if info["active"]:
		var tag := Label.new()
		tag.text = Loc.key("actif")
		tag.add_theme_color_override("font_color", UiTheme.LEAF)
		head.add_child(tag)
	else:
		var cost: int = Game.switch_cost(i)
		var load_b: Button = _button(head, Loc.key("Nouveau") if info["empty"] else Loc.key("Charger"), func(): load_build(i))
		if cost > 0:
			load_b.text = Loc.t(load_b.text) + " · %d" % cost
			load_b.tooltip_text = Loc.t("Coûte %d essence hors d'un sanctuaire.") % cost
		load_b.disabled = cost > Game.essence()
		_button(head, Loc.key("Copier ici"), func(): copy_here(i))
		if not info["empty"]:
			_button(head, Loc.key("Vider"), func(): clear(i))
	var detail := Label.new()
	detail.add_theme_font_size_override("font_size", UiTheme.legible(13))
	detail.add_theme_color_override("font_color", DIM)
	if info["empty"]:
		detail.text = "Vide"
	else:
		var parts := PackedStringArray([Loc.t("%d nœud(s) appris") % info["nodes"]])
		if info["planned"] > 0:
			parts.append(Loc.t("%d prévu(s)") % info["planned"])
		parts.append(Loc.t("%d greffe(s)") % info["grafts"])
		detail.text = "  ·  ".join(parts) # i18n: non (morceaux déjà traduits)
	col.add_child(detail)
	return col


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Renommer à la manette : clavier virtuel plein écran de Steam, le nom est pris à la validation.
func ask_name(i: int) -> bool:
	return SteamBridge.ask_text(tr("Nom du build"), Game.build_name(i), 24, func(t: String):
		_rename(i, t, null)
		refresh())


func _rename(i: int, text: String, edit) -> void:
	if text.strip_edges() != Game.build_name(i):
		Game.rename_build(i, text)
	if edit != null:
		edit.release_focus()
	_autosave()


## Bascule vers le build i (voir Game.switch_build). Renvoie false si l'essence ne suffit pas.
func load_build(i: int) -> bool:
	var cost: int = Game.switch_cost(i)
	if not Game.switch_build(i):
		_say(Loc.t("Changer de build ici coûte %d essence : il t'en manque %d. Au sanctuaire, c'est gratuit.") % [cost, cost - Game.essence()])
		return false
	if panels != null:
		panels.planner.clear_undo()
	var info: Dictionary = Game.build_info(i)
	var text := Loc.t("Build « %s » chargé") % info["name"]
	if cost > 0:
		text += Loc.t(" (%d essence)") % cost
	if info["planned"] > 0:
		text += Loc.t(" : %d nœud(s) attendent dans le plan") % info["planned"]
	_say(text)
	_autosave()
	return true


func copy_here(i: int) -> void:
	if Game.copy_build_to(i):
		_say(Loc.t("Build actif copié dans « %s »") % Game.build_name(i))
		_autosave()


func clear(i: int) -> void:
	if Game.clear_build(i):
		_say(Loc.t("« %s » vidé") % Game.build_name(i))
		_autosave()


# --- Partage ---

## Code du build actif (build_share.gd), mis dans le presse-papiers. Renvoie le code.
func copy_code() -> String:
	var code := BuildShare.encode(Game.capture_build())
	DisplayServer.clipboard_set(code)
	_say(Loc.t("Code du build copié : colle-le dans un message pour le partager."))
	return code


## Range le build d'un code dans le premier emplacement vide. Renvoie le résultat de BuildShare.store
## ({"ok": false, …} si le code est illisible ou qu'aucun emplacement n'est libre).
func paste_code(code: String) -> Dictionary:
	var build: Dictionary = BuildShare.decode(code)
	if build.is_empty():
		_say(Loc.t("Ce n'est pas un code de build d'Arborescence."))
		return {"ok": false}
	var slot: int = BuildShare.free_slot(Game)
	if slot < 0:
		_say(Loc.t("Aucun emplacement libre : vide un build pour y coller ce code."))
		return {"ok": false}
	var res: Dictionary = BuildShare.store(Game, build, slot)
	if not res["ok"]:
		return res
	var text := Loc.t("Code collé dans « %s » : %d nœud(s)") % [Game.build_name(slot), res["nodes"]]
	if res["planned"] > 0:
		text += Loc.t(", %d dans le plan") % res["planned"]
	if res["missing_grafts"] > 0:
		text += Loc.t(", %d greffe(s) pas encore trouvée(s)") % res["missing_grafts"]
	_say(text + Loc.t(". « Charger » pour l'essayer."))
	refresh()
	_autosave()
	return res


## En-tête de l'image de l'arbre : build actif, niveau, nœuds appris et cycle du New Game+.
func picture_caption() -> String:
	var caption := Loc.t("%s  ·  Niveau %d  ·  %d nœud(s) appris") % [Game.build_name(Game.active_build), Game.level, Game.allocated.size() - 1]
	if Game.cycle > 1:
		caption += Loc.t("  ·  Cycle %d") % Game.cycle
	return caption


## Planche du build actif (arbre, héros, nom, code), image neuve ; coroutine. Vide si l'écran n'est pas là.
func make_picture() -> Image:
	var img: Image = await ui.picture(picture_caption())
	var cap := Game.capture_build()
	cap["name"] = Game.build_name(Game.active_build)
	return await BuildShare.board(self, img, cap, picture_caption().trim_prefix(Game.build_name(Game.active_build)).trim_prefix("  ·  "), HeroLook.current(), int(img.get_height() * (ui.HEADER_H + ui.TOOLBAR_H + 24.0) / ui.size.y))


## Planche du build, enregistrée dans le dossier Images. Renvoie le chemin ("" en cas d'échec).
func save_picture() -> String:
	if _picturing or ui == null:
		return ""
	_picturing = true
	var nm: String = Game.build_name(Game.active_build)
	var img: Image = await make_picture()
	var path := BuildShare.save_picture(img, nm)
	_picturing = false
	last_picture = path
	if path == "":
		_say(Loc.t("L'image n'a pas pu être enregistrée."))
	else:
		_say(Loc.t("Image enregistrée : %s") % path)
	return path


func _say(text: String) -> void:
	if panels != null:
		panels.say(text)


func _autosave() -> void:
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene != null and scene.has_method("request_autosave"):
		scene.request_autosave()
