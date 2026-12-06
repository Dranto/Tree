## La Racine de la Flétrissure (le fond de la descente, planche D du jalon 15, refaite le 6/12) : la racine
## pivot de la Flétrissure, qui descend du plafond de la grotte et plonge dans le sol. Trois racines de bois
## brûlé tressées en une tour, écorce en écailles calcinées fendues de braise, pierres prises dans la tresse,
## radicelles qui pendent, nœuds du bois qui s'ouvrent en yeux ; au renflement, un œil-cœur cerclé des
## cernes de l'arbre. À sa base, des contreforts soulèvent les dalles du sol ; au plafond, la tresse se
## déploie en couronne. Six bras-racines noueux sortent de la tresse, et chacun prend vers le bout la matière
## de sa vraie forme : fils du Mycélium, verre de la Nymphe, ronce du Rhizome, plumes brûlées du Harfang
## terré, eau pompée du Buveur, pierre du Socle.
## Repos : bras enroulés autour du pivot, yeux clos ; geste : bras déployés, chacun à son geste, deux nœuds
## ouverts ; phase 5 : le pivot s'ouvre sur le cœur, tous les yeux ouverts, tous les bras levés.
## Pose (o) : t, pose (0 repos, 1 geste, 2 phase 5), flip. Le jeu cuit les morceaux à part
## (boss_art/racine_fletrissure.gd) : sol, pivot, chaque bras, et le vivant (cendre, braises) en direct.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const Rhizome = preload("res://scripts/creature_art/descente/_rhizome.gd")
const Nymphe = preload("res://scripts/creature_art/descente/_nymphe.gd")
const Harfang = preload("res://scripts/creature_art/descente/_harfang_terre.gd")

const HEIGHT := 165.0
const ARMS := ["fils", "verre", "ronce", "plume", "eau", "pierre"]
## Haut et pointe du pivot (repère de la planche).
const TOP := -300.0
const BOTTOM := 6.0
## Épaules des six bras : 0-1 derrière le pivot, 2-5 devant.
const SHOULDERS := [Vector2(-40, -162), Vector2(42, -156), Vector2(-54, -116), Vector2(56, -110), Vector2(-48, -72), Vector2(50, -66)]
## Bouts des bras déployés (geste) et levés (phase 5), par rangée [gauche, droite].
const REACH := [[Vector2(-150, -204), Vector2(150, -196)], [Vector2(-172, -130), Vector2(180, -100)], [Vector2(-150, -36), Vector2(154, -24)]]
const HIGH := [[Vector2(-128, -228), Vector2(124, -238)], [Vector2(-166, -186), Vector2(180, -144)], [Vector2(-164, -110), Vector2(164, -102)]]
## Œil-cœur, au renflement.
const EYE := Vector2(2, -104)
## Nœuds du bois qui s'ouvrent en yeux : position, rayon ; les deux premiers s'ouvrent dès le geste.
const KNOTS := [[Vector2(-20, -196), 5.0], [Vector2(26, -52), 5.5], [Vector2(30, -214), 4.0], [Vector2(-30, -142), 4.5], [Vector2(-22, -36), 4.0], [Vector2(34, -150), 4.0]]
## Pierres prises dans la tresse.
const STONES := [[Vector2(-34, -228), 9.0], [Vector2(36, -128), 8.0], [Vector2(-40, -88), 7.0], [Vector2(18, -30), 6.0]]


## Bois brûlé de la tresse, et ses tons plus sombres (brins de derrière) et de pierre.
static func wood() -> Dictionary:
	var b := D.pal(4, "bois")
	return {"clair": b["clair"].lightened(0.12), "ombre": b["ombre"], "reflet": b["reflet"].lightened(0.1)}


static func wood_dark() -> Dictionary:
	var b := wood()
	return {"clair": b["ombre"].lerp(b["clair"], 0.35), "ombre": b["ombre"].darkened(0.35), "reflet": b["clair"]}


static func stone() -> Dictionary:
	return {"clair": Color("6b6460"), "ombre": Color("332d2c"), "reflet": Color("b8afa8")}


static func earth() -> Dictionary:
	return {"clair": D.c(4, "sol_clair").lightened(0.1), "ombre": D.c(4, "tache"), "reflet": D.c(4, "sol_clair").lightened(0.3)}


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var t: float = o.get("t", 0.0)
	var pose: int = o.get("pose", 0)
	var xf := Ink.frame(feet, h, o.get("flip", false))
	ground(ci, xf, 1.0 if pose == 2 else 0.0)
	for i in 2:
		arm(ci, xf, i, pose, t)
	pivot(ci, xf, pose)
	for i in range(2, 6):
		arm(ci, xf, i, pose, t)
	alive(ci, xf, t, 1.0 if pose == 2 else 0.0, 30 + 30 * pose)


# --- Le pivot ---


## Demi-largeur du pivot à la hauteur u (0 : plafond, 1 : pointe).
static func width_at(u: float) -> float:
	var w := lerpf(64.0, 46.0, smoothstep(0.0, 0.35, u)) + 22.0 * exp(-pow((u - 0.66) / 0.15, 2.0))
	return w * lerpf(1.0, 0.42, smoothstep(0.78, 1.0, u))


