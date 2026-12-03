## Le Mycélium (vraie forme de l'Amanite-Mère, gardien de l'étage I « L'humus », planche D du jalon 15) :
## l'arène est son corps. Un réseau de fils blancs couvre le sol, un anneau de chapeaux pousse au bord,
## au centre le cœur fructifère (chapeau plissé, lames qui couvent, grappe d'yeux) sort de l'humus.
## Pose (o) : t, pose (0 repos, 1 geste, 2 phase 5), flip ; en jeu (boss_mycelium.gd) « ring » = false : le
## réseau et l'anneau de chapeaux sont des objets de l'arène (cap()), seul le cœur est dessiné ici, et
## « layer » = « live » ne dessine rien (tout est cuit). Dessin statique : même pose, même dessin.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

## 100 unités en px du jeu : le cœur culmine ~200 px, l'anneau couvre ~460 px de large.
const HEIGHT := 200.0
const RING_RX := 122.0
const RING_RY := 44.0
const CAPS := 11


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	if o.get("layer", "all") == "live":
		return
	var t: float = o.get("t", 0.0)
	var pose: int = o.get("pose", 0)
	var xf := Ink.frame(feet, h, o.get("flip", false))
	var rage := 1.0 if pose == 2 else 0.0
	var grip := 1.0 if pose == 1 else 0.0
	var fil := D.c(1, "fil")
	if not o.get("ring", true):
		if pose >= 1:
			for j in 3:
				var b := Vector2((j - 1) * 70.0, 18.0 + absf(j - 1) * -8.0)
				_strand(ci, xf, b, -PI * 0.5 + (j - 1) * 0.5 - 0.15 * grip, 70.0 + 20.0 * rage, t + j, fil, rage)
		_heart(ci, xf, t, pose)
		return
	# Tapis : humus plus clair sous le réseau.
	Ink.flat(ci, xf, Ink.lumpy(Vector2(0, 2), RING_RX * 1.12, RING_RY * 1.15, 40, 0.06, 9.0), D.c(1, "sol_clair"))
	# Réseau : des fils du cœur vers chaque chapeau, puis des fils entre chapeaux, des nœuds.
	var rng := RandomNumberGenerator.new()
	rng.seed = 151
	for i in CAPS:
		var a := TAU * i / CAPS + 0.2
		var p := Vector2(cos(a) * RING_RX, sin(a) * RING_RY)
		var col := fil if rage == 0.0 else fil.lerp(Art.bc("braise"), 0.25)
		D.hypha(ci, xf, Vector2(0, 0), p, 2.6 + grip * 0.8, Color(col, 0.85), 6.0 - grip * 5.0, i)
		var q := Vector2(cos(a + TAU / CAPS) * RING_RX, sin(a + TAU / CAPS) * RING_RY)
		D.hypha(ci, xf, p, q, 1.4, Color(fil, 0.55), 5.0, i * 2.0)
		for j in 3:
			var u := rng.randf_range(0.2, 0.9)
			var m := p * u + Vector2(rng.randf_range(-12, 12), rng.randf_range(-5, 5))
			D.hypha(ci, xf, m, m + Vector2(rng.randf_range(-26, 26), rng.randf_range(-10, 10)), 1.0, Color(fil, 0.5), 3.0, j)
			if rage > 0.0 and j == 0:
				D.crack(ci, xf, PackedVector2Array([m, m.lerp(p, 0.3)]), 1.2, 0.8)
	# Nœuds du réseau (petites boules de mycélium) qui battent.
	for i in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.25, 0.85)
		var p := Vector2(cos(a) * RING_RX * r, sin(a) * RING_RY * r)
		Ink.part(ci, xf, Ink.lumpy(p, 3.2, 2.2, 10, 0.2, 4.0, i), D.pal(1, "chair"), 1.0, 1.0, 0.3)
	# Chapeaux de l'anneau, de l'arrière vers l'avant (les chapeaux de derrière sous le cœur).
	var order := []
	for i in CAPS:
		order.append(i)
	order.sort_custom(func(a_, b_): return sin(TAU * a_ / CAPS + 0.2) < sin(TAU * b_ / CAPS + 0.2))
	for i: int in order:
		var a := TAU * i / CAPS + 0.2
		if sin(a) < -0.15:
			_ring_cap(ci, xf, i, a, t, pose)
	# Tentacules de fils qui sortent de terre et saisissent (geste) ou montent en rideau (phase 5).
	if pose >= 1:
		for j in 3:
			var b := Vector2((j - 1) * 70.0, 18.0 + absf(j - 1) * -8.0)
			_strand(ci, xf, b, -PI * 0.5 + (j - 1) * 0.5 - 0.15 * grip, 70.0 + 20.0 * rage, t + j, fil, rage)
	_heart(ci, xf, t, pose)
	for i: int in order:
		var a := TAU * i / CAPS + 0.2
		if sin(a) >= -0.15:
			_ring_cap(ci, xf, i, a, t, pose)
	# Spores : nuage pâle qui monte (geste, phase 5).
	if pose >= 1 and not Ink.mono:
		var sp := D.c(1, "brume")
		for i in 26:
			var u := fposmod(i * 0.137 + t * 0.2, 1.0)
			var x := (fposmod(i * 0.618, 1.0) * 2.0 - 1.0) * (40.0 + 80.0 * u)
			ci.draw_circle(xf * Vector2(x, -70.0 - 60.0 * u), (1.0 + 2.2 * u) * xf.get_scale().x, Color(sp, 0.55 * (1.0 - u)))


