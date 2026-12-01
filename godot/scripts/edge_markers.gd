## Repères au bord de l'écran (vague A de l'étude graphique, 1/12) : la caméra rapprochée
## (moments.gd › cadrage) montre moins de terrain ; un Flétri qui frappe de loin (tout comportement
## autre que la simple poursuite), une élite ou un gros Flétri hors de l'écran mais à portée est signalé
## par une petite pointe d'encre couleur danger, posée au bord de l'écran dans sa direction.
## Réglages : data/feel.json › cadrage › repere_portee (px du monde) et repere_max (nombre).
extends Control

const Art = preload("res://scripts/art.gd")

var main
## Repères de la dernière image : [position écran, direction, force 0..1] (tests).
var shown: Array = []
var _was := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	shown.clear()
	if main == null or main.get("player") == null or not is_instance_valid(main.player):
		_clear()
		return
	var vp := get_viewport()
	var xf: Transform2D = vp.get_canvas_transform()
	var view: Rect2 = xf.affine_inverse() * vp.get_visible_rect()
	var reach: float = main.moments.feel("cadrage", "repere_portee", 760.0)
	var cap := int(main.moments.feel("cadrage", "repere_max", 6.0))
	var p: Vector2 = main.player.position
	var picked: Array = []
	for e in main.enemies_near(p, reach, false):
		if view.grow(-8.0).has_point(e.position):
			continue
		if e.get("elite") != true and str(e.get("behavior")) == "chase" and float(e.get("radius")) < 30.0:
			continue
		picked.append(e)
	if picked.is_empty():
		_clear()
		return
	picked.sort_custom(func(a, b): return a.position.distance_squared_to(p) < b.position.distance_squared_to(p))
	var size := vp.get_visible_rect().size
	var inner := Rect2(Vector2.ZERO, size).grow(-26.0)
	var centre: Vector2 = xf * p
	for e in picked.slice(0, cap):
		var s: Vector2 = xf * e.position
		var dir := (s - centre).normalized()
		# Point du bord de l'écran sur la droite héros → Flétri.
		var k := INF
		if dir.x > 0.001:
			k = minf(k, (inner.end.x - centre.x) / dir.x)
		elif dir.x < -0.001:
			k = minf(k, (inner.position.x - centre.x) / dir.x)
		if dir.y > 0.001:
			k = minf(k, (inner.end.y - centre.y) / dir.y)
		elif dir.y < -0.001:
			k = minf(k, (inner.position.y - centre.y) / dir.y)
		if k == INF:
			continue
		var force := clampf(1.0 - (e.position.distance_to(p) - view.size.y * 0.5) / reach, 0.35, 1.0)
		shown.append([centre + dir * k, dir, force, e.get("elite") == true])
	_was = true
	queue_redraw()


func _clear() -> void:
	if _was:
		_was = false
		queue_redraw()


func _draw() -> void:
	var ink := Art.c("contour")
	for m in shown:
		var at: Vector2 = m[0]
		var dir: Vector2 = m[1]
		var a: float = m[2]
		var col: Color = Art.c("elite") if m[3] else Art.c("danger")
		var n := dir.orthogonal()
		var tip := at + dir * 9.0
		var pts := PackedVector2Array([tip, at - dir * 7.0 + n * 8.0, at - dir * 3.0, at - dir * 7.0 - n * 8.0])
		draw_colored_polygon(pts, Color(col, 0.85 * a))
		pts.append(tip)
		draw_polyline(pts, Color(ink, 0.9 * a), 1.5, true)
