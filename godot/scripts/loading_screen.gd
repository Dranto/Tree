## Écran de chargement « Herbier » : papier sombre, nom du jeu, étape en cours et filet d'or qui se
## remplit, avec une feuille qui se balance au bout. Le même écran sert du clic sur « Nouvelle partie »
## ou « Continuer » (flow.gd : la scène de jeu se charge en arrière-plan, le monde se construit) jusqu'à
## la fin de la préparation du monde (world_preload.gd), qui le reprend sans qu'il clignote.
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")

## Avancée (0 à 1) et étape montrée (texte à traduire ; vide : « Le monde se prépare… »).
var progress := 0.0
var step_name := ""
## Tant que vrai, aucune touche n'atteint le jeu ni les menus (le menu pause relancerait l'arbre).
var blocking := true
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(_event: InputEvent) -> void:
	if blocking:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var sz := get_viewport_rect().size
	# Opaque : le monde en construction (et les carrés de compilation des shaders) restent cachés.
	var bg := UiTheme.PANEL_BG.darkened(0.35)
	bg.a = 1.0
	draw_rect(Rect2(Vector2.ZERO, sz), bg)
	var k := sz.y / UiTheme.BASE_VIEW.y
	var title_font := UiTheme.display(500, 2)
	var font := UiTheme.serif()
	var c := Vector2(sz.x * 0.5, sz.y * 0.5)
	draw_string(title_font, Vector2(0, c.y - 40.0 * k), Loc.game_name(), HORIZONTAL_ALIGNMENT_CENTER, sz.x, int(54 * k), UiTheme.PAPER)
	var w := 360.0 * k
	var y := c.y + 10.0 * k
	var p := clampf(progress, 0.0, 1.0)
	draw_line(Vector2(c.x - w * 0.5, y), Vector2(c.x + w * 0.5, y), UiTheme.FILET_NORMAL, maxf(1.0, 2.0 * k))
	draw_line(Vector2(c.x - w * 0.5, y), Vector2(c.x - w * 0.5 + w * p, y), UiTheme.GOLD, maxf(2.0, 3.0 * k))
	# Une feuille qui se balance au bout du filet : l'écran vit, même pendant une longue cuisson.
	var tip := Vector2(c.x - w * 0.5 + w * p, y)
	draw_colored_polygon(UiTheme.leaf_points(tip + Vector2(0, -2.0 * k), -PI / 2.0 + sin(_t * 3.0) * 0.35, 16.0 * k, 7.0 * k), UiTheme.LEAF)
	var line := tr("Le monde se prépare…")
	if step_name != "":
		line = tr(step_name)
	draw_string(font, Vector2(0, y + 40.0 * k), line, HORIZONTAL_ALIGNMENT_CENTER, sz.x, int(22 * k), UiTheme.SOFT_NORMAL)
