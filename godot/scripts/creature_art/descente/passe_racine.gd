## Passe-racine (étage II, les galeries), « Bestiaire d'herbier » : un Flétri fait des mêmes racines rousses que
## les portes qui ferment les galeries, tressées en un corps voûté qui marche sur un faisceau de radicelles.
## Mottes d'argile prises dans la tresse, une fente de braise au creux de la poitrine, une tête en nœud de
## bois fendue d'un seul œil de braise ; deux racines-fouets pendent jusqu'au sol. Né de la loi des murs
## (enemy_behaviors/rootwalker.gd) : il se fond dans une racine qui se ferme et ressort de l'autre côté.
## Fondu (pose « fondu ») : seul un nœud de racines dépasse, l'œil qui couve. Il ressort (« sort » de 1, dans
## la racine, à 0, dehors). Annonce : le fouet de devant se lève en arrière ; frappe : il claque en avant.
##
## Pose : t, walk, moving, k, state, strike, hit, look ; fondu (0/1), sort (0 → 1).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const R = preload("res://scripts/creature_art/racine/outils.gd")

## 100 unités en px du jeu : ~45 px de haut, un peu plus grand que le héros.
const HEIGHT := 56.0
const NECK := Vector2(2, -66)
const LOOKS := false
## Poses propres du comportement « rootwalker » (contrat moteur) : dans la racine, puis la sortie en 4 images.
const CUSTOM := {"fondu": 1, "sort": 4}


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var p := R.read(o)
	Ink.flash = p["hit"]
	var base := Ink.frame(feet, h, p["flip"])
	var fondu: float = o.get("fondu", 0.0)
	var sort: float = o.get("sort", 0.0)
	# À la cuisson, « fondu » vaut 1 pendant la cuisson de « sort » (contrat moteur) : « sort » passe avant.
	if sort > 0.0:
		_rising(ci, base, p, sort)
		return
	if fondu > 0.0:
		_knot(ci, base, p["t"], 1.0)
		return
	Ink.ground_shadow(ci, base, Vector2(0, 0), 30.0)
	_body(ci, base, p)


## Bois de racine (corps), racine sombre (le fond), argile (mottes).
static func pal(nom: String) -> Dictionary:
	var g := "galeries"
	match nom:
		"sombre":
			return {"clair": Art.etc(g, "racine"), "ombre": Art.etc(g, "racine_ombre"), "reflet": Art.etc(g, "racine_reflet")}
		"argile":
			return {"clair": Art.etc(g, "argile"), "ombre": Art.etc(g, "argile_ombre"), "reflet": Art.etc(g, "argile_clair")}
	var c := Art.etc(g, "racine_reflet").lerp(Art.etc(g, "chair"), 0.18)
	return {"clair": c, "ombre": Art.etc(g, "racine"), "reflet": Art.etc(g, "chair")}


## Une racine tressée de a à b (repère local), épaisseur w, ondulée.
static func _strand(ci: CanvasItem, xf: Transform2D, a: Vector2, b: Vector2, w: float, pal_: Dictionary, wave := 3.0, salt := 0.0) -> void:
	var pts := PackedVector2Array()
	var n := (b - a).normalized().orthogonal()
	for i in 7:
		var u := i / 6.0
		pts.append(a.lerp(b, u) + n * sin(u * PI * 1.6 + salt) * wave)
	Ink.brush(ci, xf, pts, w + 2.2, Ink.encre(), 0.3, 0.6)
	Ink.brush(ci, xf, pts, w, pal_["clair"], 0.3, 0.6)
	Ink.brush(ci, xf, pts, maxf(w * 0.3, 0.8), pal_["reflet"], 0.6, 0.8)


