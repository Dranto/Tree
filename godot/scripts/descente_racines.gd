## Racines de cendre (worldbuilding W1, 5/12) : un gardien de région vaincu dont la vraie forme attend encore sous terre laisse une fine racine de cendre qui part de son arène guérie et s'enfonce vers la Graine.
##
## Le mal n'est pas mort avec le gardien : il a fui sous la terre, vers la Graine où le puits s'ouvrira.
## La racine se lit sans un mot : grise, fendue de braise, elle affleure par tronçons, plonge sous le sol
## (petits bourrelets de terre) puis ressort, de plus en plus fine vers la Graine, où elle disparaît.
## Une vraie forme vaincue : sa racine s'efface (descente_traces.gd › stage « apres »).
## Dessin au sol seulement, sous les acteurs, comme la veine de sève (sap_vein.gd). Un nœud par tronçon
## qui affleure (seuls ceux à l'écran se dessinent), refaits quand un état change.
extends Node2D

const Traces = preload("res://scripts/world_art/descente_traces.gd")
const Regions = preload("res://scripts/regions.gd")

## Départ (px depuis le centre de l'arène, vers la Graine) et arrivée (px depuis la Graine).
const FROM_ARENA := 190.0
const TO_SEED := 340.0
## Pas du tracé et ampleur des méandres (px du monde).
const STEP := 18.0
const WANDER := 70.0
## Épaisseur au départ et à l'arrivée.
const WIDTH_FROM := 7.0
const WIDTH_TO := 2.4
## Lecture des drapeaux (s) : deux fois par seconde suffit.
const CHECK := 0.5

var main
## État par région au dernier tracé ("" ou "avant").
var shown: Dictionary = {}
var _check := 0.0


func _ready() -> void:
	z_index = 0
	refresh()


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK
	refresh()


## Régions dont la racine est visible maintenant.
func wanted() -> Dictionary:
	var out := {}
	if main == null:
		return out
	for reg in Traces.pairs():
		if Traces.stage(reg) == "avant" and main.arenas.has(reg):
			out[reg] = "avant"
	return out


## Refait les tronçons si l'état d'une région a changé.
func refresh() -> void:
	var w := wanted()
	if w == shown:
		return
	shown = w
	for c in get_children():
		c.queue_free()
	for reg in shown:
		var pts := path_of(reg)
		_build(reg, pts)


## Tracé de la racine d'une région : de l'arène guérie vers la Graine, en méandres reproductibles, qui
## contourne les lieux (Cœur, sanctuaires, pierres de rejeu, stèles). Chaque point : [position,
## épaisseur, affleure (bool)].
func path_of(reg: String) -> Array:
	var a = main.arenas[reg]
	var avoid: Array = []
	if a.get("heart") != null:
		avoid.append([a.heart.center, AVOID_HEART])
	for s in main.sanctuaries:
		avoid.append([s.position, AVOID_PLACE])
	for s in main.get("replay_stones") if main.get("replay_stones") != null else []:
		avoid.append([s.position, AVOID_STONE])
	for s in main.steles:
		avoid.append([s.position, AVOID_STONE])
	return trace(reg, a.center, avoid)


## Rayons d'écart autour des lieux (px du monde).
const AVOID_HEART := 250.0
const AVOID_PLACE := 150.0
const AVOID_STONE := 70.0


