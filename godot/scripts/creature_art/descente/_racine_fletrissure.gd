## La Racine de la Flétrissure (le fond de la descente, planche D du jalon 15) : la racine pivot de la
## Flétrissure, qui descend du plafond de la grotte et plonge dans le sol. Un pivot de bois brûlé gros
## comme une tour, fendu de braise, un œil-cœur dans le renflement, et six bras-racines qui portent
## chacun le geste d'une vraie forme : main de fils (Mycélium), aile de verre (Nymphe), tête de ronce
## (Rhizome), aile brûlée (Harfang terré), racine qui pompe (Buveur), poing de pierre (Socle).
## Repos : bras enroulés autour du pivot, œil mi-clos ; geste : bras déployés, chacun à son geste ;
## phase 5 : le pivot s'ouvre sur le cœur, tous les bras levés, la cendre pleut.
## Pose (o) : t, pose (0 repos, 1 geste, 2 phase 5), flip.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const Rhizome = preload("res://scripts/creature_art/descente/_rhizome.gd")
const Nymphe = preload("res://scripts/creature_art/descente/_nymphe.gd")
const Harfang = preload("res://scripts/creature_art/descente/_harfang_terre.gd")

const HEIGHT := 165.0
const ARMS := ["fils", "verre", "ronce", "plume", "eau", "pierre"]


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var t: float = o.get("t", 0.0)
	var pose: int = o.get("pose", 0)
	var rage := 1.0 if pose == 2 else 0.0
	var xf := Ink.frame(feet, h, o.get("flip", false))
	var bois := D.pal(4, "bois")
	var cendre := D.c(4, "cendre")
	# Sol fendu où plonge la pointe, racines secondaires qui rampent, braise dans les fentes.
	Ink.ground_shadow(ci, xf, Vector2(4, 0), 70.0)
	Ink.flat(ci, xf, Ink.lumpy(Vector2(0, 2), 60.0, 16.0, 26, 0.2, 7.0), D.c(4, "tache"), 2.0)
	for k in 8:
		var a := PI * (k / 7.0) * 1.0 + 0.1
		var tip := Vector2(cos(a) * (110.0 + 20.0 * (k % 2)), 10.0 + sin(a) * 20.0 - 10.0)
		var pts := PackedVector2Array([Vector2(cos(a) * 20.0, 2), Vector2(cos(a) * 60.0, 6.0 + 4.0 * sin(k)), tip])
		Ink.brush(ci, xf, pts, 7.0, Ink.encre(), 1.0, 0.0)
		Ink.brush(ci, xf, pts, 5.0, bois["ombre"].lightened(0.1), 1.0, 0.0)
		if k % 2 == 0:
			D.crack(ci, xf, PackedVector2Array([tip + Vector2(-10, 6), tip + Vector2(6, 10), tip + Vector2(18, 6)]), 1.2, 0.5 + 0.5 * rage)
	# Bras de derrière (côté ombre), puis pivot, puis bras de devant.
	var shoulders := [Vector2(-22, -128), Vector2(24, -124), Vector2(-28, -96), Vector2(30, -92), Vector2(-26, -64), Vector2(26, -60)]
	for i in 6:
		if i < 2:
			_arm(ci, xf, i, shoulders[i], pose, t, bois)
	_pivot(ci, xf, t, pose, bois, cendre)
	for i in 6:
		if i >= 2:
			_arm(ci, xf, i, shoulders[i], pose, t, bois)
	# Cendre qui pleut du plafond, toujours ; plus dense en phase 5.
	D.ash_flakes(ci, xf, Vector2(-160, -200), Vector2(40, 200), 3.0, 30 + 40 * pose, t, 1.8, cendre, 0.6 + 0.3 * rage)
	if rage > 0.0:
		Ink.sparks(ci, xf, Vector2(0, -90), Vector2(0, -1.5), 10, t, 2.2, 1.0)


