## Outils de dessin « organiques » de l'Esprit masqué (direction B « Galet de mousse », 30/11) : courbes
## lissées, contour irrégulier mais stable, encre à pression (épaisse côté ombre, fine côté lumière, jamais
## rompue), modelé en croissant, liseré de lumière, hachures à la plume, fentes à arêtes vives.
## Tout est déterministe (aucun hasard) : la même pose donne toujours le même dessin (cuisson, tests visuels).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")

## Encre minimale côté lumière (part de l'épaisseur) et force du liseré de lumière (0 : aucun).
static var mink := 0.7
static var rim := 1.0

static func h1(i: float, s: float) -> float:
	return fposmod(sin(i * 12.9898 + s * 78.233) * 43758.5453, 1.0)


## Catmull-Rom fermée : chaque segment devient n points (coins arrondis, pas de polygone visible).
static func smooth(pts: PackedVector2Array, n := 4, closed := true) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := pts.size()
	var last := m if closed else m - 1
	for i in last:
		var p0 := pts[(i - 1 + m) % m] if closed or i > 0 else pts[0]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % m]
		var p3 := pts[(i + 2) % m] if closed or i + 2 < m else pts[m - 1]
		for j in n:
			var t := j / float(n)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed:
		out.append(pts[m - 1])
	return out