static func _y(u: float) -> float:
	return lerpf(TOP, BOTTOM, u)


## La tour : couronne au plafond, fond sombre, trois brins tressés (de derrière à devant), écorce, pierres,
## radicelles, nœuds-yeux, fentes de braise, œil-cœur.
static func pivot(ci: CanvasItem, xf: Transform2D, pose: int) -> void:
	var rage := 1.0 if pose == 2 else 0.0
	var bois := wood()
	var dark := wood_dark()
	_crown(ci, xf, bois, dark, true)
	# Fond de la tresse : silhouette sombre bosselée.
	var L := PackedVector2Array()
	var R := PackedVector2Array()
	for k in 31:
		var u := k / 30.0
		var w := width_at(u) * 0.92
		L.append(Vector2(-w + 2.5 * sin(u * 17.0), _y(u)))
		R.append(Vector2(w + 2.5 * sin(u * 13.0 + 1.0), _y(u)))
	R.reverse()
	L.append_array(R)
	Ink.part(ci, xf, L, dark, 3.4, 0.6, 0.0)
	# Radicelles qui pendent des flancs (derrière les brins).
	_rootlets(ci, xf, bois)
	# Trois brins qui s'enroulent : chaque passage est dessiné dans l'ordre de sa profondeur.
	var runs := _strand_runs()
	runs.sort_custom(func(a, b): return a["depth"] < b["depth"])
	for r in runs:
		var dep: float = r["depth"]
		var lit := clampf(0.5 + dep * 0.5, 0.0, 1.0)
		var pal: Dictionary = {"clair": dark["clair"].lerp(bois["clair"], lit), "ombre": dark["ombre"].lerp(bois["ombre"], lit), "reflet": bois["reflet"]}
		Ink.part(ci, xf, r["poly"], pal, 2.2, 0.4 + 0.6 * lit, 0.3 * lit)
		if dep > 0.15:
			_bark(ci, xf, r, bois, rage)
	_crown(ci, xf, bois, dark, false)
	# Pierres prises dans la tresse, tenues par une radicelle qui passe dessus.
	for k in STONES.size():
		var p: Vector2 = STONES[k][0]
		var s: float = STONES[k][1]
		D.rock(ci, xf, p, s, s * 0.8, k * 1.7, stone(), 1.8)
		var band := PackedVector2Array([p + Vector2(-s * 1.4, -s * 0.6), p + Vector2(0, s * 0.1), p + Vector2(s * 1.4, -s * 0.3)])
		Ink.brush(ci, xf, band, 4.6, Ink.encre(), 1.0, 1.0)
		Ink.brush(ci, xf, band, 3.0, bois["clair"], 1.0, 1.0)
	# Plaques de cendre collées à l'écorce.
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var cendre := D.c(4, "cendre")
	for k in 11:
		var u := rng.randf_range(0.12, 0.85)
		var p := Vector2(rng.randf_range(-0.7, 0.7) * width_at(u), _y(u))
		Ink.part(ci, xf, Ink.lumpy(p, rng.randf_range(4, 8), rng.randf_range(2.5, 4), 10, 0.3, 3.0, k), {"clair": cendre, "ombre": cendre.darkened(0.45), "reflet": Color(1, 1, 1)}, 0.9, 1.0, 0.3)
	# Fentes de braise longues, qui suivent la torsion (de plus en plus nombreuses).
	var n_cracks := [3, 5, 8][pose] as int
	for k in n_cracks:
		var u0 := 0.12 + 0.09 * k
		var pts := PackedVector2Array()
		for j in 4:
			var u := u0 + j * 0.035
			pts.append(Vector2(width_at(u) * (0.55 * sin(k * 2.1 + j * 0.5) + 0.12 * j * (1 if k % 2 == 0 else -1)), _y(u)))
		D.crack(ci, xf, pts, 1.7 + 0.4 * rage, 0.45 + 0.55 * rage)
	# Nœuds du bois : cernes d'écorce, et un œil de braise qui s'ouvre.
	for k in KNOTS.size():
		var p: Vector2 = KNOTS[k][0]
		var r: float = KNOTS[k][1]
		var open := 0.0
		if pose == 2 or (pose == 1 and k < 2):
			open = 1.0
		Ink.part(ci, xf, Ink.lumpy(p, r * 2.0, r * 1.6, 14, 0.15, 4.0, k), bois, 1.6, 1.0, 0.5)
		Ink.brush(ci, xf, Ink.oval(p, r * 1.5, r * 1.15, 14), 1.1, bois["ombre"])
		Ink.flat(ci, xf, Ink.oval(p, r * 1.0, r * (0.25 + 0.55 * open), 12), Art.bc("ronge"), 1.0)
		if open > 0.0:
			D.eye(ci, xf, p, r * 0.8, 0.8, 0.5 + 0.5 * rage)
	_heart(ci, xf, pose, bois)