## Chapeau de l'anneau : pied blanc, chapeau violet sombre, œil sous le chapeau (s'ouvre en phase 5),
## penché vers le centre pendant le geste.
static func _ring_cap(ci: CanvasItem, xf: Transform2D, i: int, a: float, t: float, pose: int) -> void:
	var p := Vector2(cos(a) * RING_RX, sin(a) * RING_RY)
	var sz := 0.75 + 0.35 * fposmod(i * 0.43, 1.0) + 0.15 * sin(a)
	var lean := -cos(a) * (0.45 if pose == 1 else 0.08) + 0.05 * sin(t * 1.3 + i)
	cap(ci, xf, p, sz, lean, pose)


## Un chapeau du réseau en p (repère de xf) : taille sz, penché de lean (radians), pose 0, 1 (dressé)
## ou 2 (œil ouvert, braise) ; glow (0 → 1) : lames qui s'allument (chapeau frappable en jeu).
static func cap(ci: CanvasItem, xf: Transform2D, p: Vector2, sz: float, lean: float, pose: int, glow := 0.0) -> void:
	var hgt := 26.0 * sz * (1.25 if pose == 1 else 1.0)
	var top := p + Vector2(sin(lean), -cos(lean)) * hgt
	Ink.ground_shadow(ci, xf, p + Vector2(2, 0), 9.0 * sz)
	var stem := PackedVector2Array([p + Vector2(-4.5 * sz, 0), p.lerp(top, 0.5) + Vector2(-3.2 * sz, 0), top + Vector2(-2.6 * sz, 0), top + Vector2(2.6 * sz, 0), p.lerp(top, 0.5) + Vector2(3.2 * sz, 0), p + Vector2(4.5 * sz, 0)])
	Ink.part(ci, xf, stem, D.pal(1, "chair"), 1.6)
	if pose == 2:
		D.eye(ci, xf, p.lerp(top, 0.62), 3.0 * sz, 0.9, 0.9)
	var cap := PackedVector2Array()
	for k in 13:
		var u := k / 12.0
		var ang := PI + PI * u
		cap.append(top + Vector2(cos(ang) * 14.0 * sz, sin(ang) * 9.0 * sz).rotated(lean))
	cap.append(top + Vector2(10.0 * sz, 2.5 * sz).rotated(lean))
	cap.append(top + Vector2(-10.0 * sz, 2.5 * sz).rotated(lean))
	var cp := D.pal(1, "chapeau")
	if pose == 2:
		cp = {"clair": cp["clair"].lerp(Art.bc("braise"), 0.15), "ombre": cp["ombre"], "reflet": cp["reflet"]}
	Ink.part(ci, xf, cap, cp, 1.8)
	# Lames : un trait ocre sous le bord (luisent au geste).
	var lame := D.c(1, "lame") if pose == 0 else Art.bc("braise_coeur")
	if glow > 0.0:
		lame = lame.lerp(D.c(1, "or").lightened(0.3), glow)
	Ink.brush(ci, xf, PackedVector2Array([top + Vector2(-11 * sz, 1.5 * sz).rotated(lean), top + Vector2(11 * sz, 1.5 * sz).rotated(lean)]), (1.6 + 1.6 * glow) * sz, lame)
	for k in 3:
		var d := top + Vector2((k - 1) * 6.0 * sz, -5.5 * sz).rotated(lean)
		Ink.flat(ci, xf, Ink.oval(d, 1.6 * sz, 1.1 * sz, 8), D.c(1, "chair"))