static func _body(ci: CanvasItem, base: Transform2D, p: Dictionary) -> void:
	var t: float = p["t"]
	var walk: float = p["walk"]
	var mv: float = p["mv"]
	var hit: float = p["hit"]
	var k: float = p["k"] if p["state"] == "windup" else 0.0
	var strike: float = p["strike"]
	var snap := 0.0 if strike < 0.0 else clampf(1.0 - strike, 0.0, 1.0)
	var recover: bool = p["state"] == "recover"
	var bob := -absf(sin(walk)) * 2.0 * mv + sin(t * TAU / 2.4) * 0.8
	var lean := 0.12 * mv - 0.18 * k + 0.22 * snap + 0.06 * hit
	var sq := Vector2(1.0 + 0.06 * hit, 1.0 - 0.08 * hit + 0.04 * k)
	var xf := base * Transform2D(lean, sq, 0.0, Vector2(0, bob))
	var wood := pal("bois")
	var dark := pal("sombre")
	# Fouet du fond : il traîne derrière.
	_whip(ci, xf, Vector2(-8, -62), PI * 0.52 + 0.08 * sin(t * 2.0 + 1.0), 40.0, dark, t, 0.0)
	# Faisceau de radicelles : les « pieds », qui avancent par vagues.
	for i in 5:
		var u := float(i) / 4.0
		var sw := sin(walk + i * 1.3) * 8.0 * mv
		var hip := Vector2(-9 + u * 18.0, -26)
		var foot := Vector2(-22 + u * 44.0 + sw, 0)
		_strand(ci, xf, hip, foot, 4.2, dark if i % 2 == 0 else wood, 2.5, i)
	# Tronc : une masse de racines (le fond), puis cinq racines tressées par-dessus, voûtées vers l'avant.
	var trunk := PackedVector2Array([Vector2(-14, -22), Vector2(-17, -40), Vector2(-12, -60), Vector2(0, -74), Vector2(16, -72),
		Vector2(20, -58), Vector2(15, -40), Vector2(13, -22)])
	Ink.part(ci, xf, trunk, dark, 2.4, 1.0, 0.3)
	for i in 5:
		var u := float(i) / 4.0
		var a := Vector2(-12 + u * 24.0, -22)
		var b := Vector2(-6 + u * 20.0, -72 + absf(u - 0.5) * 10.0)
		_strand(ci, xf, a, b, 6.4, wood, 4.5 * (1.0 if i % 2 == 0 else -1.0), i * 1.7)
	# Mottes d'argile prises dans la tresse.
	for q: Vector3 in [Vector3(-8, -40, 5.0), Vector3(10, -54, 4.0), Vector3(-2, -30, 3.5)]:
		Ink.part(ci, xf, Ink.lumpy(Vector2(q.x, q.y), q.z, q.z * 0.8, 10, 0.3, 3.0, q.x), pal("argile"), 1.2, 1.0, 0.3)
	# Fente de braise au creux de la poitrine.
	var crack := PackedVector2Array([Vector2(2, -64), Vector2(5, -55), Vector2(1, -47)])
	Ink.brush(ci, xf, crack, 4.0, Ink.encre())
	if not Ink.mono:
		var glow := 0.3 + 0.7 * maxf(k, snap)
		Ink.brush(ci, xf, crack, 1.8, Art.bc("braise").lerp(Art.bc("braise_coeur"), glow * 0.5), 0.4, 0.4)
		Ink.halo(ci, xf * Vector2(3, -56), 7.0 * xf.get_scale().abs().x, Art.bc("braise"), glow)
	# Tête : un nœud de bois, une fente d'œil de braise, des radicelles en couronne.
	var head := Ink.lumpy(Vector2(12, -80), 12.0, 8.5, 16, 0.22, 4.0, 0.6)
	Ink.part(ci, xf, head, wood, 2.4, 1.0, 0.7)
	for j in 5:
		var a := -PI * 0.5 + (j - 2) * 0.45 + 0.08 * sin(t * 2.4 + j)
		var b0 := Vector2(10, -87) + Vector2.from_angle(a) * 6.0
		Ink.brush(ci, xf, PackedVector2Array([b0, b0 + Vector2.from_angle(a) * 8.0, b0 + Vector2.from_angle(a + 0.4) * 13.0]), 1.4, dark["clair"], 1.0, 0.0)
	Ink.flat(ci, xf, Ink.oval(Vector2(17, -80), 4.6, 2.2, 12, -0.15), Art.bc("ronge"))
	if not Ink.mono:
		Ink.ember(ci, xf, Ink.leaf(Vector2(14, -80), -0.15, 7.0, 2.4), 0.4 + 0.6 * maxf(k, snap))
	# Fouet de devant : levé en arrière à l'annonce, claqué en avant à la frappe.
	var arm_a := PI * 0.4 - 0.15 * mv * sin(walk)
	arm_a = lerpf(arm_a, -PI * 0.85, k)
	arm_a = lerpf(arm_a, 0.05, snap)
	_whip(ci, xf, Vector2(10, -64), arm_a, 50.0 + 22.0 * snap, wood, t, snap)
	if recover:
		R.dazed(ci, xf, Vector2(10, -100), t, 14.0, 0.8)