## Couronne du plafond : la tresse se défait en grosses racines qui montent hors de l'image (back : celles
## de derrière, sombres ; sinon celles de devant, qui couvrent le haut de la tresse).
static func _crown(ci: CanvasItem, xf: Transform2D, bois: Dictionary, dark: Dictionary, back: bool) -> void:
	for k in 8:
		if (k % 2 == 0) != back:
			continue
		var s := -1.0 if k % 4 < 2 else 1.0
		var spread := 0.35 + 0.2 * (k / 2)
		var x0 := s * (10.0 + 9.0 * (k / 2))
		var y0 := TOP + 70.0 + 10.0 * (k % 3)
		var pts := PackedVector2Array()
		for j in 7:
			var u := j / 6.0
			pts.append(Vector2(x0 + s * 150.0 * spread * u * u, y0 - 130.0 * u + 8.0 * sin(u * 5.0 + k)))
		var widths := PackedFloat32Array()
		for j in 7:
			widths.append(lerpf(30.0 - 2.0 * (k / 2), 5.0, pow(j / 6.0, 1.3)))
		var pal: Dictionary = dark if back else bois
		Ink.part(ci, xf, _limb(pts, widths), pal, 2.4, 1.0, 0.0)
		Ink.brush(ci, xf, PackedVector2Array([pts[1], pts[3], pts[5]]), 1.4, bois["ombre"].darkened(0.3))
		Ink.brush(ci, xf, PackedVector2Array([pts[1] - Vector2(widths[1] * 0.3, 0), pts[4] - Vector2(widths[4] * 0.3, 0)]), 2.0, Color(bois["reflet"], 0.35))
		if not back and k % 3 == 1:
			D.crack(ci, xf, PackedVector2Array([pts[2], pts[3] + Vector2(3, 0), pts[4]]), 1.3, 0.45)


## Passages des trois brins : un polygone par moitié de tour visible, avec sa profondeur moyenne.
static func _strand_runs() -> Array:
	var runs := []
	var turns := 1.6
	for j in 3:
		var cur := []
		var prev_front := true
		for k in 49:
			var u := lerpf(0.0, 0.985, k / 48.0)
			var ph := TAU * (turns * u + j / 3.0)
			var dep := cos(ph)
			var front := dep > -0.35
			if front != prev_front and cur.size() > 1:
				runs.append(_run_poly(cur))
				cur = [cur[-1]]
			prev_front = front
			var w := width_at(u)
			cur.append({"c": Vector2(w * 0.6 * sin(ph), _y(u)), "w": w * (0.4 + 0.16 * maxf(dep, 0.0)), "d": dep, "u": u})
		if cur.size() > 1:
			runs.append(_run_poly(cur))
	return runs


static func _run_poly(cur: Array) -> Dictionary:
	var L := PackedVector2Array()
	var R := PackedVector2Array()
	var dep := 0.0
	var spine := []
	for s in cur:
		var c: Vector2 = s["c"]
		var w: float = s["w"]
		L.append(c + Vector2(-w, 0))
		R.append(c + Vector2(w, 0))
		dep += float(s["d"])
		spine.append(s)
	# Bouts arrondis : le brin passe derrière ses voisins.
	var first: Dictionary = cur[0]
	var last: Dictionary = cur[-1]
	R.reverse()
	var poly := PackedVector2Array()
	var fw: float = first["w"]
	var lw: float = last["w"]
	for k in range(5, 0, -1):
		var a := PI * k / 6.0
		poly.append(first["c"] + Vector2(-cos(a) * fw, -sin(a) * fw * 0.45))
	poly.append_array(L)
	for k in range(1, 6):
		var a := PI * k / 6.0
		poly.append(last["c"] + Vector2(-cos(a) * lw, sin(a) * lw * 0.45))
	poly.append_array(R)
	return {"poly": poly, "depth": dep / cur.size(), "spine": spine}


## Écorce d'un brin de devant : fissures du grain qui suivent le brin, plaques soulevées, braise au fond.
static func _bark(ci: CanvasItem, xf: Transform2D, r: Dictionary, bois: Dictionary, rage: float) -> void:
	var spine: Array = r["spine"]
	var groove: Color = bois["ombre"].darkened(0.35)
	var n := spine.size()
	# Fissures longues, coupées par endroits (écorce brûlée).
	for e: float in [-0.62, -0.22, 0.2, 0.58]:
		var pts := PackedVector2Array()
		for k in n:
			var s: Dictionary = spine[k]
			var gap := int(absf(e) * 10.0 + k) % 7 == 0
			if gap and pts.size() > 1:
				Ink.brush(ci, xf, pts, 1.5, groove)
				pts = PackedVector2Array()
			pts.append(s["c"] + Vector2(float(s["w"]) * e, 0))
		if pts.size() > 1:
			Ink.brush(ci, xf, pts, 1.5, groove)
	# Plaques soulevées : arête claire au-dessus d'une fissure.
	for k in range(1, n - 1, 3):
		var s: Dictionary = spine[k]
		var c: Vector2 = s["c"]
		var w: float = s["w"]
		var x := c.x + w * (0.4 * sin(k * 1.9))
		var q: Vector2 = spine[k + 1]["c"] + Vector2(x - c.x, 0)
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x - 1.5, c.y), q]), 2.2, Color(bois["reflet"], 0.32))
		if k % 4 == 1:
			D.crack(ci, xf, PackedVector2Array([Vector2(x + w * 0.18, c.y - 1), q + Vector2(w * 0.2, 2)]), 1.0, 0.35 + 0.65 * rage)
	# Reflet sur le bord éclairé (gauche) du brin.
	var lit := PackedVector2Array()
	for k in n:
		var s: Dictionary = spine[k]
		lit.append(s["c"] + Vector2(-float(s["w"]) * 0.8, 0))
	Ink.brush(ci, xf, lit, 2.0, Color(bois["reflet"], 0.4), 0.3, 0.3)


