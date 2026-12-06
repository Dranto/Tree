## Silure de nappe (étage III, la nappe), « Bestiaire d'herbier » : un grand silure de l'eau noire sous la
## surface, dos de pierre lavée vert-de-gris, ventre pâle, tête plate et large, six barbillons qui tâtent
## l'eau ; la Flétrissure couve le long de sa ligne latérale (un trait de braise) et dans ses petits yeux.
## Né de la loi de la marée (enemy_behaviors/swimmer.gd) : sous l'eau (pose « swim »), on ne voit que la
## nageoire du dos, le haut de la tête et le sillage ; échoué (état « echoue »), il se tord sur le flanc,
## gueule ouverte. Annonce : il se cabre, la tête hors de l'eau ; charge : il bondit, tendu.
##
## Pose : t, walk, moving, k, state, charge, strike, hit, look ; swim (0/1).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const R = preload("res://scripts/creature_art/racine/outils.gd")

## 100 unités en px du jeu : bas et long (~20 px de haut, ~70 de long).
const HEIGHT := 56.0
const NECK := Vector2(24, -22)
const LOOKS := false
## Poses propres du comportement « swimmer » (contrat moteur) : sous l'eau, échoué en boucle.
const CUSTOM := {"swim": 1, "state:echoue": 4}


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var p := R.read(o)
	Ink.flash = p["hit"]
	var base := Ink.frame(feet, h, p["flip"])
	if p["state"] == "echoue":
		_stranded(ci, base, p)
		return
	if float(o.get("swim", 0.0)) > 0.0:
		_swim(ci, base, p["t"], maxf(p["mv"], 0.6))
		return
	var k: float = p["k"] if p["state"] == "windup" else 0.0
	var charge := 1.0 if p["state"] == "charge" else 0.0
	var lift := 10.0 * k + 16.0 * charge
	Ink.ground_shadow(ci, base, Vector2(-4, 0), 52.0 - 8.0 * charge)
	var xf := base * Transform2D(-0.35 * k - 0.12 * charge, Vector2(1.0 + 0.1 * charge, 1.0), 0.0, Vector2(0, -lift))
	_fish(ci, xf, p, k, charge)


## Dos (pierre lavée), ventre (pâle), nageoires.
static func pal(nom: String) -> Dictionary:
	var n := "nappe"
	match nom:
		"ventre":
			return {"clair": Art.etc(n, "pale"), "ombre": Art.etc(n, "pale").darkened(0.35), "reflet": Color.WHITE}
		"nageoire":
			return {"clair": Art.etc(n, "roche"), "ombre": Art.etc(n, "roche").darkened(0.4), "reflet": Art.etc(n, "eau_reflet")}
	return {"clair": Art.etc(n, "roche_clair"), "ombre": Art.etc(n, "roche"), "reflet": Art.etc(n, "eau_reflet")}


