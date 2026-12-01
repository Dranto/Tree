## Compteur de performance (F3, ou « -- --compteur » au lancement) : temps par image moyen et 99e centile
## sur les 2 dernières secondes, pas de jeu par image, appels de rendu et objets de l'image. Sert à mesurer
## sur une vraie machine (PC d'un testeur, Steam Deck) ce que le banc du conteneur ne voit pas (rendu
## logiciel). Caché par défaut ; rien n'est dessiné tant qu'il est caché.
extends CanvasLayer

const WINDOW := 2.0
const REFRESH := 0.5

var _label: Label
var _frames: PackedFloat32Array = []
var _clock := 0.0
var _phys := 0
var _shown_frames := 0


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(8, 6)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.82))
	_label.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.05))
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	set_shown("--compteur" in OS.get_cmdline_user_args())


func set_shown(on: bool) -> void:
	visible = on
	set_process(on)
	_frames.clear()
	_clock = 0.0
	_shown_frames = 0
	_phys = Engine.get_physics_frames()
	_label.text = ""


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F3:
		set_shown(not visible)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_frames.append(delta * 1000.0)
	_shown_frames += 1
	var limit := maxi(1, int(WINDOW / maxf(delta, 0.001)))
	if _frames.size() > limit * 2:
		_frames = _frames.slice(_frames.size() - limit)
	_clock += delta
	if _clock < REFRESH:
		return
	var steps := float(Engine.get_physics_frames() - _phys) / maxf(1.0, _shown_frames)
	_clock = 0.0
	_shown_frames = 0
	_phys = Engine.get_physics_frames()
	_label.text = text_for(_frames, steps, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))


## Texte du compteur (outil de mesure, pas traduit).
static func text_for(frames: PackedFloat32Array, steps: float, calls: int, objects: int) -> String:
	if frames.is_empty():
		return ""
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	for v in sorted:
		total += v
	var avg := total / sorted.size()
	var p99: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))]
	return "%.1f ms (%d i/s) · 99 %% : %.1f ms · pas de jeu %.1f · %d appels · %d objets" % [avg, roundi(1000.0 / maxf(avg, 0.001)), p99, steps, calls, objects] # i18n: non (compteur de mesure, F3)