## Radicelles qui pendent des flancs, et leurs bouts de braise.
static func _rootlets(ci: CanvasItem, xf: Transform2D, bois: Dictionary) -> void:
	for k in 16:
		var s := -1.0 if k % 2 == 0 else 1.0
		var u := 0.1 + 0.05 * k
		var b := Vector2(s * width_at(u) * 0.95, _y(u))
		var l := 18.0 + 10.0 * ((k * 7) % 3)
		var pts := PackedVector2Array([b, b + Vector2(s * l * 0.5, l * 0.15), b + Vector2(s * l * 0.8, l * 0.6), b + Vector2(s * l * 0.7, l)])
		Ink.brush(ci, xf, pts, 3.2, Ink.encre(), 1.0, 0.0)
		Ink.brush(ci, xf, pts, 1.8, bois["clair"].lightened(0.08), 1.0, 0.0)
		if k % 4 == 1:
			Ink.brush(ci, xf, PackedVector2Array([pts[2], pts[2] + Vector2(s * 6, 4), pts[2] + Vector2(s * 8, 10)]), 1.4, bois["clair"], 1.0, 0.0)


## Œil-cœur : cernes de l'arbre autour d'un œil de braise ; en phase 5 la tresse s'ouvre sur le cœur.
static func _heart(ci: CanvasItem, xf: Transform2D, pose: int, bois: Dictionary) -> void:
	var c := EYE
	var rage := 1.0 if pose == 2 else 0.0
	var open := [0.15, 0.8, 1.0][pose] as float
	if rage > 0.0:
		# La tresse fendue : grandes lèvres de bois, rayons de braise qui courent sur l'écorce.
		for k in 9:
			var a := TAU * k / 9.0 + 0.3
			var a2 := a + 0.25 * sin(k * 1.7)
			D.crack(ci, xf, PackedVector2Array([c + Vector2(cos(a), sin(a) * 1.2) * 36.0, c + Vector2(cos(a2), sin(a2) * 1.25) * 54.0, c + Vector2(cos(a), sin(a) * 1.3) * 74.0]), 2.0, 1.0)
		Ink.halo(ci, xf * c, 58.0 * xf.get_scale().x, Art.bc("braise"), 0.9)
	# Cernes : anneaux de croissance concentriques, plus chauds quand la Racine s'éveille.
	Ink.part(ci, xf, Ink.lumpy(c, 33.0, 38.0, 30, 0.06, 7.0), wood(), 2.6, 1.0, 0.0)
	for k in 5:
		var r := 31.0 - k * 4.0
		var ring := Ink.lumpy(c, r, r * 1.14, 30, 0.04, 5.0 + k, k)
		ring.append(ring[0])
		var col: Color = bois["ombre"].lerp(Art.bc("braise"), (0.15 + 0.16 * k) * (0.35 + 0.65 * open))
		Ink.brush(ci, xf, ring, 2.2 - 0.2 * k, col)
	# Lèvres d'écorce (haut et bas) autour de l'œil.
	var lid_h := 7.0 + 15.0 * open
	for s: float in [-1.0, 1.0]:
		var lip := PackedVector2Array()
		for k in 13:
			var a := PI * k / 12.0
			lip.append(c + Vector2(-cos(a) * 24.0, s * (lid_h + sin(a) * 9.0)))
		for k in range(12, -1, -1):
			var a := PI * k / 12.0
			lip.append(c + Vector2(-cos(a) * 27.0, s * (lid_h * 0.6 + sin(a) * (lid_h * 0.5 + 2.0))))
		Ink.part(ci, xf, lip, bois, 2.0, 1.0, 0.6)
	# L'œil : fond rongé, iris de braise en anneaux, pupille fendue verticale.
	var eye_pts := Ink.oval(c, 22.0, lid_h * 0.9 + 1.0, 26)
	Ink.flat(ci, xf, eye_pts, Art.bc("ronge"), 1.8)
	Ink.ember(ci, xf, Ink.oval(c, 13.0, minf(13.0, lid_h * 0.85) + 0.5, 22), 0.25 + 0.6 * open)
	if open > 0.3:
		var iris := Ink.oval(c, 9.0, minf(9.0, lid_h * 0.6), 18)
		iris.append(iris[0])
		Ink.brush(ci, xf, iris, 1.0, Art.bc("braise").darkened(0.3))
	Ink.flat(ci, xf, Ink.lumpy(c, 2.6 + 1.2 * rage, minf(11.0, lid_h * 0.7) + 0.4, 12, 0.1, 2.0), Art.bc("ronge"))


# --- Les bras ---