## Le poisson entier, couché, tourné vers la droite (repère xf : ventre au sol en 0).
static func _fish(ci: CanvasItem, xf: Transform2D, p: Dictionary, k: float, charge: float, gape := 0.0) -> void:
	var t: float = p["t"]
	var walk: float = p["walk"]
	var mv: float = p["mv"]
	var hit: float = p["hit"]
	var strike: float = p["strike"]
	var bite := maxf(gape, 0.0 if strike < 0.0 else clampf(1.0 - strike, 0.0, 1.0))
	bite = maxf(bite, 0.6 * k + charge)
	# Ondulation du corps (la queue bat).
	var wave := sin(walk * 1.0 + t * 3.0) * (4.0 + 6.0 * mv) + 0.0 * hit
	var back := pal("dos")
	var belly := pal("ventre")
	var fin := pal("nageoire")
	# Queue : nageoire en pagaie.
	var tail := Vector2(-62, -14 + wave)
	Ink.part(ci, xf, PackedVector2Array([tail + Vector2(10, -2), tail + Vector2(-8, -14), tail + Vector2(-12, 2), tail + Vector2(-6, 12), tail + Vector2(10, 4)]), fin, 1.8, 1.0, 0.4)
	# Corps : long, épais à la tête, effilé vers la queue.
	var body := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		var x := lerpf(-56.0, 40.0, u)
		var w := sin(u * PI * 0.9 + 0.15) * 14.0 + 3.0
		body.append(Vector2(x, -14.0 - w + wave * (1.0 - u) * 0.8))
	for i in range(12, -1, -1):
		var u := i / 12.0
		var x := lerpf(-56.0, 40.0, u)
		var w := sin(u * PI * 0.9 + 0.15) * 8.0 + 2.0
		body.append(Vector2(x, -12.0 + w + wave * (1.0 - u) * 0.8))
	Ink.part(ci, xf, body, back, 2.4, 1.0, 0.8)
	# Ventre pâle, dessous.
	var vb := PackedVector2Array()
	for i in 10:
		var u := 0.15 + i / 9.0 * 0.8
		var x := lerpf(-56.0, 40.0, u)
		vb.append(Vector2(x, -9.0 + sin(u * PI * 0.9) * 3.0 + wave * (1.0 - u) * 0.8))
	for i in range(9, -1, -1):
		var u := 0.15 + i / 9.0 * 0.8
		var x := lerpf(-56.0, 40.0, u)
		vb.append(Vector2(x, -12.0 + (sin(u * PI * 0.9 + 0.15) * 8.0 + 1.6) + wave * (1.0 - u) * 0.8))
	Ink.part(ci, xf, vb, belly, 0.0, 1.0, 0.4)
	# Nageoire du dos et pectorale.
	Ink.part(ci, xf, PackedVector2Array([Vector2(2, -30), Vector2(-3, -37), Vector2(-10, -36), Vector2(-12, -30)]), fin, 1.4, 1.0, 0.4)
	var pf := 0.3 * sin(t * 5.0)
	Ink.part(ci, xf, PackedVector2Array([Vector2(24, -8), Vector2(14, 2 + 4.0 * pf), Vector2(8, -2), Vector2(18, -10)]), fin, 1.4, 1.0, 0.3)
	# Taches sombres du dos, ligne latérale de braise.
	# Marbrures du dos : de petites taches sombres semées, comme la pierre mouillée.
	for i in 11:
		var u := 0.1 + i / 10.0 * 0.78
		var x := lerpf(-56.0, 40.0, u)
		var y := -22.0 - sin(u * PI * 0.9 + 0.15) * 7.0 + float(i % 3) * 3.0 + wave * (1.0 - u) * 0.8
		Ink.flat(ci, xf, Ink.lumpy(Vector2(x, y), 1.6 + float(i % 2), 1.1, 8, 0.3, 3.0, i), Art.etc("nappe", "roche").darkened(0.2))
	var line := PackedVector2Array()
	for i in 8:
		var u := 0.12 + i / 7.0 * 0.7
		line.append(Vector2(lerpf(-56.0, 40.0, u), -17.0 + wave * (1.0 - u) * 0.8))
	Ink.brush(ci, xf, line, 2.6, Ink.encre(), 0.3, 0.3)
	if not Ink.mono:
		var glow := 0.3 + 0.6 * maxf(k, charge)
		Ink.brush(ci, xf, line, 1.1, Art.bc("braise").lerp(Art.bc("braise_coeur"), glow * 0.4), 0.3, 0.3)
	# Tête plate : gueule large (s'ouvre pour mordre), petit œil de braise, barbillons.
	var head := PackedVector2Array([Vector2(26, -31), Vector2(38, -31), Vector2(49, -27), Vector2(56, -21), Vector2(58, -15 + 2.0 * bite), Vector2(50, -11), Vector2(38, -9), Vector2(28, -9)])
	Ink.part(ci, xf, head, back, 2.2, 1.0, 0.7)
	var jaw := PackedVector2Array([Vector2(56, -14 + 2.0 * bite), Vector2(58, -10 + 7.0 * bite), Vector2(44, -4 + 4.0 * bite), Vector2(32, -6)])
	Ink.part(ci, xf, jaw, belly, 1.8, 1.0, 0.4)
	if bite > 0.2:
		Ink.flat(ci, xf, PackedVector2Array([Vector2(56, -14 + 2.0 * bite), Vector2(57, -11 + 6.0 * bite), Vector2(46, -9 + 2.0 * bite)]), Art.bc("ronge"), 1.0)
	Ink.flat(ci, xf, Ink.oval(Vector2(46, -22), 2.6, 2.2, 10), Art.bc("ronge"))
	if not Ink.mono:
		Ink.ember(ci, xf, Ink.oval(Vector2(46.5, -22.3), 1.6, 1.3, 8), 0.4 + 0.5 * maxf(k, bite))
	var barbel := Art.etc("nappe", "roche").darkened(0.3)
	# Deux longs barbillons de la mâchoire du haut, qui ondulent ; quatre courts sous le menton.
	for j in 2:
		var root := Vector2(54 - j * 3.0, -19)
		var a := -0.3 + j * 0.5 + 0.25 * sin(t * 2.6 + j * 1.7)
		var pts := PackedVector2Array([root])
		for i in 5:
			pts.append(pts[pts.size() - 1] + Vector2.from_angle(a + 0.25 * (i + 1) + 0.2 * sin(t * 3.0 + i)) * 7.0)
		Ink.brush(ci, xf, pts, 1.8, barbel, 1.0, 0.0)
	for j in 4:
		var root := Vector2(50 - j * 3.5, -8 + 4.0 * bite)
		var a := 1.2 + j * 0.25 + 0.2 * sin(t * 3.0 + j * 1.7)
		Ink.brush(ci, xf, PackedVector2Array([root, root + Vector2.from_angle(a) * 5.0, root + Vector2.from_angle(a + 0.3) * 9.0]), 1.1, barbel, 1.0, 0.0)
	if hit > 0.0 and not Ink.mono:
		Ink.halo(ci, xf * Vector2(0, -20), 20.0 * xf.get_scale().abs().x, Art.c("danger_eclair"), hit * 0.4)