## Fil qui sort de terre en vrille, au bout une main de fils (trois doigts).
static func _strand(ci: CanvasItem, xf: Transform2D, b: Vector2, a: float, l: float, t: float, fil: Color, rage: float) -> void:
	var pts := PackedVector2Array()
	var p := b
	var ang := a
	for i in 9:
		pts.append(p)
		ang += 0.12 * sin(t * 1.7 + i * 0.8)
		p += Vector2.from_angle(ang) * l / 8.0
	Ink.brush(ci, xf, pts, 7.0, Ink.encre(), 1.0, 0.0)
	Ink.brush(ci, xf, pts, 5.0, fil, 1.0, 0.0)
	for k in 3:
		var tip := pts[8]
		var fa := ang + (k - 1) * 0.55
		Ink.brush(ci, xf, PackedVector2Array([tip, tip + Vector2.from_angle(fa) * 9.0, tip + Vector2.from_angle(fa + 0.5) * 15.0]), 2.4, fil, 1.0, 0.0)
	Ink.flat(ci, xf, Ink.oval(b, 8.0, 3.0, 12), D.c(1, "tache"))
	if rage > 0.0:
		Ink.sparks(ci, xf, pts[8], Vector2(0, -1), 3, t, 1.4, 0.8)


## Le cœur fructifère : morille-amanite plissée sur un pied large, lames qui couvent, grappe d'yeux.
static func _heart(ci: CanvasItem, xf: Transform2D, t: float, pose: int) -> void:
	var lift: float = [0.0, 14.0, 22.0][pose]
	var breathe := 1.0 + 0.02 * sin(t * 1.6)
	Ink.ground_shadow(ci, xf, Vector2(4, 0), 46.0)
	# Bourrelet d'humus soulevé.
	Ink.part(ci, xf, Ink.lumpy(Vector2(0, 2), 44.0, 13.0, 22, 0.18, 7.0), {"clair": D.c(1, "sol_clair").lightened(0.15), "ombre": D.c(1, "tache")}, 2.0, 1.0, 0.0)
	# Pied fibreux, large, enraciné de fils.
	var top := -42.0 - lift
	var stem := PackedVector2Array([Vector2(-30, 0), Vector2(-22, -14), Vector2(-17, top + 10), Vector2(-20, top), Vector2(20, top), Vector2(18, top + 10), Vector2(24, -14), Vector2(32, 0), Vector2(0, 6)])
	Ink.part(ci, xf, stem, D.pal(1, "chair"), 2.6)
	for k in 6:
		var x := -18.0 + k * 7.2
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x * 1.2, -2), Vector2(x, -22), Vector2(x * 0.9, top + 6)]), 1.1, D.c(1, "chair_ombre"))
	# Visage : grappe d'yeux de braise sur le pied (2 au repos, 5 au geste, 9 en phase 5).
	var eyes := [[Vector2(-8, top + 18), 4.5], [Vector2(7, top + 16), 5.2]]
	if pose >= 1:
		eyes += [[Vector2(-1, top + 28), 3.6], [Vector2(-14, top + 30), 2.8], [Vector2(13, top + 29), 3.0]]
	if pose == 2:
		eyes += [[Vector2(-4, top + 40), 2.6], [Vector2(9, top + 40), 2.4], [Vector2(-18, top + 20), 2.2], [Vector2(18, top + 20), 2.2]]
	for e: Array in eyes:
		D.eye(ci, xf, e[0], e[1], 0.15 if pose == 0 else 0.85, 0.3 + 0.35 * pose)
	# Bouche de lames au geste.
	if pose >= 1:
		Ink.flat(ci, xf, Ink.oval(Vector2(1, top + 40 + (6 if pose == 2 else 0)), 7.0, 3.0 + 2.0 * pose, 14), Ink.encre())
		for k in 5:
			Ink.brush(ci, xf, PackedVector2Array([Vector2(-5 + k * 2.5, top + 37 + 3 * pose), Vector2(-5 + k * 2.5, top + 43 + 3 * pose)]), 0.9, D.c(1, "lame"))
	# Sommet : nœud de fils couvert de polypores ; s'ouvre en couronne en phase 5.
	var cen := Vector2(2, top - 22.0 * breathe)
	if pose < 2:
		# Nœud de mycélium (et non plus un chapeau d'amanite) : une masse de fils blancs serrés qui
		# continue le pied, couverte de chapeaux en console (polypores) étagés, lames qui couvent dessous,
		# une touffe de petits chapeaux au sommet.
		cen += Vector2(0, -16)
		var knot := Ink.lumpy(cen + Vector2(0, -4), 34.0 * breathe, 34.0 * breathe, 30, 0.16, 7.0, 0.3)
		Ink.part(ci, xf, knot, {"clair": D.c(1, "chair"), "ombre": D.c(1, "chair_ombre").lerp(D.c(1, "lame"), 0.3), "reflet": D.c(1, "chair_reflet")}, 2.8, 0.8, 0.6)
		var rng := RandomNumberGenerator.new()
		rng.seed = 33
		for k in 22:
			var p := cen + Vector2(rng.randf_range(-28, 28), rng.randf_range(-32, 22))
			var q := p + Vector2(rng.randf_range(-16, 16), rng.randf_range(-10, 10))
			D.hypha(ci, xf, p, q, 1.0, D.c(1, "chair_ombre"), 2.0, k)
		var glow := 0.25 + 0.6 * pose
		var shelves := [[Vector2(-30, 14), -1.0, 1.0], [Vector2(30, 6), 1.0, 0.95], [Vector2(-26, -14), -1.0, 0.8], [Vector2(28, -22), 1.0, 0.75], [Vector2(-14, -36), -1.0, 0.6], [Vector2(16, -42), 1.0, 0.55]]
		for sh: Array in shelves:
			var c: Vector2 = cen + sh[0]
			var side: float = sh[1]
			var sz: float = sh[2] * (1.0 + 0.15 * pose)
			var shelf := PackedVector2Array()
			for k in 13:
				var u := k / 12.0
				var ang := PI + PI * u
				shelf.append(c + Vector2(side * (cos(ang) * 0.5 + 0.5) * 34.0 * sz, sin(ang) * 11.0 * sz))
			shelf.append(c + Vector2(side * 30.0 * sz, 4.0 * sz))
			shelf.append(c + Vector2(0, 5.0 * sz))
			Ink.part(ci, xf, shelf, D.pal(1, "chapeau"), 2.0, 1.0, 0.5)
			# Bandes de croissance et lames dessous.
			for k in 2:
				var r := 0.45 + k * 0.25
				Ink.brush(ci, xf, PackedVector2Array([c + Vector2(side * 4.0, -2.0), c + Vector2(side * 17.0 * sz, -9.0 * sz * r), c + Vector2(side * 32.0 * sz * r, -1.0)]), 1.0, D.c(1, "chapeau_reflet"))
			Ink.brush(ci, xf, PackedVector2Array([c + Vector2(side * 2.0, 4.0 * sz), c + Vector2(side * 16.0 * sz, 6.0 * sz), c + Vector2(side * 30.0 * sz, 4.0 * sz)]), 3.0 * sz, D.c(1, "lame").lerp(Art.bc("braise"), glow * 0.7), 0.3, 0.3)
		# Touffe de petits chapeaux au sommet, qui se dressent au geste.
		for k in 5:
			var b := cen + Vector2(-12 + k * 6.0, -40.0 + absf(k - 2) * 3.0)
			var tip := b + Vector2((k - 2) * 2.5, -10.0 - 4.0 * pose - 3.0 * float(k % 2))
			Ink.brush(ci, xf, PackedVector2Array([b, tip]), 2.2, D.c(1, "chair"), 1.0, 1.0)
			Ink.part(ci, xf, Ink.oval(tip, 4.5, 3.0, 12), D.pal(1, "chapeau"), 1.2, 1.0, 0.0)
		if pose == 1:
			for k in 3:
				D.ray(ci, xf, cen + Vector2((k - 1) * 30, 16), PI * 0.5 + (k - 1) * 0.3, 60.0, 14.0, Art.bc("braise"), 0.8)
	else:
		# Phase 5 : le nœud se déchire en sept lanières de fils levées (polypores aux flancs), le cœur de lames à nu, braise.
		Ink.halo(ci, xf * cen, 60.0 * xf.get_scale().x, Art.bc("braise"), 1.0)
		for k in 7:
			var a := -PI * 0.5 + (k - 3) * 0.42
			var base := cen + Vector2(cos(a) * 12.0, 8.0)
			var petal := Ink.leaf(base, a, 58.0 - absf(k - 3) * 6.0, 26.0, 0.08 * (k - 3))
			Ink.part(ci, xf, petal, D.pal(1, "chair"), 2.4)
			Ink.part(ci, xf, Ink.leaf(base + Vector2.from_angle(a) * 30.0, a + 0.9, 18.0, 8.0), D.pal(1, "chapeau"), 1.4, 1.0, 0.0)
			D.crack(ci, xf, PackedVector2Array([base + Vector2.from_angle(a) * 12.0, base + Vector2.from_angle(a + 0.05) * 32.0, base + Vector2.from_angle(a - 0.04) * 46.0]), 1.4, 0.9)
		var core := Ink.lumpy(cen + Vector2(0, 6), 24.0, 16.0, 24, 0.15, 10.0)
		Ink.part(ci, xf, core, {"clair": Art.bc("braise_coeur"), "ombre": D.c(1, "lame"), "reflet": Color.WHITE}, 2.2)
		for k in 9:
			var a := TAU * k / 9.0
			Ink.brush(ci, xf, PackedVector2Array([cen + Vector2(0, 6), cen + Vector2(0, 6) + Vector2(cos(a) * 22, sin(a) * 14)]), 1.2, D.c(1, "chapeau_ombre"))
		Ink.sparks(ci, xf, cen, Vector2(0, -1.4), 8, t, 2.0, 1.0)