## Bout d'un bras selon sa pose.
static func tip(i: int, pose: int) -> Vector2:
	var sh: Vector2 = SHOULDERS[i]
	var side := -1.0 if sh.x < 0 else 1.0
	var row := i / 2
	if pose == 1:
		return REACH[row][0 if side < 0 else 1]
	if pose == 2:
		return HIGH[row][0 if side < 0 else 1]
	return Vector2(side * (72.0 + 6.0 * row), sh.y + 56.0 + 6.0 * row)


## Un bras-racine noueux, qui prend vers le bout la matière de sa vraie forme, et le motif de cette vraie
## forme au bout.
static func arm(ci: CanvasItem, xf: Transform2D, i: int, pose: int, t: float) -> void:
	var bois := wood()
	var sh: Vector2 = SHOULDERS[i]
	var side := -1.0 if sh.x < 0 else 1.0
	var row := i / 2
	var tp := tip(i, pose) + Vector2(0, 3.0 * sin(t * 1.3 + i))
	var mid := sh.lerp(tp, 0.5) + Vector2(side * 14.0, -30.0 if pose > 0 else 18.0)
	var n := 17
	var pts := PackedVector2Array()
	for k in n:
		var u := k / float(n - 1)
		pts.append(sh.lerp(mid, u).lerp(mid.lerp(tp, u), u))
	var w0 := 25.0 - row * 2.0
	var w1 := 8.0
	var widths := PackedFloat32Array()
	for k in n:
		var u := k / float(n - 1)
		widths.append(lerpf(w0, w1, pow(u, 0.8)) * (1.0 + 0.12 * exp(-pow((u - 0.36) / 0.05, 2.0)) + 0.1 * exp(-pow((u - 0.64) / 0.05, 2.0))))
	var limb := _limb(pts, widths)
	Ink.part(ci, xf, limb, bois, 2.4, 1.0, 0.0)
	# Deux brins qui s'enroulent le long du bras.
	for j in 2:
		var g := PackedVector2Array()
		for k in n:
			var u := k / float(n - 1)
			var d := _dir(pts, k)
			g.append(pts[k] + d.orthogonal() * widths[k] * 0.42 * sin(u * TAU * 2.2 + j * PI))
		Ink.brush(ci, xf, g, 1.4, bois["ombre"].darkened(0.25))
	# Arête éclairée.
	var ridge := PackedVector2Array()
	for k in range(1, n - 2):
		ridge.append(pts[k] - _dir(pts, k).orthogonal() * widths[k] * 0.5 * side)
	Ink.brush(ci, xf, ridge, widths[n / 2] * 0.18, Color(bois["reflet"], 0.45), 0.4, 0.4)
	# Nœuds (coudes) et radicelles qui partent du bras.
	for u: float in [0.36, 0.64]:
		var k := int(u * (n - 1))
		var o := _dir(pts, k).orthogonal() * widths[k] * 0.5
		var d := _dir(pts, k) * 3.0
		Ink.brush(ci, xf, PackedVector2Array([pts[k] + o, pts[k] + d, pts[k] - o]), 1.4, bois["ombre"].darkened(0.3))
		Ink.brush(ci, xf, PackedVector2Array([pts[k] + o * 0.8 - d, pts[k] - d * 0.6, pts[k] - o * 0.8 - d]), 1.2, Color(bois["reflet"], 0.4))
	for k: int in [3, 7, 11]:
		var d := _dir(pts, k)
		var o: Vector2 = d.orthogonal() * (1.0 if k % 2 == 1 else -1.0)
		var b := pts[k] + o * widths[k] * 0.45
		Ink.brush(ci, xf, PackedVector2Array([b, b + o * 9.0 + d * 4.0, b + o * 14.0 + d * 10.0 + Vector2(0, 5)]), 2.0, bois["clair"], 1.0, 0.0)
	if pose > 0:
		D.crack(ci, xf, PackedVector2Array([pts[4], pts[5], pts[6]]), 1.0, 0.4 + 0.6 * float(pose == 2))
	# Épaule : la souche du bras dans la tresse.
	Ink.part(ci, xf, Ink.lumpy(sh, w0 * 0.5, w0 * 0.42, 16, 0.25, 5.0, i), bois, 1.8, 1.0, 0.6)
	_material(ci, xf, i, pts, widths, pose, t)
	_tip_form(ci, xf, i, pts, widths, pose, t)


static func _dir(pts: PackedVector2Array, k: int) -> Vector2:
	var a := pts[maxi(k - 1, 0)]
	var b := pts[mini(k + 1, pts.size() - 1)]
	return (b - a).normalized()


## Polygone d'un membre effilé le long de pts (demi-largeur widths / 2).
static func _limb(pts: PackedVector2Array, widths: PackedFloat32Array) -> PackedVector2Array:
	var L := PackedVector2Array()
	var R := PackedVector2Array()
	for k in pts.size():
		var o := _dir(pts, k).orthogonal() * widths[k] * 0.5
		L.append(pts[k] + o)
		R.append(pts[k] - o)
	R.reverse()
	L.append_array(R)
	return L


