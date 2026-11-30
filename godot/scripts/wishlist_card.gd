## Carte « Liste de souhaits » dans le monde (jalon Vitrine, lot V4), en démo seulement : un petit
## cadre Herbier en bas de l'écran, sans pause ni texte à lire de plus que son nom.
##
## Elle apparaît quand la démo est finie (Mère-Ronce vaincue) :
##   - après la victoire, dès que la reverdie est finie, pendant SHOW_TIME secondes ;
##   - près du sceau de la graine (demo_wall.gd › near_seal), tant que le héros y est.
## Un clic l'ouvre (page du jeu complet : overlay Steam, sinon navigateur, wishlist.gd). À la manette
## ou au clavier, le glyphe sous la carte rappelle la pause (Start, Échap) : son premier choix est
## alors « Liste de souhaits » (pause_menu.gd). Elle s'efface pendant un combat de boss, l'Arbre et
## la carte du monde. Réglage « Afficher les aides » : sans effet ici (c'est un bouton, pas une aide).
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const PadGlyphs = preload("res://scripts/pad_glyphs.gd")
const Wishlist = preload("res://scripts/wishlist.gd")
const Demo = preload("res://scripts/demo.gd")

## Durée d'affichage après la victoire (s).
const SHOW_TIME := 30.0
## Distance au bas de l'écran (px) : au-dessus de la barre de compétences.
const BOTTOM := 190.0

var main
## Temps d'affichage restant après la victoire (s).
var remaining := 0.0
## Opacité (0 à 1).
var k := 0.0
var button: Button
var _panel: PanelContainer
var _hint: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.make()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiTheme.cadre(true, Color(UiTheme.PAPER, 0.94), UiTheme.GOLD, 18))
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_bottom = -BOTTOM
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	_panel.add_child(col)
	button = UiTheme.menu_item(Loc.key("Liste de souhaits"), 26, HORIZONTAL_ALIGNMENT_CENTER, 300)
	button.pressed.connect(open_page)
	col.add_child(button)
	_hint = Control.new()
	_hint.custom_minimum_size = Vector2(300, 34)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.draw.connect(_draw_hint)
	col.add_child(_hint)
	_panel.visible = false
	_panel.modulate.a = 0.0
	process_mode = Node.PROCESS_MODE_PAUSABLE


## La démo vient de finir (la reverdie de la Mère-Ronce est terminée) : la carte se montre un moment.
func victory() -> void:
	if Wishlist.available() and Demo.finished(Game.flags):
		remaining = SHOW_TIME


func open_page() -> String:
	return Wishlist.open(SteamBridge)


## La carte est due : démo finie et rien d'autre n'occupe l'écran.
func due() -> bool:
	if not Wishlist.available() or main == null or not is_instance_valid(main) or not Demo.finished(Game.flags):
		return false
	var wall = main.get("demo_wall")
	var near: bool = wall != null and bool(wall.near_seal)
	return remaining > 0.0 or near


func _process(delta: float) -> void:
	var show_it := due() and not _covered()
	if remaining > 0.0:
		remaining = maxf(0.0, remaining - delta)
	k = move_toward(k, 1.0 if show_it else 0.0, delta / 0.6)
	_panel.visible = k > 0.01
	_panel.modulate.a = k
	button.disabled = k < 0.6
	if _panel.visible:
		_hint.queue_redraw()


## Un combat de boss, l'Arbre, la carte ou la reverdie prennent déjà l'écran.
func _covered() -> bool:
	if main.in_boss_fight() or main.tree_ui.visible:
		return true
	var q = main.get("quest_ui")
	return q != null and (q.current != "" or q.fanfare.active or q.world_ending.active)


## Sous le bouton : le glyphe de la pause (Start à la manette, Échap sinon).
func _draw_hint() -> void:
	var c := Vector2(_hint.size.x / 2.0, 17.0)
	if Settings.pad_active():
		PadGlyphs.draw(_hint, c, JOY_BUTTON_START, 0.85 * k, 28.0)
		return
	var f := UiTheme.serif(500, 3)
	var s := Loc.t("Échap")
	var fs := UiTheme.legible(15)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(c.x - w / 2.0 - 10.0, 2.0, w + 20.0, 28.0)
	_hint.draw_rect(r, Color(UiTheme.PAPER_DARK, 0.9 * k), true)
	_hint.draw_rect(r, Color(UiTheme.GOLD, 0.8 * k), false, 1.2)
	_hint.draw_string(f, Vector2(r.position.x + 10.0, r.position.y + 20.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiTheme.INK, k))