## Sous l'eau : la nageoire du dos qui fend la surface, le haut de la tête, le sillage en V.
static func _swim(ci: CanvasItem, base: Transform2D, t: float, mv: float) -> void:
	var foam := Color(Art.etc("nappe", "eau_reflet"), 0.55)
	var dark := Color(Art.etc("nappe", "eau_fond"), 0.55)
	# L'ombre du corps sous l'eau.
	Ink.flat(ci, base, Ink.oval(Vector2(-6, -6), 52.0, 9.0, 24), dark)
	# Sillage en V derrière la nageoire.
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 6:
			var u := i / 5.0
			pts.append(Vector2(6 - u * 60.0, -8 + s * u * 9.0 + sin(t * 6.0 + u * 5.0) * 1.2))
		Ink.brush(ci, base, pts, 2.0, foam, 0.2, 1.0)
	# Bourrelet d'eau devant la tête, la tête qui affleure.
	Ink.part(ci, base, PackedVector2Array([Vector2(28, -6), Vector2(40, -12), Vector2(54, -10), Vector2(56, -5), Vector2(36, -3)]), pal("dos"), 1.6, 1.0, 0.8)
	if not Ink.mono:
		Ink.ember(ci, base, Ink.oval(Vector2(46, -9), 1.5, 1.2, 8), 0.5)
	Ink.brush(ci, base, PackedVector2Array([Vector2(24, -4), Vector2(42, -2), Vector2(60, -4)]), 2.2, foam, 0.3, 0.3)
	# Nageoire du dos qui fend la surface.
	var sway := sin(t * 4.0 * mv) * 2.0
	Ink.part(ci, base, PackedVector2Array([Vector2(4 + sway, -6), Vector2(-4 + sway, -24), Vector2(-14 + sway, -22), Vector2(-16 + sway, -6)]), pal("nageoire"), 1.6, 1.0, 0.5)
	Ink.brush(ci, base, PackedVector2Array([Vector2(-18 + sway, -6), Vector2(8 + sway, -6)]), 2.0, foam, 0.3, 0.3)


## Échoué : sur le flanc, il se tord (la queue frappe le sol), gueule ouverte, une flaque qui sèche.
static func _stranded(ci: CanvasItem, base: Transform2D, p: Dictionary) -> void:
	var t: float = p["t"]
	Ink.flat(ci, base, Ink.lumpy(Vector2(-4, -2), 50.0, 9.0, 22, 0.15, 6.0), Color(Art.etc("nappe", "vase"), 0.8))
	Ink.ground_shadow(ci, base, Vector2(-4, 0), 46.0)
	var flop := sin(t * TAU / 0.6)
	var q := p.duplicate()
	q["walk"] = flop * 2.0
	q["mv"] = 1.0
	q["k"] = 0.0
	var xf := base * Transform2D(0.12 * flop, Vector2(1.0, 0.9), 0.0, Vector2(0, -3.0 * absf(flop)))
	_fish(ci, xf, q, 0.0, 0.0, 0.7 + 0.3 * flop)
	R.dazed(ci, xf, Vector2(30, -46), t, 10.0, 0.7)