## La matière de la vraie forme qui gagne le bras vers son bout.
static func _material(ci: CanvasItem, xf: Transform2D, i: int, pts: PackedVector2Array, widths: PackedFloat32Array, pose: int, t: float) -> void:
	var n := pts.size()
	var k0 := int(n * 0.45)
	match ARMS[i]:
		"fils":
			# Fils blancs du Mycélium enroulés autour du bras, et des polypores violets.
			for j in 3:
				var g := PackedVector2Array()
				for k in range(k0, n):
					var u := float(k - k0) / (n - k0)
					g.append(pts[k] + _dir(pts, k).orthogonal() * widths[k] * 0.55 * sin(u * TAU * 3.0 + j * 2.1))
				Ink.brush(ci, xf, g, 1.6, D.c(1, "fil"), 0.4, 0.4)
			for k: int in [k0 + 1, k0 + 4]:
				var o := _dir(pts, k).orthogonal()
				Ink.part(ci, xf, Ink.leaf(pts[k] + o * widths[k] * 0.4, o.angle(), 9.0, 6.0), D.pal(1, "chapeau"), 1.2, 1.0, 0.5)
		"verre":
			# Éclats de verre de la Nymphe qui percent l'écorce.
			for k in range(k0, n - 1, 2):
				var o := _dir(pts, k).orthogonal() * (1.0 if k % 4 == 0 else -1.0)
				D.shard(ci, xf, pts[k] + o * widths[k] * 0.4, 5.0 + 0.4 * (k - k0), o.angle() - 0.3, 1, 1.0)
		"ronce":
			# Épines du Rhizome tout le long du bout du bras.
			for k in range(k0 - 2, n - 1):
				var o := _dir(pts, k).orthogonal() * (1.0 if k % 2 == 0 else -1.0)
				var b := pts[k] + o * widths[k] * 0.45
				var th := Ink.thorn(b, (o + _dir(pts, k) * 0.6).angle(), 8.0 + 0.3 * (k - k0), 4.0, 0.1)
				Ink.part(ci, xf, th, D.pal(2, "ronce"), 1.0, 1.0, 0.0)
		"plume":
			# Plumes brûlées du Harfang qui hérissent le bras.
			for k in range(k0, n - 1, 2):
				var d := _dir(pts, k)
				for s: float in [-1.0, 1.0]:
					var o := d.orthogonal() * s
					var f := Ink.leaf(pts[k] + o * widths[k] * 0.3, (o * 0.7 + d * 0.7).angle(), 14.0 + 0.4 * (k - k0), 5.0, 0.04 * s)
					Ink.part(ci, xf, f, D.pal(2, "plume"), 1.2, 1.0, 0.2)
				Ink.brush(ci, xf, PackedVector2Array([pts[k], pts[k] + d * 6.0]), 1.0, Art.bc("braise"))
		"eau":
			# Racine qui pompe : gorgées d'eau qui montent le long du bras, veines bleues.
			for k in range(k0, n - 1):
				var o := _dir(pts, k).orthogonal()
				Ink.brush(ci, xf, PackedVector2Array([pts[k] + o * widths[k] * 0.2, pts[k + 1] + o * widths[k + 1] * 0.25]), 1.2, D.c(3, "veine"))
			for k in 3:
				var u := fposmod(t * 0.45 + k / 3.0, 1.0)
				var q := pts[int(u * (n - 2))]
				var w := widths[int(u * (n - 2))]
				Ink.part(ci, xf, Ink.oval(q, w * 0.7, w * 0.6, 12), D.pal(3, "bois"), 1.4, 1.0, 0.6)
				Ink.flat(ci, xf, Ink.oval(q + Vector2(-1, -1), w * 0.3, w * 0.22, 8), Color(D.c(3, "veine"), 0.8))
		"pierre":
			# Pierres du Socle prises dans le bois, de plus en plus grosses vers le poing.
			for k in range(k0, n - 1, 2):
				var s := widths[k] * (0.5 + 0.04 * (k - k0))
				D.rock(ci, xf, pts[k] + _dir(pts, k).orthogonal() * widths[k] * 0.2 * (1.0 if k % 4 == 0 else -1.0), s, s * 0.8, k * 1.3, D.pal(3, "roche"), 1.4)


