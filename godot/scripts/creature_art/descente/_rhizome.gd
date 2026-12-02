## Le Rhizome (vraie forme de la Mère-Ronce, gardien de l'étage II « Les galeries », planche D du
## jalon 15) : un corps de ronce sans fin qui perce les murs d'argile. On n'en voit jamais le bout : des
## arches annelées, épineuses, qui sortent d'un trou et plongent dans un autre, et des têtes-galles dont
## la mâchoire s'ouvre en rose de cendre. Repos : une arche, une tête posée ; geste : la tête jaillit du
## mur et frappe ; phase 5 : trois têtes, le corps partout, braise dans les anneaux.
## Pose (o) : t, pose (0 repos, 1 geste, 2 phase 5), flip.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

const HEIGHT := 190.0


static func flesh(rage: float) -> Dictionary:
	var p := D.pal(2, "ronce")
	if rage > 0.0:
		p["clair"] = p["clair"].lerp(Art.bc("braise"), 0.18 * rage)
	return p


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var t: float = o.get("t", 0.0)
	var pose: int = o.get("pose", 0)
	var rage := 1.0 if pose == 2 else 0.0
	var xf := Ink.frame(feet, h, o.get("flip", false))
	var fp := flesh(rage)
	var thorn := D.c(2, "cendre").lerp(Art.bc("ronce", "detail"), 0.4)
	_wall(ci, xf)
	# Trous du mur (y en arrière) et du sol (devant).
	var wall_holes := [Vector2(-110, -62), Vector2(20, -70), Vector2(120, -60)]
	var floor_holes := [Vector2(-60, 6), Vector2(70, 14), Vector2(-140, 18)]
	for p: Vector2 in wall_holes:
		D.hole(ci, xf, p, 15.0, 13.0)
	for p: Vector2 in floor_holes:
		D.hole(ci, xf, p, 18.0, 7.0)
	# Arche du corps : sort du mur à gauche et plonge dans le sol (toujours là).
	_arch(ci, xf, wall_holes[0], floor_holes[0], -50.0, 12.0, 9.0, fp, thorn, t, rage)
	if pose >= 1:
		_arch(ci, xf, floor_holes[2], wall_holes[0] + Vector2(0, 30), -40.0, 9.0, 7.0, fp, thorn, t + 1.0, rage)
	if pose == 2:
		_arch(ci, xf, wall_holes[2], floor_holes[1], -30.0, 12.0, 10.0, fp, thorn, t + 2.0, rage)
	# Têtes.
	if pose == 0:
		_neck(ci, xf, [wall_holes[1], Vector2(30, -40), Vector2(36, -8), Vector2(20, 6)], 13.0, fp, thorn)
		_head(ci, xf, Vector2(12, 4), 0.25, 0.0, 1.0, t, 0.0)
	elif pose == 1:
		_neck(ci, xf, [wall_holes[1], Vector2(10, -100), Vector2(-20, -130), Vector2(-48, -118)], 14.0, fp, thorn)
		_head(ci, xf, Vector2(-62, -104), 2.45, 1.0, 1.25, t, 0.3)
		# Éboulis : mottes d'argile qui tombent du trou.
		for k in 6:
			D.rock(ci, xf, wall_holes[1] + Vector2(-10 + k * 6.0, 14.0 + k * 9.0), 3.5, 3.0, k, D.pal(2, "argile"), 1.2)
	else:
		_neck(ci, xf, [wall_holes[1], Vector2(20, -110), Vector2(0, -140), Vector2(-14, -132)], 15.0, fp, thorn)
		_head(ci, xf, Vector2(-24, -122), 2.1, 1.0, 1.35, t, 1.0)
		_neck(ci, xf, [floor_holes[1], Vector2(90, -30), Vector2(110, -70), Vector2(128, -84)], 12.0, fp, thorn)
		_head(ci, xf, Vector2(138, -92), -0.4, 0.8, 1.0, t + 1.0, 1.0)
		_neck(ci, xf, [floor_holes[2], Vector2(-150, -30), Vector2(-160, -60), Vector2(-150, -86)], 12.0, fp, thorn)
		_head(ci, xf, Vector2(-144, -98), -1.3, 0.7, 0.95, t + 2.0, 1.0)
		Ink.sparks(ci, xf, Vector2(0, -60), Vector2(0, -1), 6, t, 1.8, 1.0)


