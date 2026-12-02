## La Nymphe (vraie forme de la Phalène de verre, gardienne de l'étage I « L'humus », planche D du
## jalon 15) : une chrysalide de verre plantée dans la soie, qui éclot. Dedans, la nymphe dorée, repliée ;
## au geste la coque se fend et les ailes froissées s'ouvrent en renvoyant la lumière en rayons ;
## en phase 5 elle plane au-dessus de la coque vide, quatre ailes de verre ocellées de braise.
## Pose (o) : t, pose (0 repos, 1 geste, 2 phase 5), flip ; layer « live » : rien (boss_nymphe.gd cuit tout).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

const HEIGHT := 175.0


static func glass(a := 0.8) -> Dictionary:
	return {"clair": Color(D.c(1, "verre"), a), "ombre": Color(D.c(1, "verre_ombre"), a), "reflet": D.c(1, "verre_reflet")}


static func gold() -> Dictionary:
	return {"clair": Art.bc("aube", "clair"), "ombre": Art.bc("aube", "ombre"), "reflet": Art.bc("aube", "reflet")}


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	# En jeu (boss_nymphe.gd) tout est cuit : rien dans la couche « live ».
	if o.get("layer", "all") == "live":
		return
	var t: float = o.get("t", 0.0)
	var pose: int = o.get("pose", 0)
	var xf := Ink.frame(feet, h, o.get("flip", false))
	var lueur := D.c(1, "or")
	Ink.ground_shadow(ci, xf, Vector2(3, 0), 56.0 + 12.0 * pose)
	# Lit de soie : fils blancs qui ancrent la coque au sol.
	for i in 9:
		var a := PI * (i / 8.0)
		var p := Vector2(cos(a) * 66.0, -sin(a) * 4.0 + 6.0)
		D.hypha(ci, xf, Vector2(cos(a) * 16.0, -18.0), p, 2.2, Color(D.c(1, "fil"), 0.8), 3.0, i)
	# Lumière au sol renvoyée par le verre.
	if not Ink.mono:
		for i in 3:
			ci.draw_colored_polygon(xf * Ink.oval(Vector2(-30 + i * 34, 10), 12.0 + pose * 4, 4.0, 16), Color(lueur, 0.10 + 0.05 * pose))
	if pose == 0:
		_shell(ci, xf, t, 0.0)
		_rays(ci, xf, Vector2(-10, -60), t, 2, 0.4)
	elif pose == 1:
		_shell(ci, xf, t, 1.0)
		var bx := Transform2D(-0.08, Vector2(1.35, 1.35), 0.0, Vector2(2, -112))
		_wing(ci, xf, bx, -1.0, 0.55, t, false, 0.4)
		_wing(ci, xf, bx, 1.0, 0.55, t, false, 0.4)
		_body(ci, xf, bx, t, 0.7)
		_rays(ci, xf, Vector2(0, -80), t, 4, 0.6)
	else:
		# La coque vide, fendue, éclats en orbite ; la nymphe plane au-dessus.
		_shell(ci, xf, t, 2.0)
		var hover := -126.0 + 3.0 * sin(t * 2.0)
		var bx := Transform2D(0.0, Vector2(1.25, 1.25), 0.0, Vector2(0, hover))
		Ink.halo(ci, xf * bx.origin, 90.0 * xf.get_scale().x, lueur, 1.0)
		_wing(ci, xf, bx, -1.0, 1.0, t, true, 1.0)
		_wing(ci, xf, bx, 1.0, 1.0, t, true, 1.0)
		_wing(ci, xf, bx, -1.0, 1.0, t, false, 1.0)
		_wing(ci, xf, bx, 1.0, 1.0, t, false, 1.0)
		_body(ci, xf, bx, t, 1.0)
		_rays(ci, xf, bx.origin + Vector2(0, 10), t, 6, 0.7)
		for i in 9:
			var a := TAU * i / 9.0 + t * 0.4
			D.shard(ci, xf, bx.origin + Vector2(cos(a) * 92.0, sin(a) * 40.0 + 20.0), 7.0 + 3.0 * (i % 3), a * 1.7, 1, 0.9)


