## Médaillons des compétences (Art.icon_badge) cuits en texture pour l'interface : chaque médaillon
## coûtait une trentaine d'appels de rendu (cercles, arcs lissés, icône), redessinés à chaque image par
## le moteur, soit ~500 appels pour la barre, la réserve et la bande d'attaque d'une fin de partie.
##
## Le médaillon est dessiné une fois dans un SubViewport, à l'échelle de l'écran et au même décalage
## sous le pixel que s'il était dessiné en direct, puis repassé en alpha droit (shaders/
## hero_unpremul.gdshader) : posé pixel pour pixel, il donne la même image qu'un dessin direct. En
## attendant sa cuisson (deux images), le médaillon est dessiné en direct. Désactivé (dessin direct)
## dans les tests qui comparent des images au pixel près et quand enabled est faux.
extends RefCounted

const Art = preload("res://scripts/art.gd")
const UNPREMUL = preload("res://shaders/hero_unpremul.gdshader")

static var enabled := true
## Médaillons gardés (les plus anciens rendus au-delà).
const KEEP := 96
## Marge autour du médaillon (pixels de l'écran) : ombre portée, traits lissés.
const MARGIN := 4.0

class Entry:
	var tex: Texture2D
	var vp: SubViewport
	var origin := Vector2.ZERO   # coin de la texture par rapport au coin du rectangle (pixels écran)

static var _ready := {}
static var _baking := {}
static var _order: Array = []
static var _holder: Node
## Nombre de médaillons cuits (lu par les tests).
static var baked := 0


## Dessine le médaillon « id » dans rect (repère local de ci), depuis le cache s'il est prêt.
static func badge(ci: CanvasItem, id: String, rect: Rect2, col := Color(0, 0, 0, 0)) -> void:
	if not enabled or not ci.is_inside_tree():
		Art.icon_badge(ci, id, rect, col)
		return
	var xf := _screen_xf(ci)
	var k := xf.get_scale().x
	# Rotation, échelle non uniforme : dessin direct.
	if absf(xf.get_rotation()) > 0.0001 or absf(xf.get_scale().y - k) > 0.0001 or k <= 0.0:
		Art.icon_badge(ci, id, rect, col)
		return
	var s0 := xf * rect.position
	var frac := (s0 - s0.floor()).snapped(Vector2(1.0 / 1024.0, 1.0 / 1024.0))
	var key := "%s|%s|%.3f,%.3f|%.4f|%.4f,%.4f" % [id, col.to_html(), rect.size.x, rect.size.y, k, frac.x, frac.y]
	var e: Entry = _ready.get(key)
	if e == null:
		if not _baking.has(key):
			_bake(ci, key, id, rect.size, col, k, frac)
		_baking[key].append(weakref(ci))
		Art.icon_badge(ci, id, rect, col)
		return
	_touch(key)
	# Coin de la texture, aligné sur les pixels de l'écran, ramené dans le repère local.
	var corner := s0.floor() - Vector2(MARGIN, MARGIN)
	ci.draw_set_transform_matrix(xf.affine_inverse() * Transform2D(0.0, corner))
	ci.draw_texture(e.tex, Vector2.ZERO)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Du repère local de ci aux pixels de la fenêtre, tel que le moteur le rend : les Control ont leur
## origine arrondie au pixel (gui/common/snap_controls_to_pixels), à chaque niveau.
static func _screen_xf(ci: CanvasItem) -> Transform2D:
	var snap := ci.get_viewport().gui_snap_controls_to_pixels
	var t := Transform2D.IDENTITY
	var n: Node = ci
	while n is CanvasItem:
		var l: Transform2D = n.get_transform()
		if snap and n is Control and absf(sin(n.rotation)) < 0.00001:
			l.origin = l.origin.round()
		t = l * t
		if n.top_level:
			break
		n = n.get_parent()
	return ci.get_viewport().get_final_transform() * ci.get_canvas_transform() * t


static func _bake(ci: CanvasItem, key: String, id: String, size: Vector2, col: Color, k: float, frac: Vector2) -> void:
	_baking[key] = []
	if _holder == null or not is_instance_valid(_holder):
		_holder = Node.new()
		_holder.name = "IconCache" # i18n: non
		ci.get_tree().root.add_child.call_deferred(_holder)
	var px := Vector2i((size * k + Vector2(MARGIN, MARGIN) * 2.0 + Vector2(2.0, 2.0) + size * k * 0.1).ceil())
	var vp := _viewport(px)
	var painter := Painter.new()
	painter.id = id
	painter.col = col
	painter.rect = Rect2((Vector2(MARGIN, MARGIN) + frac) / k, size)
	painter.scale = Vector2(k, k)
	vp.add_child(painter)
	var vp2 := _viewport(px)
	var down := TextureRect.new()
	down.texture = vp.get_texture()
	down.size = Vector2(px)
	down.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = UNPREMUL
	down.material = mat
	vp2.add_child(down)
	_run(key, vp, vp2)


static func _run(key: String, vp: SubViewport, vp2: SubViewport) -> void:
	await Engine.get_main_loop().process_frame
	if _holder == null or not is_instance_valid(_holder):
		vp.free()
		vp2.free()
		_baking.erase(key)
		return
	_holder.add_child(vp)
	_holder.add_child(vp2)
	# Godot 4.7 : un rendu demandé dans l'image où les nœuds changent montre leur état d'avant
	# (docs/performances.md) ; le rendu est demandé à l'image suivante.
	await Engine.get_main_loop().process_frame
	if not is_instance_valid(vp) or not is_instance_valid(vp2):
		_baking.erase(key)
		return
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	vp2.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp2):
		_baking.erase(key)
		return
	# La première passe n'est plus utile : vp2 garde le médaillon sur la carte graphique.
	var down := vp2.get_child(0) as TextureRect
	down.texture = null
	vp.queue_free()
	var e := Entry.new()
	e.vp = vp2
	e.tex = vp2.get_texture()
	_ready[key] = e
	baked += 1
	_touch(key)
	for w in _baking.get(key, []):
		var ci = w.get_ref()
		if ci != null:
			ci.queue_redraw()
	_baking.erase(key)
	while _order.size() > KEEP:
		var old: String = _order.pop_front()
		var oe: Entry = _ready.get(old)
		_ready.erase(old)
		if oe != null and is_instance_valid(oe.vp):
			oe.vp.queue_free()


static func _touch(key: String) -> void:
	var i := _order.find(key)
	if i >= 0:
		_order.remove_at(i)
	_order.append(key)


static func _viewport(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return vp


## Vide le cache (changement de taille de fenêtre : les clés changent d'elles-mêmes ; tests).
static func clear() -> void:
	for e in _ready.values():
		if is_instance_valid(e.vp):
			e.vp.queue_free()
	_ready.clear()
	_order.clear()


class Painter extends Node2D:
	var id := ""
	var col := Color(0, 0, 0, 0)
	var rect := Rect2()

	func _draw() -> void:
		Art.icon_badge(self, id, rect, col)