## Mur d'argile de la galerie (arrière-plan), face avant et dessus plus clair, racines qui pendent.
static func _wall(ci: CanvasItem, xf: Transform2D) -> void:
	var front := PackedVector2Array()
	for i in 21:
		var x := lerpf(-185, 185, i / 20.0)
		front.append(Vector2(x, -96 - 6.0 * sin(i * 1.3) - 4.0 * sin(i * 0.4)))
	for i in range(20, -1, -1):
		var x := lerpf(-185, 185, i / 20.0)
		front.append(Vector2(x, -30 - 3.0 * sin(i * 2.1)))
	Ink.part(ci, xf, front, D.pal(2, "argile"), 2.4, 0.6, 0.0)
	var top := PackedVector2Array()
	for i in 21:
		top.append(front[i])
	for i in range(20, -1, -1):
		top.append(front[i] + Vector2(0, -16))
	Ink.part(ci, xf, top, {"clair": D.c(2, "argile_reflet"), "ombre": D.c(2, "argile")}, 2.0, 1.0, 0.0)
	# Strates et racines pendantes.
	for k in 3:
		var y := -50.0 - k * 15.0
		Ink.brush(ci, xf, PackedVector2Array([Vector2(-180, y), Vector2(-60, y - 4), Vector2(60, y + 3), Vector2(180, y - 2)]), 1.2, Color(D.c(2, "argile_ombre"), 0.8))
	for k in 7:
		var x := -160.0 + k * 52.0
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x, -98), Vector2(x + 4, -80), Vector2(x - 2, -64)]), 1.8, Art.bc("racine", "bois"), 1.0, 0.0)


## Arche annelée de a à b, sommet à la hauteur apex.
static func _arch(ci: CanvasItem, xf: Transform2D, a: Vector2, b: Vector2, apex: float, r0: float, r1: float, fp: Dictionary, thorn: Color, t: float, rage: float) -> void:
	var pts := PackedVector2Array()
	var n := 13
	for i in n:
		var u := i / float(n - 1)
		pts.append(a.lerp(b, u) + Vector2(0, apex * sin(PI * u) + 2.0 * sin(t * 2.0 + u * 6.0)))
	D.coil(ci, xf, pts, r0, r1, fp, thorn, t)
	if rage > 0.0:
		for i in range(2, n - 2, 3):
			D.crack(ci, xf, PackedVector2Array([pts[i] + Vector2(-4, 2), pts[i] + Vector2(4, -2)]), 1.4, 1.0)


## Cou : coil le long d'une courbe passant par les points donnés.
static func _neck(ci: CanvasItem, xf: Transform2D, ctrl: Array, r: float, fp: Dictionary, thorn: Color) -> void:
	var pts := PackedVector2Array()
	var c := ctrl.size()
	for i in 12:
		var u := i / 11.0 * (c - 1)
		var k := mini(int(u), c - 2)
		var f := u - k
		var p0: Vector2 = ctrl[maxi(k - 1, 0)]
		var p1: Vector2 = ctrl[k]
		var p2: Vector2 = ctrl[k + 1]
		var p3: Vector2 = ctrl[mini(k + 2, c - 1)]
		var f2 := f * f
		var f3 := f2 * f
		pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f3))
	D.coil(ci, xf, pts, r, r * 1.15, fp, thorn)


## Tête-galle : bulbe épineux de ronce, mâchoire en rose (pétales de cendre) qui s'ouvre (open 0 → 1),
## couronne d'yeux de braise. a : direction du museau ; s : taille.
static func _head(ci: CanvasItem, xf: Transform2D, p: Vector2, a: float, open: float, s: float, t: float, rage: float) -> void:
	var hx := Transform2D(a, Vector2(s, s), 0.0, p)
	var fp := flesh(rage)
	Ink.part(ci, xf, hx * Ink.lumpy(Vector2(-4, 0), 20.0, 16.0, 26, 0.12, 9.0), fp, 2.4)
	for k in 7:
		var b := -PI * 0.5 + (k - 3) * 0.38 + PI
		Ink.part(ci, xf, hx * Ink.thorn(Vector2(cos(b) * 16.0 - 4.0, sin(b) * 13.0), b, 13.0, 6.0, 0.2), {"clair": D.c(2, "cendre"), "ombre": Art.bc("ronce", "detail")}, 1.2, 1.0, 0.0)
	# Yeux en couronne.
	for k in 4:
		var q := Vector2(-2.0 + k * 3.0, -10.0 + absf(k - 1.5) * 2.5)
		D.eye(ci, xf, hx * q, 2.4, 0.7 + 0.3 * open, 0.4 + 0.5 * rage)
	# Mâchoire : pétales de rose de cendre qui s'écartent, gueule de braise.
	var mouth := Vector2(16, 0)
	if open > 0.0:
		Ink.flat(ci, xf, hx * Ink.oval(mouth + Vector2(4, 0), 6.0 + 7.0 * open, 5.0 + 6.0 * open, 16), Art.bc("ronge"))
		Ink.ember(ci, xf, hx * Ink.oval(mouth + Vector2(5, 0), 3.0 * open, 2.4 * open, 10), 0.6 + 0.4 * rage)
	for k in 5:
		var b := (k - 2) * (0.35 + 0.45 * open)
		var petal := Ink.leaf(mouth + Vector2.from_angle(b) * 2.0, b, 14.0 + 6.0 * open, 9.0, 0.1 * (k - 2))
		Ink.part(ci, xf, hx * petal, {"clair": D.c(2, "cendre"), "ombre": D.c(2, "cendre").darkened(0.45), "reflet": Color.WHITE}, 1.4, 1.0, 0.0)
		if open > 0.5:
			Ink.part(ci, xf, hx * Ink.thorn(mouth + Vector2.from_angle(b) * 10.0, b + 0.2, 7.0, 3.0), {"clair": Color("f3ead2"), "ombre": Color("8d8273")}, 0.8, 1.0, 0.0)
