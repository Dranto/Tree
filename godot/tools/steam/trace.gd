## Film « tracé » de la vitrine (chantier P7) : un gardien de la descente se dessine trait après trait
## (Ink.trace), puis la pose finie s'anime (repos, geste, phase 5). Images PNG 2560 x 1440 ; le montage
## en vidéo est fait par tools/trace-film.sh. Rien ici ne touche au jeu : hors de ce film, Ink.trace
## reste à -1 et le dessin est le même.
extends Node2D

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

## id : étage (couleurs du sol). Les six vraies formes, puis la Racine de la Flétrissure.
const GARDIENS := {"mycelium": 1, "nymphe": 1, "rhizome": 2, "harfang_terre": 2, "buveur": 3, "socle": 3,
	"racine_fletrissure": 4}
const FPS := 30
## Durées en images : sol seul, tracé, pose tenue, puis chaque pose animée.
const LEAD := 18
const TRACE := 300
const HOLD := 20
const ANIM := [75, 60, 90]
## Fondu d'une pose à la suivante (images).
const FADE := 10
## Un trait se pose en TRAIT_FRAMES images (plusieurs traits s'écrivent à la fois).
const TRAIT_FRAMES := 9.0
## Temps de la pose figée pendant le tracé (celui de la planche D, repos).
const T0 := 0.6
## Part de l'image occupée par le gardien (toutes poses confondues).
const FILL := 0.88


## Une pose du gardien (Ink.trace : traits posés, -1 : tout).
class Layer:
	extends Node2D
	var art
	var feet := Vector2.ZERO
	var h := 100.0
	var t := T0
	var pose := 0
	var traced := -1.0

	func _draw() -> void:
		Ink.trace = traced
		Ink.traced = 0
		Ink.traced_rect = Rect2()
		art.draw(self, feet, h, {"t": t, "pose": pose})
		Ink.trace = -1.0


class Ground:
	extends Node2D
	var etage := 1
	var size := Vector2.ZERO

	## Sol de l'étage, comme la planche D : fond, taches, grains (graine fixe).
	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, D.c(etage, "sol"))
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var n := int(rect.get_area() / 5200.0)
		for i in n:
			var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
			var rr := rng.randf_range(16.0, 60.0)
			draw_colored_polygon(Art.ellipse(p, rr * 1.6, rr * 0.6, 20), Color(D.c(etage, "tache"), 0.5))
		for i in n / 2:
			var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
			draw_circle(p, rng.randf_range(1.2, 3.0), Color(D.c(etage, "sol_clair").lightened(0.2), 0.5))


var out_dir := ""
var size := Vector2(2560, 1440)
var frame := 0


## Filme les gardiens ids (tous si vide) dans out_dir/<id>/NNNN.png.
func run(ids: Array, out: String) -> void:
	out_dir = out
	var root := get_tree().root
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await _frames(2)
	size = Vector2(get_viewport().get_visible_rect().size)
	for id in (ids if not ids.is_empty() else GARDIENS.keys()):
		if not GARDIENS.has(id):
			printerr("TRACE gardien inconnu : ", id)
			continue
		await _film(id)


func _film(id: String) -> void:
	var art = load("res://scripts/creature_art/descente/_%s.gd" % id)
	var dir := out_dir.path_join(id)
	DirAccess.make_dir_recursive_absolute(dir)
	frame = 0
	var ground := Ground.new()
	ground.etage = GARDIENS[id]
	ground.size = size
	add_child(ground)
	# Mesure : traits et cadre de chaque pose, à la hauteur du jeu, hors de l'image.
	var probe := _layer(art, Vector2.ZERO, art.HEIGHT)
	probe.position = Vector2(-1.0e5, 0)
	probe.traced = 1.0e9
	var box := Rect2()
	var strokes := 0
	for pose in 3:
		probe.pose = pose
		probe.queue_redraw()
		await _frames(1)
		box = Ink.traced_rect if pose == 0 else box.merge(Ink.traced_rect)
		if pose == 0:
			strokes = Ink.traced
	probe.queue_free()
	var k := minf(size.x * FILL / box.size.x, size.y * FILL / box.size.y)
	var feet := size * 0.5 - box.get_center() * k
	var h: float = art.HEIGHT * k
	print("TRACE ", id, " : ", strokes, " traits")
	# Tracé.
	var a := _layer(art, feet, h)
	var span := maxf(1.0, TRAIT_FRAMES * strokes / TRACE)
	a.traced = 0.0
	for i in LEAD:
		await _shot(dir)
	for i in TRACE:
		var u := float(i + 1) / TRACE
		# Départ et fin posés, milieu plus vif.
		u = u - sin(TAU * u) / TAU * 0.7
		a.traced = u * (strokes + span)
		Ink.trace_span = span
		a.queue_redraw()
		await _shot(dir)
	a.traced = -1.0
	Ink.trace_span = 1.0
	a.queue_redraw()
	for i in HOLD:
		await _shot(dir)
	# La pose s'anime : repos, geste, phase 5 (fondu d'une pose à l'autre).
	var cur := a
	for pose in 3:
		var nxt := cur
		if pose > 0:
			nxt = _layer(art, feet, h)
			nxt.pose = pose
			nxt.t = cur.t
			nxt.modulate.a = 0.0
		for i in ANIM[pose]:
			var dt := 1.0 / FPS
			cur.t += dt
			if nxt != cur:
				nxt.t += dt
				var f := clampf(float(i + 1) / FADE, 0.0, 1.0)
				nxt.modulate.a = f
				cur.modulate.a = 1.0 - f
				nxt.queue_redraw()
				if f >= 1.0 and is_instance_valid(cur):
					cur.queue_free()
					cur = nxt
			cur.queue_redraw()
			await _shot(dir)
	for c in get_children():
		c.queue_free()
	await _frames(1)
	print("TRACE ", id, " fini : ", frame, " images")


func _layer(art, feet: Vector2, h: float) -> Layer:
	var l := Layer.new()
	l.art = art
	l.feet = feet
	l.h = h
	add_child(l)
	return l


func _shot(dir: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("%04d.png" % frame))
	frame += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
