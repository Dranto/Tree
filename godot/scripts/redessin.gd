## Redessins sans gaspillage : une fois par image même demandés au pas de jeu, et seulement à l'écran.
##
## Piège de Godot : la file des appels différés se vide après chaque pas de jeu. Un queue_redraw()
## demandé dans _physics_process relance donc _draw à chaque pas, deux à huit fois par image quand
## l'image est en retard (fin de partie sur un PC modeste : ~3 pas par image), alors que seule la
## dernière passe est vue. une_fois() reporte la demande au début de l'image (signal process_frame,
## après tous les pas de jeu) : un seul dessin, avec l'état du dernier pas, le même qu'avant.
class_name Redessin
extends RefCounted

## Vue de la caméra (repère du monde) et image où elle a été lue.
static var _view := Rect2()
static var _view_frame := -1


## Demande un redessin de ci : tout de suite hors du pas de jeu, au début de l'image sinon.
static func une_fois(ci: CanvasItem) -> void:
	if ci == null:
		return
	if not Engine.is_in_physics_frame() or not ci.is_inside_tree():
		ci.queue_redraw()
		return
	var tree := ci.get_tree()
	var c := Callable(ci, "queue_redraw")
	if not tree.process_frame.is_connected(c):
		tree.process_frame.connect(c, CONNECT_ONE_SHOT)


## Vrai si la position globale de ci, élargie de « marge » px (l'étendue de son dessin), touche la vue
## de la caméra : hors de la vue, un redessin ne change pas l'image (il est refait dès qu'il y entre).
static func vue(ci: CanvasItem, marge: float) -> bool:
	if ci == null or not ci.is_inside_tree():
		return false
	var f := Engine.get_process_frames()
	if f != _view_frame:
		_view_frame = f
		var vp := ci.get_viewport()
		_view = vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	return _view.grow(marge).has_point(ci.global_position)
