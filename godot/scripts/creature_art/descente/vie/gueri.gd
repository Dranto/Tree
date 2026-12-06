## Formes guéries des Flétris propres aux étages de la descente (chantier F-F) : la courtilière, la radicelle
## et le silure, tels qu'ils vivaient sous terre avant la Flétrissure. Brun de terre, chair pâle de racine,
## vert sève ; jamais de braise ni de cendre. Contrat : creature_art/vie/outils.gd.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const V = preload("res://scripts/creature_art/vie/outils.gd")

const FORMES := {
	"courtiliere": {"h": 50.0, "v": 26.0, "poses": {"repos": 2, "marche": 4}},
}


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var xf := Ink.frame(feet, h, false)
	match o.get("sp", ""):
		"courtiliere": _courtiliere(ci, xf, o)


## Courtilière : long corps de velours brun, corselet en bouclier, pelles de devant, ailes courtes, deux cerques.
static func _courtiliere(ci: CanvasItem, xf: Transform2D, o: Dictionary) -> void:
	var t: float = o.get("t", 0.0)
	var walk: float = o.get("walk", 0.0)
	var mv: float = o.get("moving", 0.0)
	var br := V.breath(t)
	Ink.ground_shadow(ci, xf, Vector2(0, 0), 30.0)
	var velours := V.tint(V.wood(), Color("8a6440"), 0.35)
	var far := V.wood(1.0)
	var rise := absf(sin(walk)) * 1.4 * mv
	var x2 := Transform2D(0.0, Vector2(0, -rise)) * xf
	# Pattes du fond (deux paires arrière).
	for i in 2:
		var hx := -14.0 + i * 11.0
		var f := V.foot(Vector2(hx - 2.0, 0.0), walk, i * 2.0 + PI, 6.0, 4.0, mv)
		V.limb(ci, xf, Vector2(hx, -12), Vector2(hx - 6, -7), f, 2.2, far["ombre"])
	# Cerques, abdomen annelé, ailes courtes pliées.
	V.stroke(ci, x2, PackedVector2Array([Vector2(-30, -14), Vector2(-38, -17 + br), Vector2(-44, -16 + br)]), 0.9, far["ombre"])
	V.stroke(ci, x2, PackedVector2Array([Vector2(-30, -12), Vector2(-39, -10), Vector2(-45, -8 + br)]), 0.9, far["ombre"])
	var ab := V.tint(V.cream(), Color("d9b48a"), 0.55)
	V.part(ci, x2, Ink.oval(Vector2(-16, -15), 17.0, 9.0 + 0.6 * br, 22), ab, 1.6, 1.0, 0.6)
	for i in 4:
		var x := -27.0 + i * 6.5
		V.stroke(ci, x2, PackedVector2Array([Vector2(x, -22), Vector2(x + 1.0, -15), Vector2(x, -8)]), 0.8, ab["ombre"], false)
	V.part(ci, x2, PackedVector2Array([Vector2(-4, -23), Vector2(-24, -24), Vector2(-30, -19), Vector2(-6, -16)]), V.tint(V.wood(), Color("a88a62"), 0.5), 1.3, 1.0, 0.9)
	# Corselet de velours en bouclier, tête ronde, yeux noirs, antennes.
	V.part(ci, x2, Ink.oval(Vector2(6, -20), 12.0, 10.5, 22), velours, 1.8, 1.0, 1.0)
	V.stroke(ci, x2, PackedVector2Array([Vector2(-1, -28), Vector2(6, -27), Vector2(13, -28)]), 0.8, velours["reflet"], false)
	V.part(ci, x2, Ink.oval(Vector2(20, -18), 7.0, 6.5, 16), velours, 1.5, 1.0, 0.6)
	V.bead(ci, x2, Vector2(22, -21), 2.1)
	V.stroke(ci, x2, PackedVector2Array([Vector2(24, -22), Vector2(31, -28 + br), Vector2(37, -27 + br)]), 0.8, far["ombre"])
	V.stroke(ci, x2, PackedVector2Array([Vector2(23, -23), Vector2(28, -31), Vector2(34, -33 + br)]), 0.8, far["ombre"])
	# Pelles de devant : larges, dentées, qui grattent la terre à la marche.
	var dig := sin(walk * 2.0) * mv
	for i in 2:
		var bx := 12.0 + i * 3.0
		var tip := Vector2(bx + 12.0 + 2.0 * dig, -3.0 - 2.0 * absf(dig) - i)
		V.limb(ci, x2, Vector2(bx, -14), Vector2(bx + 6, -9), tip, 3.0 - i * 0.6, (far if i == 0 else velours)["clair"])
		var pal := V.tint(V.wood(), Color("6e4a2c"), 0.5)
		V.part(ci, x2, PackedVector2Array([tip + Vector2(-2, -3), tip + Vector2(5, -2), tip + Vector2(4, 1), tip + Vector2(1, 2), tip + Vector2(-2, 1)]), pal, 1.0, 1.0, 0.3)
	# Pattes du milieu, devant.
	var f2 := V.foot(Vector2(-2.0, 0.0), walk, 1.0, 6.0, 4.0, mv)
	V.limb(ci, x2, Vector2(-2, -12), Vector2(-6, -6), Vector2(f2.x, f2.y + rise), 2.4, velours["clair"])
	V.sprout(ci, x2, Vector2(4, -30), -1.3, 7.0, V.sap(), br, 1)