## Coque de verre en fuseau à facettes ; crack 0 (entière), 1 (fendue au sommet), 2 (vide, éclatée).
static func _shell(ci: CanvasItem, xf: Transform2D, t: float, crack: float) -> void:
	var top := -150.0 if crack < 2.0 else -112.0
	var pts := PackedVector2Array()
	for i in 17:
		var u := i / 16.0
		var y := lerpf(-6.0, top, u)
		var w := 44.0 * sin(PI * pow(u, 0.8)) + 6.0
		pts.append(Vector2(-w + 3.0 * sin(u * 9.0), y))
	for i in range(16, -1, -1):
		var u := i / 16.0
		var y := lerpf(-6.0, top, u)
		var w := 44.0 * sin(PI * pow(u, 0.8)) + 6.0
		pts.append(Vector2(w * 1.05 + 2.0 * sin(u * 7.0), y))
	if crack >= 1.0:
		# Bord déchiqueté : on garde le bas, dents de verre au sommet.
		var cut := -96.0 if crack < 2.0 else -80.0
		var kept := PackedVector2Array()
		for q in pts:
			kept.append(Vector2(q.x, maxf(q.y, cut + 9.0 * sin(q.x * 0.55) - 6.0 * absf(sin(q.x * 0.21)))))
		pts = kept
	# Nymphe repliée vue au travers (repos seulement).
	if crack == 0.0:
		Ink.part(ci, xf, pts, glass(0.55), 2.4, 1.0, 0.0)
		var lueur := D.c(1, "or")
		Ink.halo(ci, xf * Vector2(0, -80), 52.0 * xf.get_scale().x, lueur, 0.8 + 0.2 * sin(t * 2.0))
		var fold := Ink.oval(Vector2(2, -80), 20.0, 56.0, 22)
		Ink.fill_world(ci, xf * fold, {"clair": Color(Art.bc("aube", "clair"), 0.6), "ombre": Color(Art.bc("aube", "ombre"), 0.6)}, 1.0, 0.0)
		for k in 6:
			Ink.brush(ci, xf, PackedVector2Array([Vector2(-17, -44 - k * 12.0), Vector2(2, -49 - k * 12.0), Vector2(19, -44 - k * 12.0)]), 1.2, Color(Art.bc("aube", "ombre"), 0.7))
		D.eye(ci, xf, Vector2(-5, -124), 3.2, 0.2, 0.4)
		D.eye(ci, xf, Vector2(9, -124), 3.2, 0.2, 0.4)
	else:
		Ink.part(ci, xf, pts, glass(0.7), 2.4, 1.0, 0.0)
	# Facettes (arêtes claires) et nervures d'or.
	for k in 5:
		var x := -30.0 + k * 15.0
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x * 0.5, -10), Vector2(x, -60), Vector2(x * 0.6, -104 if crack < 1.0 else -86)]), 1.2, Color(1, 1, 1, 0.65))
	for k in 4:
		var y := -26.0 - k * 26.0
		if crack >= 1.0 and y < -88.0:
			continue
		Ink.brush(ci, xf, PackedVector2Array([Vector2(-40 + k * 4, y + 5), Vector2(0, y - 4), Vector2(42 - k * 4, y + 4)]), 1.6, Color(D.c(1, "or"), 0.85))
	if crack >= 1.0:
		for k in 4:
			D.shard(ci, xf, Vector2(-62 + k * 40.0, 4.0 - (k % 2) * 6.0), 8.0, k * 1.3, 1, 1.0)


