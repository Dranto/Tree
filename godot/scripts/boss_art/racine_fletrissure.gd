## Dessin en jeu de la Racine de la Flétrissure (boss du fond, jalon 15 V4), découpé en morceaux cuits à part.
##
## Le dessin vient de la planche D (scripts/creature_art/descente/_racine_fletrissure.gd : pivot de bois
## brûlé qui descend du plafond, œil-cœur, six bras-racines au geste des vraies formes). Il est trop grand
## pour une seule image par pose (il monte jusqu'au plafond) : le boss cuit séparément le sol fendu, le
## pivot et chaque bras (boss_body_cache.gd), et ne dessine en direct que la cendre et les braises.
##   - part « sol »   : ombre, tache de suie, racines secondaires qui rampent ; { rage } ;
##   - part « pivot » : le fuseau, ses fentes et l'œil ; { pose : 0 endormi, 1 éveillé, 2 phase 5 } ;
##   - part « bras »  : un bras et le motif de sa vraie forme ; { i, pose : 0 enroulé, 1 déployé, 2 levé } ;
##   - part « vivant » : cendre qui pleut, braises de la phase 5 (jamais cuit) ; { t, rage, n }.
## Repère : pieds du pivot en (0, 0), unités de la planche × h / 100 (Ink.frame).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const Planche = preload("res://scripts/creature_art/descente/_racine_fletrissure.gd")

const HEIGHT := Planche.HEIGHT
const ARMS := Planche.ARMS
## Épaules des six bras (repère de la planche) : 0-1 derrière le pivot, 2-5 devant.
const SHOULDERS := [Vector2(-22, -128), Vector2(24, -124), Vector2(-28, -96), Vector2(30, -92), Vector2(-26, -64), Vector2(26, -60)]
## Bouts des bras déployés (geste) et levés (phase 5), par rangée [gauche, droite] (planche).
const REACH := [[Vector2(-116, -164), Vector2(116, -158)], [Vector2(-126, -116), Vector2(134, -86)], [Vector2(-106, -40), Vector2(112, -30)]]
const HIGH := [[Vector2(-100, -176), Vector2(96, -192)], [Vector2(-124, -158), Vector2(136, -116)], [Vector2(-120, -100), Vector2(120, -96)]]
## Œil-cœur (repère de la planche).
const EYE := Vector2(2, -92)


## Cadre d'un morceau (repère de la planche, avant l'échelle h / 100).
static func box(part: String, i := 0) -> Rect2:
	match part:
		"sol":
			return Rect2(-150, -40, 300, 80)
		"pivot":
			return Rect2(-64, -262, 132, 274)
		"bras":
			var side := -1.0 if SHOULDERS[i].x < 0.0 else 1.0
			return Rect2(-190 if side < 0.0 else -20, -240, 210, 250)
	return Rect2(-200, -260, 400, 300)


## Bout d'un bras (repère de la planche) selon sa pose.
static func tip(i: int, pose: int) -> Vector2:
	var sh: Vector2 = SHOULDERS[i]
	var side := -1.0 if sh.x < 0 else 1.0
	var row := i / 2
	if pose == 1:
		return REACH[row][0 if side < 0 else 1]
	if pose == 2:
		return HIGH[row][0 if side < 0 else 1]
	return Vector2(side * (52.0 + 6.0 * row), sh.y + 46.0 + 6.0 * row)


## Un morceau (o : part, et ses réglages ci-dessus).
static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var xf := Ink.frame(feet, h, false)
	var bois := D.pal(4, "bois")
	match str(o.get("part", "")):
		"sol":
			_ground(ci, xf, float(o.get("rage", 0.0)))
		"pivot":
			Planche._pivot(ci, xf, 0.0, int(o.get("pose", 1)), bois, D.c(4, "cendre"))
		"bras":
			Planche._arm(ci, xf, int(o.get("i", 0)), SHOULDERS[int(o.get("i", 0))], int(o.get("pose", 0)), 0.0, bois)
		"vivant":
			var t: float = o.get("t", 0.0)
			var rage: float = o.get("rage", 0.0)
			D.ash_flakes(ci, xf, Vector2(-160, -230), Vector2(40, 230), 3.0, int(o.get("n", 30)), t, 1.8, D.c(4, "cendre"), 0.6 + 0.3 * rage)
			if rage > 0.0:
				Ink.sparks(ci, xf, Vector2(0, -90), Vector2(0, -1.5), 10, t, 2.2, rage)
		_:
			Planche.draw(ci, feet, h, o)