## Le pivot : racine en fuseau qui sort du haut de l'image, renflée au milieu, pointe dans le sol.
static func _pivot(ci: CanvasItem, xf: Transform2D, t: float, pose: int, bois: Dictionary, cendre: Color) -> void:
	var rage := 1.0 if pose == 2 else 0.0
	var L := PackedVector2Array()
	var R := PackedVector2Array()
	for i in 15:
		var u := i / 14.0
		var y := lerpf(-250.0, 4.0, u)
		var w := 44.0 * sin(PI * (0.18 + 0.82 * u)) * (1.0 - 0.15 * u) + 6.0 * (1.0 - u) + 3.0
		w *= 1.0 + 0.012 * sin(t * 1.4)
		L.append(Vector2(-w + 3.0 * sin(u * 13.0), y))
		R.append(Vector2(w * 1.05 + 2.0 * sin(u * 11.0 + 1.0), y))
	R.reverse()
	L.append_array(R)
	Ink.part(ci, xf, L, bois, 3.0, 1.0, 0.4)
	# Écorce brûlée : rides en anneaux et cannelures, plaques de cendre.
	for k in 8:
		var y := -170.0 + k * 22.0
		Ink.brush(ci, xf, PackedVector2Array([Vector2(-34, y + 4), Vector2(0, y - 3), Vector2(36, y + 5)]), 1.4, bois["ombre"].darkened(0.3))
	for k in 5:
		var x := -26.0 + k * 13.0
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x, -180), Vector2(x * 1.1, -110), Vector2(x * 0.5, -20)]), 1.2, bois["ombre"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for k in 9:
		var p := Vector2(rng.randf_range(-30, 30), rng.randf_range(-175, -30))
		Ink.part(ci, xf, Ink.lumpy(p, rng.randf_range(5, 9), rng.randf_range(3, 5), 10, 0.3, 3.0, k), {"clair": cendre, "ombre": cendre.darkened(0.4)}, 1.0, 1.0, 0.0)
	# Fentes de braise (de plus en plus nombreuses).
	var cracks := [[Vector2(-20, -160), Vector2(-12, -140), Vector2(-24, -118)], [Vector2(22, -40), Vector2(14, -22), Vector2(20, -6)]]
	if pose >= 1:
		cracks += [[Vector2(28, -170), Vector2(18, -150), Vector2(26, -130)], [Vector2(-24, -50), Vector2(-14, -34)]]
	for cr in cracks:
		var pts := PackedVector2Array()
		for q: Vector2 in cr:
			pts.append(q)
		D.crack(ci, xf, pts, 1.8, 0.5 + 0.5 * rage)
	# Œil-cœur : paupières d'écorce ; en phase 5 le pivot s'ouvre en lèvres de bois sur le cœur.
	var c := Vector2(2, -92)
	var open := [0.25, 0.8, 1.0][pose] as float
	if rage > 0.0:
		var slit := Ink.lumpy(c, 26.0, 34.0, 22, 0.12, 6.0)
		Ink.halo(ci, xf * c, 42.0 * xf.get_scale().x, Art.bc("braise"), 0.8)
		Ink.flat(ci, xf, slit, Art.bc("ronge"), 2.4)
		Ink.ember(ci, xf, Ink.lumpy(c, 16.0, 22.0, 20, 0.15, 5.0), 0.3)
		for k in 6:
			var a := TAU * k / 6.0
			Ink.brush(ci, xf, PackedVector2Array([c + Vector2(cos(a) * 26.0, sin(a) * 34.0), c + Vector2(cos(a) * 12.0, sin(a) * 16.0)]), 3.0, bois["ombre"], 1.0, 0.0)
	var lid := Ink.oval(c, 20.0, 13.0 * open + 2.0, 22)
	Ink.part(ci, xf, Ink.oval(c, 26.0, 18.0, 22), bois, 2.4, 1.0, 0.0)
	Ink.flat(ci, xf, lid, Art.bc("ronge"), 1.6)
	Ink.ember(ci, xf, Ink.oval(c, 9.0, 9.0 * open + 0.8, 16), 0.2 + 0.4 * open)
	Ink.flat(ci, xf, Ink.oval(c, 2.4, 7.0 * open + 0.4, 10), Art.bc("ronge"))


## Un bras-racine et le motif de sa vraie forme au bout.
static func _arm(ci: CanvasItem, xf: Transform2D, i: int, sh: Vector2, pose: int, t: float, bois: Dictionary) -> void:
	var side := -1.0 if sh.x < 0 else 1.0
	var row := i / 2
	var rest_tip := Vector2(side * (52.0 + 6.0 * row), sh.y + 46.0 + 6.0 * row)
	var reach := [[Vector2(-116, -164), Vector2(116, -158)], [Vector2(-126, -116), Vector2(134, -86)], [Vector2(-106, -40), Vector2(112, -30)]]
	var hi := [[Vector2(-100, -176), Vector2(96, -192)], [Vector2(-124, -158), Vector2(136, -116)], [Vector2(-120, -100), Vector2(120, -96)]]
	var tip: Vector2 = rest_tip
	if pose == 1:
		tip = reach[row][0 if side < 0 else 1]
	elif pose == 2:
		tip = hi[row][0 if side < 0 else 1]
	tip += Vector2(0, 3.0 * sin(t * 1.3 + i))
	var mid := sh.lerp(tip, 0.5) + Vector2(side * 10.0, -24.0 if pose > 0 else 14.0)
	var pts := PackedVector2Array()
	for k in 9:
		var u := k / 8.0
		pts.append(sh.lerp(mid, u).lerp(mid.lerp(tip, u), u))
	var w := 12.0 - row * 1.5
	Ink.brush(ci, xf, pts, w + 3.0, Ink.encre(), 1.0, 0.3)
	Ink.brush(ci, xf, pts, w, bois["clair"], 1.0, 0.3)
	Ink.brush(ci, xf, pts, w * 0.35, Color(bois["reflet"], 0.6), 0.5, 0.5)
	var dir := (pts[8] - pts[6]).normalized()
	var a := dir.angle()
	var big := 0.7 if pose == 0 else 1.0
	match ARMS[i]:
		"fils":
			# Petit Mycélium : nœud de fils, polypores, cinq doigts de fils qui saisissent.
			Ink.part(ci, xf, Ink.lumpy(tip, 11.0 * big, 10.0 * big, 18, 0.2, 6.0, i), D.pal(1, "chair"), 1.8, 1.0, 0.4)
			for k in 2:
				var c := tip + Vector2(-8.0 + 16.0 * k, -4.0 + 6.0 * k) * big
				Ink.part(ci, xf, Ink.leaf(c, PI + PI * k + 0.2, 12.0 * big, 7.0 * big), D.pal(1, "chapeau"), 1.2, 1.0, 0.0)
			for k in 5:
				var fa := a + (k - 2) * 0.38
				var q := tip + Vector2.from_angle(fa) * 34.0 * big
				var q2 := q + Vector2.from_angle(fa + 0.6 * (k - 2) * 0.3 + 0.5) * 10.0 * big
				D.hypha(ci, xf, tip, q, 3.0, D.c(1, "fil"), 4.0, k)
				Ink.brush(ci, xf, PackedVector2Array([q, q2]), 2.0, D.c(1, "fil"), 1.0, 0.0)
			D.eye(ci, xf, tip + Vector2(0, 2), 2.6 * big, 0.3 + 0.6 * float(pose > 0), 0.4)
		"verre":
			# Petite Nymphe : corps doré et ailes de verre ocellées, posés au bout du bras.
			var nx := Transform2D(a + PI * 0.5, Vector2(0.5, 0.5) * big, 0.0, tip + dir * 14.0)
			Nymphe._wing(ci, xf, nx, -1.0, 1.0 if pose > 0 else 0.6, t, true, float(pose == 2))
			Nymphe._wing(ci, xf, nx, 1.0, 1.0 if pose > 0 else 0.6, t, true, float(pose == 2))
			Nymphe._body(ci, xf, nx, t, 0.4 + 0.6 * float(pose > 0))
			if pose > 0:
				D.ray(ci, xf, tip + dir * 30.0, a + 0.3, 60.0, 10.0, D.c(1, "or"), 0.6)
		"ronce":
			# Tête du Rhizome, cou annelé épineux.
			var neck := PackedVector2Array()
			for k in 4:
				neck.append(pts[5 + k])
			D.coil(ci, xf, neck, 6.0, 7.0, Rhizome.flesh(float(pose == 2)), D.c(2, "cendre"))
			Rhizome._head(ci, xf, tip + dir * 12.0, a, 0.2 + 0.8 * float(pose > 0), 0.8 * big, t, float(pose == 2))
		"plume":
			# Aile brûlée du Harfang terré, tiges noires et lambeaux, souffle de cendre.
			var sc := 0.62 * big
			var s := signf(dir.x) if absf(dir.x) > 0.1 else side
			var hx := Transform2D(0.0, Vector2(sc, sc), 0.0, tip - Vector2(s * 22.0, -70.0) * sc)
			Harfang._wing(ci, xf, hx, s, 0.3 + 0.7 * float(pose > 0), t, float(pose == 2))
			if pose > 0:
				D.ash_flakes(ci, xf, tip + dir * 20.0, dir * 60.0, 0.4, 24, t, 2.0, D.c(2, "cendre"), 0.9)
		"eau":
			# Racine qui pompe : gorgées le long du bras, bulbe veiné, radicelles et jet.
			for k in 3:
				var u := fposmod(t * 0.45 + k / 3.0, 1.0)
				var q := pts[int(u * 7.0)]
				Ink.part(ci, xf, Ink.oval(q, w * 0.75, w * 0.65, 12), bois, 1.4, 1.0, 0.6)
				Ink.flat(ci, xf, Ink.oval(q + Vector2(-1, -1), w * 0.3, w * 0.22, 8), Color(D.c(3, "veine"), 0.8))
			Ink.part(ci, xf, Ink.lumpy(tip, 13.0 * big, 10.0 * big, 16, 0.15, 5.0), D.pal(3, "bois"), 1.8, 1.0, 0.8)
			for k in 3:
				var v := PackedVector2Array([tip + Vector2(-6 + k * 6, -4) * big, tip + Vector2(-4 + k * 4, 4) * big])
				Ink.brush(ci, xf, v, 2.0, D.c(3, "veine"))
			for k in 4:
				var fa := a + (k - 1.5) * 0.4
				Ink.brush(ci, xf, PackedVector2Array([tip, tip + Vector2.from_angle(fa) * 16.0 * big, tip + Vector2.from_angle(fa + 0.3) * 24.0 * big]), 2.2, D.c(3, "bois_ombre"), 1.0, 0.0)
			if pose > 0:
				D.jet(ci, xf, tip, a, 60.0, 2.4, t, 3, 1.0)
		"pierre":
			for k in 3:
				D.rock(ci, xf, pts[4 + k], w * 0.8, w * 0.6, k * 1.3, D.pal(3, "roche"), 1.4)
			Ink.part(ci, xf, Ink.lumpy(tip + dir * 10.0, 22.0 * big, 18.0 * big, 14, 0.15, 4.0), D.pal(3, "roche"), 2.4, 1.0, 0.4)
			if pose == 2:
				D.crack(ci, xf, PackedVector2Array([tip + dir * 2.0, tip + dir * 12.0 + dir.orthogonal() * 4.0, tip + dir * 22.0]), 1.4, 1.0)
			for k in 4:
				D.rock(ci, xf, tip + dir * (10.0 + 16.0 * big) + dir.orthogonal() * (k - 1.5) * 9.0 * big, 6.0 * big, 5.0 * big, k, D.pal(3, "roche"), 1.4)