## Corps de la nymphe : abdomen annelé d'or, thorax velu, tête aux yeux de braise, antennes plumeuses.
static func _body(ci: CanvasItem, xf: Transform2D, bx: Transform2D, t: float, open: float) -> void:
	var g := gold()
	for k in 5:
		var y := 18.0 + k * 9.0
		Ink.part(ci, xf, bx * Ink.oval(Vector2(0, y), 11.0 - k * 1.6, 6.0, 16), g, 1.8, 1.0, 0.4)
	Ink.part(ci, xf, bx * Ink.lumpy(Vector2(0, 2), 15.0, 14.0, 20, 0.12, 8.0), {"clair": Art.bc("aube", "reflet"), "ombre": Art.bc("aube", "clair"), "reflet": Color.WHITE}, 2.0)
	var head := bx * Ink.oval(Vector2(0, -18), 10.0, 9.0, 18)
	Ink.part(ci, xf, head, g, 2.0)
	D.eye(ci, xf, bx * Vector2(-4.5, -19), 2.6, open, 0.2 + 0.2 * open)
	D.eye(ci, xf, bx * Vector2(4.5, -19), 2.6, open, 0.2 + 0.2 * open)
	for s in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 7:
			var u := i / 6.0
			pts.append(Vector2(s * (3.0 + 16.0 * u + 4.0 * u * u), -26.0 - 22.0 * u + 6.0 * u * u + sin(t * 2.0 + u * 3.0) * 1.5))
		Ink.brush(ci, xf, bx * pts, 1.6, Ink.encre())
		for i in range(1, 7):
			var p: Vector2 = pts[i]
			Ink.brush(ci, xf, bx * PackedVector2Array([p, p + Vector2(s * 3.0, -4.0)]), 1.0, Art.bc("aube", "ombre"))
	# Pattes repliées.
	for k in 3:
		for s in [-1.0, 1.0]:
			Ink.brush(ci, xf, bx * PackedVector2Array([Vector2(s * 8, 4 + k * 5), Vector2(s * 16, 10 + k * 6), Vector2(s * 13, 18 + k * 6)]), 1.6, Ink.encre())


## Aile de verre : side -1 gauche, 1 droite ; open 0 → 1 ; fore : aile de devant (haute) ou de derrière.
static func _wing(ci: CanvasItem, xf: Transform2D, bx: Transform2D, side: float, open: float, t: float, fore: bool, rage: float) -> void:
	var sh := Vector2(side * 9.0, 0.0 if fore else 8.0)
	var l := (96.0 if fore else 70.0) * lerpf(0.45, 1.0, open)
	var a0 := (-0.55 if fore else 0.45) + 0.06 * sin(t * 3.0)
	var crumple := 1.0 - open
	var pts := PackedVector2Array()
	pts.append(sh)
	for i in 9:
		var u := i / 8.0
		var ang := a0 + lerpf(-0.5, 0.5, u)
		var prof := (0.45 + 0.55 * sin(PI * pow(u, 0.6))) if fore else (0.7 + 0.3 * sin(PI * u))
		var r := l * prof * (1.0 - 0.25 * crumple * absf(sin(u * 11.0)))
		pts.append(sh + Vector2(cos(ang) * side, sin(ang)) * r)
	var wp := glass(0.55 + 0.15 * open)
	Ink.part(ci, xf, bx * pts, wp, 1.6, 1.0, 1.0)
	# Nervures d'or, et ocelle de braise (phase 5).
	for i in 5:
		var u := (i + 0.5) / 5.0
		var ang := a0 + lerpf(-0.6, 0.6, u)
		var tip := sh + Vector2(cos(ang) * side, sin(ang)) * l * 0.85
		Ink.brush(ci, xf, bx * PackedVector2Array([sh, sh.lerp(tip, 0.5) + Vector2(0, 3), tip]), 1.0, Color(D.c(1, "or"), 0.9))
	if open > 0.9:
		var ocp := sh + Vector2(cos(a0) * side, sin(a0)) * l * 0.62
		Ink.part(ci, xf, bx * Ink.oval(ocp, 10.0, 8.0, 18), {"clair": Art.bc("aube", "clair"), "ombre": Art.bc("aube", "ombre")}, 1.4)
		D.eye(ci, xf, bx * ocp, 5.5, 0.9, rage)
	D.ray(ci, xf, bx * (sh + Vector2(cos(a0) * side, sin(a0)) * l * 0.7), a0 * side + (PI if side < 0 else 0.0) + 0.6 * side, 70.0 * open, 8.0, Color(1, 1, 1), 0.35 * open)


## Rayons renvoyés par le verre (attaque de lumière) : n fuseaux depuis p.
static func _rays(ci: CanvasItem, xf: Transform2D, p: Vector2, t: float, n: int, k: float) -> void:
	for i in n:
		var a := PI * 0.15 + PI * 0.7 * (i + 0.5) / n + 0.05 * sin(t + i)
		D.ray(ci, xf, p, a, 90.0 + 30.0 * (i % 2), 10.0 + 4.0 * (i % 3), D.c(1, "or").lerp(Color.WHITE, 0.5), k)