## Sol fendu où plonge la pointe : ombre, tache de suie, huit racines secondaires et leurs fentes de braise.
static func _ground(ci: CanvasItem, xf: Transform2D, rage: float) -> void:
	var bois := D.pal(4, "bois")
	Ink.ground_shadow(ci, xf, Vector2(4, 0), 70.0)
	Ink.flat(ci, xf, Ink.lumpy(Vector2(0, 2), 60.0, 16.0, 26, 0.2, 7.0), D.c(4, "tache"), 2.0)
	for k in 8:
		var a := PI * (k / 7.0) + 0.1
		var tip_ := Vector2(cos(a) * (110.0 + 20.0 * (k % 2)), sin(a) * 20.0)
		var pts := PackedVector2Array([Vector2(cos(a) * 20.0, 2), Vector2(cos(a) * 60.0, 6.0 + 4.0 * sin(k)), tip_])
		Ink.brush(ci, xf, pts, 7.0, Ink.encre(), 1.0, 0.0)
		Ink.brush(ci, xf, pts, 5.0, bois["ombre"].lightened(0.1), 1.0, 0.0)
		if k % 2 == 0:
			D.crack(ci, xf, PackedVector2Array([tip_ + Vector2(-10, 6), tip_ + Vector2(6, 10), tip_ + Vector2(18, 6)]), 1.2, 0.5 + 0.5 * rage)


## Endormie (avant le combat, dessin direct) : le pivot clos, les bras enroulés, la cendre qui tombe.
static func draw_sleeper(ci: CanvasItem, feet: Vector2, h: float, t: float) -> void:
	draw(ci, feet, h, {"part": "sol"})
	for i in 2:
		draw(ci, feet, h, {"part": "bras", "i": i, "pose": 0})
	draw(ci, feet, h, {"part": "pivot", "pose": 0})
	for i in range(2, 6):
		draw(ci, feet, h, {"part": "bras", "i": i, "pose": 0})
	draw(ci, feet, h, {"part": "vivant", "t": t, "n": 24})


## Vaincue : la souche fendue du pivot, et la racine vivante de l'Arbre qui s'en échappe, vert de sève.
static func draw_healed(ci: CanvasItem, feet: Vector2, h: float, t: float) -> void:
	var xf := Ink.frame(feet, h, false)
	var bois := D.pal(4, "bois")
	var seve := Art.ec("seve", "clair")
	Ink.ground_shadow(ci, xf, Vector2(4, 0), 64.0)
	# Souche : deux lèvres de bois brûlé ouvertes, cendre froide autour.
	for s in [-1.0, 1.0]:
		var lip := PackedVector2Array([Vector2(s * 8, 4), Vector2(s * 44, 2), Vector2(s * 40, -36), Vector2(s * 26, -64), Vector2(s * 14, -40)])
		Ink.part(ci, xf, lip, bois, 2.6, 1.0, 0.3)
	# Racine vivante : une tige claire qui monte en spirale, radicelles, et une feuille qui s'ouvre.
	var pts := PackedVector2Array()
	for k in 12:
		var u := k / 11.0
		pts.append(Vector2(6.0 * sin(u * 7.0 + t * 0.8), lerpf(0.0, -120.0, u)))
	Ink.brush(ci, xf, pts, 9.0, Ink.encre(), 1.0, 0.4)
	Ink.brush(ci, xf, pts, 6.0, Art.ec("seve"), 1.0, 0.4)
	Ink.brush(ci, xf, pts, 2.0, seve, 0.6, 0.5)
	for k in 4:
		var q := pts[3 + k * 2]
		var s := -1.0 if k % 2 == 0 else 1.0
		Ink.brush(ci, xf, PackedVector2Array([q, q + Vector2(s * 18, 6), q + Vector2(s * 26, 16)]), 2.0, Art.ec("seve"), 1.0, 0.0)
	Ink.part(ci, xf, Ink.leaf(pts[11] + Vector2(0, -6), -PI * 0.5 + 0.3 * sin(t), 22.0, 12.0), {"clair": seve, "ombre": Art.ec("seve"), "reflet": Color(1, 1, 0.9)}, 1.6, 1.0, 0.4)
	Ink.halo(ci, xf * Vector2(0, -70), 60.0 * xf.get_scale().x, seve, 0.5 + 0.2 * sin(t * 2.0))