## Le geste de la vraie forme au bout du bras (plus grand qu'au repos).
static func _tip_form(ci: CanvasItem, xf: Transform2D, i: int, pts: PackedVector2Array, widths: PackedFloat32Array, pose: int, t: float) -> void:
	var n := pts.size()
	var tp := pts[n - 1]
	var dir := _dir(pts, n - 2)
	var a := dir.angle()
	var w := widths[n / 2]
	var big := 0.95 if pose == 0 else 1.35
	match ARMS[i]:
		"fils":
			# Petit Mycélium : nœud de fils, polypores, cinq doigts de fils qui saisissent.
			for k in 5:
				var fa := a + (k - 2) * 0.38
				var q := tp + Vector2.from_angle(fa) * 34.0 * big
				var q2 := q + Vector2.from_angle(fa + 0.18 * (k - 2) + 0.5) * 12.0 * big
				D.hypha(ci, xf, tp, q, 3.4, D.c(1, "fil"), 4.0, k)
				Ink.brush(ci, xf, PackedVector2Array([q, q2]), 2.2, D.c(1, "fil"), 1.0, 0.0)
				Ink.flat(ci, xf, Ink.oval(q, 1.8, 1.8, 6), D.c(1, "fil"), 0.8)
			Ink.part(ci, xf, Ink.lumpy(tp, 12.0 * big, 11.0 * big, 18, 0.2, 6.0, i), D.pal(1, "chair"), 1.8, 1.0, 0.4)
			for k in 3:
				var c := tp + Vector2(-10.0 + 10.0 * k, -6.0 + 4.0 * k) * big
				Ink.part(ci, xf, Ink.leaf(c, PI + PI * 0.5 * k + 0.2, 13.0 * big, 7.0 * big), D.pal(1, "chapeau"), 1.2, 1.0, 0.0)
			D.eye(ci, xf, tp + Vector2(0, 2), 2.8 * big, 0.3 + 0.6 * float(pose > 0), 0.4)
		"verre":
			# Petite Nymphe : corps doré et ailes de verre ocellées, posés au bout du bras.
			var nx := Transform2D(a + PI * 0.5, Vector2(0.62, 0.62) * big, 0.0, tp + dir * 16.0)
			Nymphe._wing(ci, xf, nx, -1.0, 1.0 if pose > 0 else 0.6, t, true, float(pose == 2))
			Nymphe._wing(ci, xf, nx, 1.0, 1.0 if pose > 0 else 0.6, t, true, float(pose == 2))
			Nymphe._body(ci, xf, nx, t, 0.4 + 0.6 * float(pose > 0))
			if pose > 0:
				D.ray(ci, xf, tp + dir * 34.0, a + 0.3, 70.0, 12.0, D.c(1, "or"), 0.6)
		"ronce":
			# Tête du Rhizome, cou annelé épineux.
			var neck := PackedVector2Array()
			for k in 6:
				neck.append(pts[n - 6 + k])
			D.coil(ci, xf, neck, w * 0.5, w * 0.62, Rhizome.flesh(float(pose == 2)), D.c(2, "cendre"))
			Rhizome._head(ci, xf, tp + dir * 14.0, a, 0.2 + 0.8 * float(pose > 0), 0.95 * big, t, float(pose == 2))
		"plume":
			# Aile brûlée du Harfang terré, tiges noires et lambeaux, souffle de cendre.
			var sc := 0.78 * big
			var s := signf(dir.x) if absf(dir.x) > 0.1 else (-1.0 if SHOULDERS[i].x < 0 else 1.0)
			var hx := Transform2D(0.0, Vector2(sc, sc), 0.0, tp - Vector2(s * 22.0, -70.0) * sc)
			Harfang._wing(ci, xf, hx, s, 0.3 + 0.7 * float(pose > 0), t, float(pose == 2))
			if pose > 0:
				D.ash_flakes(ci, xf, tp + dir * 20.0, dir * 70.0, 0.4, 24, t, 2.0, D.c(2, "cendre"), 0.9)
		"eau":
			# Bulbe veiné qui pompe, radicelles et jet.
			Ink.part(ci, xf, Ink.lumpy(tp, 15.0 * big, 12.0 * big, 16, 0.15, 5.0), D.pal(3, "bois"), 2.0, 1.0, 0.8)
			for k in 4:
				var v := PackedVector2Array([tp + Vector2(-8 + k * 5, -6) * big, tp + Vector2(-6 + k * 4, 2) * big, tp + Vector2(-7 + k * 5, 8) * big])
				Ink.brush(ci, xf, v, 1.8, D.c(3, "veine"))
			for k in 5:
				var fa := a + (k - 2) * 0.38
				Ink.brush(ci, xf, PackedVector2Array([tp, tp + Vector2.from_angle(fa) * 18.0 * big, tp + Vector2.from_angle(fa + 0.3) * 28.0 * big]), 2.4, D.c(3, "bois_ombre"), 1.0, 0.0)
			if pose > 0:
				D.jet(ci, xf, tp, a, 70.0, 2.6, t, 3, 1.0)
		"pierre":
			# Poing de pierre et ses jointures.
			var f := tp + dir * 12.0
			Ink.part(ci, xf, Ink.lumpy(f, 24.0 * big, 20.0 * big, 14, 0.15, 4.0), D.pal(3, "roche"), 2.4, 1.0, 0.4)
			Ink.brush(ci, xf, PackedVector2Array([f + dir.orthogonal() * 14.0 * big - dir * 4.0, f - dir * 8.0, f - dir.orthogonal() * 12.0 * big - dir * 2.0]), 1.4, D.c(3, "roche_ombre"))
			if pose == 2:
				D.crack(ci, xf, PackedVector2Array([f - dir * 10.0, f + dir.orthogonal() * 5.0, f + dir * 12.0]), 1.4, 1.0)
			for k in 4:
				D.rock(ci, xf, f + dir * (12.0 + 14.0 * big) + dir.orthogonal() * (k - 1.5) * 10.0 * big, 6.5 * big, 5.5 * big, k, D.pal(3, "roche"), 1.4)


# --- Le sol ---