## Légère irrégularité stable le long du contour (pas deux bords pareils).
static func wobble(pts: PackedVector2Array, amp: float, seed: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := pts.size()
	for i in m:
		var d := (pts[(i + 1) % m] - pts[(i - 1 + m) % m]).normalized().orthogonal()
		var n := sin(i * 0.37 + seed) * 0.6 + sin(i * 0.91 + seed * 2.3) * 0.4
		out.append(pts[i] + d * n * amp)
	return out


## Encre vivante : trait plus épais côté ombre, plus fin (presque rompu) côté lumière, pression variable.
static func ink_live(ci: CanvasItem, w: PackedVector2Array, iw: float, seed: float) -> void:
	var m := w.size()
	if m < 3:
		return
	# Sens du contour : on veut la normale vers l'extérieur.
	var area := 0.0
	for i in m:
		area += w[i].cross(w[(i + 1) % m])
	var sg := 1.0 if area > 0.0 else -1.0
	var outer := PackedVector2Array()
	for i in m:
		var d := (w[(i + 1) % m] - w[(i - 1 + m) % m]).normalized()
		var nrm := -d.orthogonal() * sg
		var shadow := clampf(0.5 - 0.5 * nrm.dot(Ink.LIGHT), 0.0, 1.0)
		var pr := 0.75 + 0.25 * sin(i * 0.23 + seed) + 0.15 * sin(i * 0.71 + seed * 3.0)
		var k := iw * Ink.INK * (mink + (1.5 - mink) * shadow) * pr
		outer.append(w[i] + nrm * k)
	Ink._poly(ci, outer, Ink.encre())


## Modelé doux : ombre, demi-teinte, lumière en croissant (terminateur courbe), petit reflet ovale.
static func fill_soft(ci: CanvasItem, w: PackedVector2Array, pal: Dictionary, lit := 1.0, shine := 1.0) -> void:
	Ink._poly(ci, w, Ink.shade(pal["ombre"]))
	if Ink.mono:
		return
	var r := Rect2(w[0], Vector2.ZERO)
	for q in w:
		r = r.expand(q)
	var c := r.get_center()
	var s := maxf(r.size.x, r.size.y)
	var mid: Color = pal["ombre"].lerp(pal["clair"], 0.5)
	if lit > 0.0:
		var e1 := Ink.oval(c + Ink.LIGHT * s * 0.1 * lit, r.size.x * 0.7, r.size.y * 0.66, 40)
		for poly in Geometry2D.intersect_polygons(w, e1):
			Ink._poly(ci, poly, Ink.shade(mid))
		var e2 := Ink.oval(c + Ink.LIGHT * s * 0.3 * lit, r.size.x * 0.62, r.size.y * 0.6, 40)
		for poly in Geometry2D.intersect_polygons(w, e2):
			Ink._poly(ci, poly, Ink.shade(pal["clair"]))
	if shine > 0.0 and pal.has("reflet"):
		var e3 := Ink.oval(c + Ink.LIGHT * s * 0.3, r.size.x * 0.12, r.size.y * 0.07, 18, -0.6)
		for poly in Geometry2D.intersect_polygons(w, e3):
			Ink._poly(ci, poly, Color(Ink.shade(pal["reflet"]), 0.45 * shine))


## Hachures à la plume côté ombre (quelques traits courts, effilés, qui suivent la forme).
static func hatch(ci: CanvasItem, w: PackedVector2Array, col: Color, n: int, len: float, seed: float, u: float) -> void:
	if Ink.mono or n <= 0:
		return
	var m := w.size()
	var area := 0.0
	for i in m:
		area += w[i].cross(w[(i + 1) % m])
	var sg := 1.0 if area > 0.0 else -1.0
	var cand: Array = []
	for i in m:
		var d := (w[(i + 1) % m] - w[(i - 1 + m) % m]).normalized()
		var nrm := -d.orthogonal() * sg
		if nrm.dot(Ink.LIGHT) < -0.45:
			cand.append([i, nrm, d])
	if cand.is_empty():
		return
	for j in n:
		var pick: Array = cand[int(h1(j, seed) * cand.size()) % cand.size()]
		var q: Vector2 = w[pick[0]]
		var nrm: Vector2 = pick[1]
		var l := len * u * (0.6 + 0.6 * h1(j + 7, seed))
		var a := q - nrm * 1.5 * u
		var b := a - nrm * l + (pick[2] as Vector2) * l * 0.35
		var pts := PackedVector2Array([a, a.lerp(b, 0.5) - nrm * 0.6 * u, b])
		Ink.brush(ci, Transform2D.IDENTITY, pts, 1.1 * u, Color(col, 0.55), 0.6, 0.0)


## La pièce « organique » : lissée, encre vivante, modelé doux, hachures.
static func opart(ci: CanvasItem, xf: Transform2D, pts: PackedVector2Array, pal: Dictionary, ink: float, seed: float, hat := 0, wob := 0.35, sm := 3) -> void:
	var loc := smooth(pts, sm) if sm > 1 else pts
	if wob > 0.0:
		loc = wobble(loc, wob, seed)
	var w := xf * loc
	var k := xf.get_scale().abs().x
	if ink > 0.0:
		ink_live(ci, w, ink * k, seed)
	fill_soft(ci, w, pal)
	if rim > 0.0 and hat > 0 and not Ink.mono and pal.has("reflet"):
		rim_light(ci, w, pal["reflet"], k)
	if hat > 0:
		hatch(ci, w, Ink.shade(pal["ombre"]).darkened(0.45), hat, 5.0, seed, k)



## Équivalent organique de Ink.part (même signature) : contour à pression, modelé doux, lissage des
## formes courbes seulement (une épine ou un éclat gardent leurs pointes). Graine tirée de la forme.
static func part(ci: CanvasItem, xf: Transform2D, pts: PackedVector2Array, pal: Dictionary, ink := 2.2, lit := 1.0, shine := 1.0) -> void:
	if pts.size() < 9:
		# Petites pièces anguleuses (épines, éclats) : le contour décalé classique tient mieux les pointes.
		Ink.part(ci, xf, pts, pal, ink, lit, shine)
		return
	var seed := pts[0].x * 0.37 + pts[pts.size() / 2].y * 0.61
	var w := xf * smooth(pts, 2)
	var k := xf.get_scale().abs().x
	if ink > 0.0:
		ink_live(ci, w, ink * k, seed)
	fill_soft(ci, w, pal, lit, shine)


## Liseré de lumière : un fil clair, effilé, le long des bords tournés vers la lumière.
static func rim_light(ci: CanvasItem, w: PackedVector2Array, col: Color, k: float) -> void:
	var m := w.size()
	var area := 0.0
	for i in m:
		area += w[i].cross(w[(i + 1) % m])
	var sg := 1.0 if area > 0.0 else -1.0
	var run := PackedVector2Array()
	for i in m + 1:
		var q := w[i % m]
		var d := (w[(i + 1) % m] - w[(i - 1 + m) % m]).normalized()
		var nrm := -d.orthogonal() * sg
		if nrm.dot(Ink.LIGHT) > 0.35:
			run.append(q - nrm * 1.6 * k)
		else:
			if run.size() >= 3:
				Ink.brush(ci, Transform2D.IDENTITY, run, 1.3 * k * rim, Color(Ink.shade(col), 0.55), 0.0, 0.0)
			run = PackedVector2Array()
	if run.size() >= 3:
		Ink.brush(ci, Transform2D.IDENTITY, run, 1.3 * k * rim, Color(Ink.shade(col), 0.55), 0.0, 0.0)


## Branche de bois vivante : tige courbe effilée, rameaux de longueurs inégales, bourgeons.
static func branch(ci: CanvasItem, xf: Transform2D, b: Vector2, a0: float, l: float, bend: float, wd: float, seed: float, far: bool, tipf: Callable, buds := 0.0) -> void:
	var wood := Color("8a6a4a").darkened(0.28 if far else 0.0)
	var pts := PackedVector2Array()
	for i in 7:
		var k := i / 6.0
		var a := a0 + bend * k * k
		pts.append(b + Vector2.from_angle(a0) * l * k + Vector2.from_angle(a).orthogonal() * bend * l * 0.25 * k * k)
	Ink.brush(ci, xf, pts, wd + 2.2, Ink.encre(), 1.0, 0.05)
	Ink.brush(ci, xf, pts, wd, wood, 1.0, 0.05)
	Ink.brush(ci, xf, PackedVector2Array([pts[0], pts[2], pts[4]]), wd * 0.3, wood.lightened(0.25), 0.5, 0.0)
	var nt := 1 + int(l > 14.0) + int(l > 22.0)
	for j in nt:
		var at := 0.35 + 0.22 * j + 0.08 * h1(j, seed)
		var ib := clampi(roundi(at * 6.0), 1, 5)
		var q := pts[ib]
		var side := 1.0 if (j % 2 == 0) else -1.0
		var ta := a0 + bend * at * at + side * (0.75 + 0.3 * h1(j + 3, seed))
		var tl := l * (0.22 + 0.2 * h1(j + 5, seed))
		var tw := PackedVector2Array([q, q + Vector2.from_angle(ta) * tl * 0.55, q + Vector2.from_angle(ta - side * 0.35) * tl])
		Ink.brush(ci, xf, tw, wd * 0.7 + 1.6, Ink.encre(), 1.0, 0.05)
		Ink.brush(ci, xf, tw, wd * 0.7, wood, 1.0, 0.05)
		tipf.call(tw[2], ta - side * 0.35, j)
	tipf.call(pts[6], a0 + bend, 9)
	if buds > 0.0 and not Ink.mono:
		for j in 3:
			var q := pts[1 + j * 2]
			Ink.part(ci, xf, Ink.leaf(q, a0 + (1.3 if j % 2 == 0 else -1.3), 3.5 + 4.0 * buds * (0.6 + 0.4 * h1(j, seed + 1.0)), 2.4, 0.08), {"clair": Color("7da653"), "ombre": Color("4c6a34")}, 0.6, 1.0, 0.0)


## Fente à arêtes vives (pas de lissage) : demi-largeur hw au départ, effilée jusqu'à la pointe.
static func jag(ci: CanvasItem, xf: Transform2D, pts: PackedVector2Array, hw: float, col: Color) -> void:
	if Ink.mono or pts.size() < 2:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var v := i / float(n - 1)
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal()
		var wv := hw * (1.0 - 0.85 * v) * (1.25 if i % 2 == 1 else 0.85)
		left.append(pts[i] + d * wv)
		right.append(pts[i] - d * wv)
	right.reverse()
	left.append_array(right)
	Ink._poly(ci, xf * left, Ink.shade(col) if col != Ink.encre() else col)