static func trace(reg: String, arena_center: Vector2, avoid := []) -> Array:
	var dir := (Vector2.ZERO - arena_center).normalized()
	var from := arena_center + dir * FROM_ARENA
	var to := -dir * TO_SEED
	var length := from.distance_to(to)
	var side := dir.orthogonal()
	var seed := float(hash(reg) % 1000) * 0.01
	var n := maxi(2, int(length / STEP))
	var out: Array = []
	# Plongées : la racine passe sous terre sur ~60 px tous les ~300 px, puis de plus en plus souvent
	# vers la Graine, et finit sous terre.
	var dive_period := 300.0
	var push := 0.0
	for i in n + 1:
		var u := float(i) / n
		var d := u * length
		var taper := smoothstep(0.0, 0.08, u) * smoothstep(1.0, 0.85, u)
		var wob := (sin(d * 0.004 + seed) * 0.6 + sin(d * 0.011 + seed * 2.3) * 0.3 + sin(d * 0.027 + seed * 0.7) * 0.1)
		# Petites torsions : la racine ne file jamais droit.
		var kink := sin(d * 0.07 + seed * 5.0) * 4.5 + sin(d * 0.19 + seed) * 2.0
		var p := from.lerp(to, u) + side * (wob * WANDER * taper + kink)
		# Contourne les lieux : l'écart suit doucement (push), pour une courbe sans cassure.
		var want := 0.0
		for av in avoid:
			var c: Vector2 = av[0]
			var rr: float = av[1]
			var q := p + side * push
			var dd := q.distance_to(c)
			if dd < rr * 1.6:
				var s := 1.0 if (q - c).dot(side) >= 0.0 else -1.0
				want += s * (rr * 1.6 - dd)
		push = lerpf(push, want, 0.35)
		p += side * push
		# Épaisseur : plus fine vers la Graine, des nœuds (bourrelets) de loin en loin.
		var w := lerpf(WIDTH_FROM, WIDTH_TO, pow(u, 0.8))
		w *= 0.82 + 0.3 * (0.5 + 0.5 * sin(d * 0.05 + seed * 3.0))
		var knot := fposmod(d + seed * 31.0, 140.0)
		if knot < 14.0:
			w *= 1.0 + 0.45 * sin(PI * knot / 14.0)
		var period := lerpf(dive_period, dive_period * 0.5, u)
		var phase := fposmod(d + seed * 97.0, period)
		var out_of_ground := phase > 55.0 + 40.0 * u and u < 0.97
		out.append([p, w, out_of_ground])
	return out


## Un nœud par tronçon qui affleure (entre deux plongées, quelques centaines de px) : seuls ceux à
## l'écran se dessinent.
func _build(reg: String, pts: Array) -> void:
	var run: Array = []
	var first := true
	for i in pts.size():
		var up: bool = pts[i][2]
		if up:
			run.append(pts[i])
		if (not up or i == pts.size() - 1) and not run.is_empty():
			if run.size() >= 2:
				var c := Chunk.new()
				c.pts = run
				c.region = reg
				c.first = first
				c.painter = get_script()
				add_child(c)
				first = false
			run = []


class Chunk extends Node2D:
	var pts: Array = []
	var region := ""
	var first := false
	var painter: GDScript

	func _draw() -> void:
		painter.draw_root(self, pts, region, first)