## Sol fendu où plonge la pointe : ombre, suie, dalles soulevées, contreforts qui rampent, braise.
static func ground(ci: CanvasItem, xf: Transform2D, rage: float) -> void:
	var bois := wood()
	Ink.ground_shadow(ci, xf, Vector2(4, 0), 120.0)
	Ink.flat(ci, xf, Ink.lumpy(Vector2(0, 4), 112.0, 26.0, 32, 0.2, 9.0), D.c(4, "tache"), 2.0)
	# Dalles du sol soulevées autour de la pointe (derrière : plus petites).
	for k in 10:
		var a := PI * (k / 9.0) * 1.15 - PI * 0.075
		var r := 56.0 + 12.0 * (k % 3)
		var p := Vector2(cos(a) * r * 1.3, -6.0 + sin(a) * r * 0.32)
		var s := 13.0 + 4.0 * ((k * 5) % 3)
		var slab := PackedVector2Array([p + Vector2(-s, 3), p + Vector2(-s * 0.7, -s * 0.5), p + Vector2(s * 0.6, -s * 0.6), p + Vector2(s, 2), p + Vector2(s * 0.2, s * 0.35)])
		Ink.part(ci, xf, slab, earth(), 1.8, 1.0, 0.3)
		if k % 3 == 0:
			D.crack(ci, xf, PackedVector2Array([p + Vector2(-s * 0.9, 4), p + Vector2(0, 6), p + Vector2(s * 0.8, 3)]), 1.2, 0.5 + 0.5 * rage)
	# Contreforts : grosses racines effilées qui partent de la pointe, s'enfoncent et ressortent.
	for k in 7:
		var a := lerpf(-0.12, PI + 0.12, k / 6.0)
		var l := 140.0 + 60.0 * ((k * 3) % 4) / 3.0
		var dirv := Vector2(cos(a), sin(a) * 0.34)
		var bend := 0.35 * (1.0 if k % 2 == 0 else -1.0)
		var pts := PackedVector2Array()
		var widths := PackedFloat32Array()
		for j in 9:
			var u := j / 8.0
			var d := Vector2(cos(a + bend * u * u), sin(a + bend * u * u) * 0.34)
			pts.append(d * (14.0 + l * u) + Vector2(0, -4.0 * sin(u * PI * 2.0) * (1.0 - u) + 4.0 * u))
			widths.append(lerpf(34.0, 4.0, pow(u, 0.6)) * (1.0 + 0.15 * sin(u * 9.0 + k)))
		Ink.part(ci, xf, _limb(pts, widths), bois, 2.2, 1.0, 0.0)
		Ink.brush(ci, xf, PackedVector2Array([pts[0], pts[3], pts[6]]), 1.2, bois["ombre"].darkened(0.3))
		Ink.brush(ci, xf, PackedVector2Array([pts[1] + Vector2(0, -3), pts[4] + Vector2(0, -2)]), 1.6, Color(bois["reflet"], 0.4))
		# Radicelles au bout, et une fente de braise dans le sol qui prolonge la racine.
		var e := pts[8]
		for s: float in [-1.0, 1.0]:
			Ink.brush(ci, xf, PackedVector2Array([pts[6], pts[6] + dirv.orthogonal() * s * 8.0 + dirv * 6.0, pts[6] + dirv.orthogonal() * s * 12.0 + dirv * 14.0]), 1.4, bois["clair"], 1.0, 0.0)
		if k % 2 == 0:
			D.crack(ci, xf, PackedVector2Array([e, e + dirv * 18.0 + Vector2(0, 3), e + dirv * 34.0 + Vector2(4, 0)]), 1.2, 0.5 + 0.5 * rage)
	# Escarbilles de cendre et d'os du sol.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 14:
		var p := Vector2(rng.randf_range(-190, 190), rng.randf_range(-10, 30))
		Ink.part(ci, xf, Ink.lumpy(p, rng.randf_range(2, 4), rng.randf_range(1.5, 2.5), 8, 0.3, 3.0, k), {"clair": D.c(4, "cendre"), "ombre": D.c(4, "cendre").darkened(0.5), "reflet": Color.WHITE}, 0.8, 1.0, 0.0)


# --- Le vivant (jamais cuit) ---


## Cendre qui pleut du plafond, braise du cœur qui bat ; braises qui s'échappent en phase 5.
static func alive(ci: CanvasItem, xf: Transform2D, t: float, rage: float, n: int) -> void:
	D.ash_flakes(ci, xf, Vector2(-180, -240), Vector2(40, 240), 3.2, n, t, 1.9, D.c(4, "cendre"), 0.6 + 0.3 * rage)
	var beat := pow(maxf(sin(t * TAU / 1.4), 0.0), 6.0)
	Ink.halo(ci, xf * EYE, (30.0 + 10.0 * beat) * xf.get_scale().x, Art.bc("braise"), 0.25 + 0.35 * beat + 0.4 * rage)
	if rage > 0.0:
		Ink.sparks(ci, xf, EYE, Vector2(0, -1.5), 12, t, 2.4, rage)
		Ink.sparks(ci, xf, Vector2(-30, -40), Vector2(0, -1.2), 6, t + 0.4, 1.8, rage)
		Ink.sparks(ci, xf, Vector2(34, -170), Vector2(0, -1.2), 6, t + 0.8, 1.8, rage)
