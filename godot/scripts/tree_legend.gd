## Légende des formes de nœuds de l'Arbre de vie (jalon 14.5 L) : un petit cartouche d'herbier en bas
## à droite de l'écran de l'arbre. Ouvert la première fois que l'on ouvre l'arbre, replié ensuite (le
## titre seul reste, un clic le rouvre) ; le choix du joueur est gardé dans Game.flags. Maintenir Maj
## (ou le détail de la manette) le déplie le temps de lire.
##
## Les échantillons sont dessinés par tree_ui.gd (draw_kind_sample), comme les nœuds au zoom moyen :
## la légende suit d'elle-même toute retouche des formes.
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")

## Drapeau de Game.flags : vrai si la légende est repliée (absent : jamais vue, donc ouverte).
const FLAG := "legende_arbre_repliee"
const ROWS := [ # i18n (début)
	["small", "Statistique"],
	["notable", "Passif notable"],
	["keystone", "Nœud clé"],
	["skill", "Compétence"],
	["attack", "Attaque de base"],
	["mutation", "Mutation"],
	["mastery", "Maîtrise"],
	["withered", "Nœud flétri"],
	["border", "Frontière"],
] # i18n (fin)
const TITLE := "Formes des nœuds" # i18n
const FS_TITLE := 16
const FS_ROW := 14
const ROW_H := 23.0
const ICON_R := 8.5
const PAD := 12.0

var ui
var font: Font
## Vrai si la légende est repliée (titre seul).
var folded := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	font = ThemeDB.fallback_font
	folded = bool(Game.flags.get(FLAG, false))
	mouse_entered.connect(func(): if ui != null: ui.hover = -1)
	if ui != null and ui.has_signal("toggled"):
		ui.toggled.connect(_on_tree_toggled)
	Settings.changed.connect(refresh)
	refresh()


## Première fermeture de l'arbre : la légende se replie pour les fois suivantes.
func _on_tree_toggled(open: bool) -> void:
	if open:
		folded = bool(Game.flags.get(FLAG, false))
	elif not Game.flags.has(FLAG):
		Game.flags[FLAG] = true
		folded = true
	refresh()


## Dépliée : repliée par le joueur, mais Maj maintenue la rouvre le temps de lire.
func expanded() -> bool:
	return not folded or (ui != null and ui.detail)


func set_folded(on: bool) -> void:
	folded = on
	Game.flags[FLAG] = on
	refresh()


func _title_text() -> String:
	return ("▾ " if expanded() else "▸ ") + Loc.t(TITLE)


## Taille du cartouche (la largeur suit le plus long libellé, dans la langue du jeu).
func wanted_size() -> Vector2:
	var fs_t := UiTheme.legible(FS_TITLE)
	var fs_r := UiTheme.legible(FS_ROW)
	var w := font.get_string_size(_title_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_t).x
	if expanded():
		for row in ROWS:
			w = maxf(w, ICON_R * 2.0 + 12.0 + font.get_string_size(Loc.t(row[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_r).x)
	var h := PAD + fs_t + 6.0
	if expanded():
		h += 6.0 + ROWS.size() * _row_h()
	return Vector2(ceilf(w + PAD * 2.0), ceilf(h + PAD * 0.6))


func _row_h() -> float:
	return maxf(ROW_H, UiTheme.legible(FS_ROW) + 8.0)


## Place le cartouche en bas à droite de l'écran de l'arbre.
func refresh() -> void:
	if ui == null:
		return
	size = wanted_size()
	position = Vector2(ui.size.x - size.x - ui.MARGIN, ui.size.y - size.y - ui.MARGIN)
	queue_redraw()


## Ligne de base du titre, et de chaque ligne de la légende (repère du cartouche).
func title_base() -> Vector2:
	return Vector2(PAD, PAD + font.get_ascent(UiTheme.legible(FS_TITLE)))


func row_center(i: int) -> Vector2:
	var top := PAD + UiTheme.legible(FS_TITLE) + 12.0
	return Vector2(PAD + ICON_R + 2.0, top + (i + 0.5) * _row_h())


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UiTheme.cadre(false, Color(UiTheme.PAPER, 0.95), UiTheme.GOLD, 10.0).draw(get_canvas_item(), r)
	var fs_t := UiTheme.legible(FS_TITLE)
	draw_string(font, title_base(), _title_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_t, UiTheme.GOLD)
	if not expanded():
		return
	var fs_r := UiTheme.legible(FS_ROW)
	var col := UiTheme.GOLD
	for i in ROWS.size():
		var c := row_center(i)
		ui.draw_kind_sample(self, ROWS[i][0], c, ICON_R, col)
		draw_string(font, Vector2(c.x + ICON_R + 10.0, c.y + font.get_ascent(fs_r) * 0.38), Loc.t(ROWS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_r, UiTheme.INK)


## Rectangles (à l'écran) des textes de la légende, pour le registre d'audit des tests visuels.
func audit() -> void:
	if not UiAudit.enabled or not visible:
		return
	var fs_t := UiTheme.legible(FS_TITLE)
	UiAudit.text_at("arbre", font, position + title_base(), _title_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_t, Transform2D.IDENTITY, "legende")
	if not expanded():
		return
	var fs_r := UiTheme.legible(FS_ROW)
	for i in ROWS.size():
		var c := position + row_center(i)
		UiAudit.text_at("arbre", font, Vector2(c.x + ICON_R + 10.0, c.y + font.get_ascent(fs_r) * 0.38), Loc.t(ROWS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_r, Transform2D.IDENTITY, "legende")


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		set_folded(expanded())
		accept_event()