## Dessine un tronçon qui affleure : l'ombre, l'encre, le corps de cendre, le reflet, les fentes de
## braise, des radicelles noires sur les flancs ; un bourrelet de terre à chaque bout (elle sort de terre,
## elle y rentre).
static func draw_root(ci: CanvasItem, pts: Array, region: String, first: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([region, int((pts[0][0] as Vector2).x), int((pts[0][0] as Vector2).y)])
	var run := PackedVector2Array()
	var widths: Array = []
	for q in pts:
		run.append(q[0])
		widths.append(q[1])
	var soil := Color("5b4a3a")
	if first:
		# Le départ, au bord de l'arène : la racine sort d'une tache de terre brûlée.
		ci.draw_circle(run[0], 14.0, Color(Traces.ash_dark(), 0.3))
	_stroke(ci, run, widths, Traces.ash(), Traces.ash_dark(), Art.bc("braise"), r)
	_mound(ci, run[0], widths[0], soil)
	_mound(ci, run[run.size() - 1], widths[widths.size() - 1], soil)


static func _stroke(ci: CanvasItem, run: PackedVector2Array, widths: Array, body: Color, dark: Color, ember: Color, r: RandomNumberGenerator) -> void:
	var n := run.size()
	# Les bouts s'affinent : la racine sort de terre, elle y rentre.
	var w := PackedFloat32Array()
	for i in n:
		var e := minf(1.0, minf(float(i), float(n - 1 - i)) / 2.0)
		w.append(float(widths[i]) * lerpf(0.45, 1.0, e))
	# Ombre portée, encre, corps, reflet : segment par segment (l'épaisseur suit), des disques aux
	# jointures pour des coudes ronds.
	for i in n - 1:
		ci.draw_line(run[i] + Vector2(1.5, 2.0), run[i + 1] + Vector2(1.5, 2.0), Color(0, 0, 0, 0.18), w[i] + 2.5, true)
	for i in n:
		ci.draw_circle(run[i], w[i] * 0.5 + 1.2, Color(dark, 0.95))
	for i in n - 1:
		ci.draw_line(run[i], run[i + 1], Color(dark, 0.95), w[i] + 2.4, true)
	for i in n:
		ci.draw_circle(run[i], w[i] * 0.5, body)
	for i in n - 1:
		ci.draw_line(run[i], run[i + 1], body, w[i], true)
	# Reflet : la lumière vient d'en haut à gauche ; un fil de cendre claire sur le dos, interrompu.
	var light := body.lightened(0.45)
	for i in n - 1:
		if w[i] > 3.0 and (i % 5) != 4:
			var off := Vector2(-0.3, -0.3) * w[i]
			ci.draw_line(run[i] + off, run[i + 1] + off, Color(light, 0.55), maxf(1.0, w[i] * 0.22), true)
	# Écorce : de petites stries sombres en travers.
	for i in range(1, n - 1, 2):
		var d := (run[i + 1] - run[i - 1]).normalized()
		var o := d.orthogonal() * w[i] * 0.42
		ci.draw_line(run[i] - o + d * 1.5, run[i] + o * 0.3, Color(dark, 0.6), 1.0, true)
	# Fentes de braise : la Flétrissure couve dedans.
	for i in range(1, n - 1, 3):
		if w[i] < 3.2:
			continue
		var d := (run[i + 1] - run[i - 1]).normalized()
		var c := run[i] + d.orthogonal() * r.randf_range(-0.15, 0.15) * w[i]
		var len := w[i] * r.randf_range(0.5, 0.9)
		ci.draw_line(c - d * len, c + d * len, Color(ember, 0.35), maxf(2.0, w[i] * 0.45), true)
		ci.draw_line(c - d * len * 0.8, c + d * len * 0.8, Color(ember, 0.9), maxf(1.0, w[i] * 0.18), true)
	# Radicelles : des filaments sombres qui s'accrochent au sol de chaque côté.
	for i in range(2, n - 1, 3):
		var d := (run[i + 1] - run[i - 1]).normalized()
		var side := 1.0 if r.randf() < 0.5 else -1.0
		var base := run[i] + d.orthogonal() * side * w[i] * 0.4
		var tip := base + (d.orthogonal() * side * 0.8 + d * r.randf_range(-0.4, 0.6)).normalized() * r.randf_range(9.0, 20.0)
		var mid := base.lerp(tip, 0.5) + d * r.randf_range(-3.0, 3.0)
		ci.draw_polyline(PackedVector2Array([base, mid, tip]), Color(dark, 0.85), maxf(1.0, w[i] * 0.28), true)
		if r.randf() < 0.5:
			var t2 := mid + (tip - base).rotated(side * 0.7).normalized() * r.randf_range(4.0, 8.0)
			ci.draw_line(mid, t2, Color(dark, 0.7), 1.0, true)


## Petit bourrelet de terre là où la racine plonge ou ressort : une fente sombre, des mottes autour.
static func _mound(ci: CanvasItem, p: Vector2, w: float, soil: Color) -> void:
	var rr := w * 0.9 + 3.0
	ci.draw_set_transform(p, 0.0, Vector2(1.0, 0.6))
	ci.draw_circle(Vector2.ZERO, rr + 2.0, Color(soil.darkened(0.45), 0.6))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	for k in 5:
		var a := PI * (0.9 + 0.3 * k)
		var q := p + Vector2(cos(a) * (rr + 2.5), sin(a) * (rr + 2.5) * 0.6)
		ci.draw_circle(q, 1.8, Color(soil.darkened(0.2), 0.9))
		ci.draw_circle(q + Vector2(-0.4, -0.5), 1.0, Color(soil.lightened(0.2), 0.9))