## Racine-fouet : de l'épaule sh, angle a, longueur l ; elle se vrille au bout (snap : claquement tendu).
static func _whip(ci: CanvasItem, xf: Transform2D, sh: Vector2, a: float, l: float, pal_: Dictionary, t: float, snap: float) -> void:
	var pts := PackedVector2Array()
	var ang := a
	var q := sh
	for i in 10:
		var u := i / 9.0
		pts.append(q)
		ang += (0.18 - 0.16 * snap) * sin(t * 2.2 + u * 3.0) + 0.05 * (1.0 - snap)
		q += Vector2.from_angle(ang) * l / 9.0
	Ink.brush(ci, xf, pts, 6.4, Ink.encre(), 0.1, 1.0)
	Ink.brush(ci, xf, pts, 4.2, pal_["clair"], 0.1, 1.0)
	Ink.brush(ci, xf, pts, 1.2, pal_["reflet"], 0.4, 1.0)
	# Radicelles au bout.
	var tip := pts[pts.size() - 1]
	for j in 3:
		Ink.brush(ci, xf, PackedVector2Array([tip, tip + Vector2.from_angle(ang + (j - 1) * 0.6) * 7.0]), 1.3, pal_["ombre"], 1.0, 0.0)


## Fondu dans une racine : un nœud de racines qui dépasse, l'œil qui couve (k : 1 tout dedans).
static func _knot(ci: CanvasItem, base: Transform2D, t: float, k: float) -> void:
	var wood := pal("bois")
	var dark := pal("sombre")
	Ink.ground_shadow(ci, base, Vector2(0, 0), 22.0)
	for i in 4:
		var a := PI + 0.4 + i * 0.6
		_strand(ci, base, Vector2(cos(a) * 18.0, -4.0 + sin(a) * 3.0), Vector2(cos(a) * 4.0, -22.0 * k), 6.0, dark if i % 2 == 0 else wood, 3.0, i)
	var knot := Ink.lumpy(Vector2(0, -22.0 * k), 9.0, 8.0, 14, 0.15, 5.0)
	Ink.part(ci, base, knot, wood, 2.2, 1.0, 0.5)
	if not Ink.mono:
		var pulse := 0.4 + 0.3 * sin(t * 5.0)
		Ink.ember(ci, base, Ink.leaf(Vector2(-3, -22.0 * k), -0.1, 6.0, 2.0), pulse)


## Il ressort de la racine (s 1 → 0) : le corps se déroule du nœud, des radicelles se détachent.
static func _rising(ci: CanvasItem, base: Transform2D, p: Dictionary, s: float) -> void:
	var u := 1.0 - s
	Ink.ground_shadow(ci, base, Vector2(0, 0), 22.0 + 8.0 * u)
	var q := p.duplicate()
	q["state"] = ""
	q["mv"] = 0.0
	var grow := Transform2D(0.0, Vector2(0.7 + 0.3 * u, 0.25 + 0.75 * u), 0.0, Vector2.ZERO)
	_body(ci, base * grow, q)
	if s > 0.3:
		_knot(ci, base, p["t"], s)
	if not Ink.mono:
		for i in 4:
			var a := -PI * 0.5 + (i - 1.5) * 0.7
			var d := Vector2.from_angle(a) * (14.0 + 26.0 * u)
			Ink.part(ci, base, Ink.lumpy(Vector2(0, -24) + d, 2.6, 2.2, 8, 0.3, 3.0, i), pal("argile"), 1.0, 1.0, 0.0)
