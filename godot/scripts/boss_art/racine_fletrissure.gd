## Dessin en jeu de la Racine de la Flétrissure (boss du fond, jalon 15 V4), découpé en morceaux cuits à part.
##
## Le dessin vient de la planche D (scripts/creature_art/descente/_racine_fletrissure.gd : tresse de bois
## brûlé qui descend du plafond, œil-cœur cerclé de cernes, six bras-racines au geste des vraies formes). Il est trop grand
## pour une seule image par pose (il monte jusqu'au plafond) : le boss cuit séparément le sol fendu, le
## pivot et chaque bras (boss_body_cache.gd), et ne dessine en direct que la cendre et les braises.
##   - part « sol »   : ombre, suie, dalles soulevées, contreforts qui rampent ; { rage } ;
##   - part « pivot » : la tresse, son écorce, ses nœuds-yeux et l'œil-cœur ; { pose : 0 endormi, 1 éveillé, 2 phase 5 } ;
##   - part « bras »  : un bras et le motif de sa vraie forme ; { i, pose : 0 enroulé, 1 déployé, 2 levé } ;
##   - part « vivant » : cendre qui pleut, cœur qui bat, braises de la phase 5 (jamais cuit) ; { t, rage, n }.
## Repère : pieds du pivot en (0, 0), unités de la planche × h / 100 (Ink.frame).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const Planche = preload("res://scripts/creature_art/descente/_racine_fletrissure.gd")

const HEIGHT := Planche.HEIGHT
const ARMS := Planche.ARMS
## Épaules des six bras (repère de la planche) : 0-1 derrière le pivot, 2-5 devant.
const SHOULDERS := Planche.SHOULDERS
## Œil-cœur (repère de la planche).
const EYE := Planche.EYE


## Cadre d'un morceau (repère de la planche, avant l'échelle h / 100).
static func box(part: String, i := 0) -> Rect2:
	match part:
		"sol":
			return Rect2(-260, -80, 520, 180)
		"pivot":
			return Rect2(-160, -350, 320, 370)
		"bras":
			# Épaule et les trois bouts possibles, avec la place du geste de la vraie forme.
			var r := Rect2(SHOULDERS[i], Vector2.ZERO)
			for pose in 3:
				r = r.expand(tip(i, pose))
			return r.grow(78.0)
	return Rect2(-260, -320, 520, 380)


## Bout d'un bras (repère de la planche) selon sa pose.
static func tip(i: int, pose: int) -> Vector2:
	return Planche.tip(i, pose)


## Un morceau (o : part, et ses réglages ci-dessus).
static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var xf := Ink.frame(feet, h, false)
	match str(o.get("part", "")):
		"sol":
			Planche.ground(ci, xf, float(o.get("rage", 0.0)))
		"pivot":
			Planche.pivot(ci, xf, int(o.get("pose", 1)))
		"bras":
			Planche.arm(ci, xf, int(o.get("i", 0)), int(o.get("pose", 0)), 0.0)
		"vivant":
			Planche.alive(ci, xf, o.get("t", 0.0), o.get("rage", 0.0), int(o.get("n", 30)))
		_:
			Planche.draw(ci, feet, h, o)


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
	# Souche à la taille de la tresse (×1,5 du dessin de départ).
	var xf := Ink.frame(feet, h * 1.5, false)
	var bois := Planche.wood()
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
