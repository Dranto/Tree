## Formes guéries des Flétris propres aux étages de la descente (chantier F-F) : la courtilière, la radicelle
## et le silure, tels qu'ils vivaient sous terre avant la Flétrissure. Brun de terre, chair pâle de racine,
## vert sève ; jamais de braise ni de cendre. Contrat : creature_art/vie/outils.gd.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const V = preload("res://scripts/creature_art/vie/outils.gd")

const FORMES := {
	"courtiliere": {"h": 50.0, "v": 26.0, "poses": {"repos": 2, "marche": 4}},
	"passe_racine": {"h": 56.0, "v": 22.0, "poses": {"repos": 2, "marche": 4}},
	"silure": {"h": 46.0, "v": 16.0, "poses": {"repos": 2, "marche": 4}},
}


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var xf := Ink.frame(feet, h, false)
	match o.get("sp", ""):
		"courtiliere": _courtiliere(ci, xf, o)
		"passe_racine": _passe_racine(ci, xf, o)
		"silure": _silure(ci, xf, o)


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


## Radicelle : une jeune racine pâle debout sur ses fils, poils absorbants, un bourgeon vert au front, deux yeux.
static func _passe_racine(ci: CanvasItem, xf: Transform2D, o: Dictionary) -> void:
	var t: float = o.get("t", 0.0)
	var walk: float = o.get("walk", 0.0)
	var mv: float = o.get("moving", 0.0)
	var br := V.breath(t)
	var bob := V.bob(walk, mv)
	Ink.ground_shadow(ci, xf, Vector2(0, 0), 22.0)
	var chair := {"clair": Color("f1dcb8"), "ombre": Color("c9a880"), "reflet": Color("fff3de")}
	var far := V.tint(chair, Color("a8875f"), 0.5)
	var x2 := Transform2D(0.0, Vector2(0, -2.0 * bob)) * xf
	# Fils-racines : trois pieds qui se déroulent, celui du fond plus sombre.
	for i in 3:
		var hx := -8.0 + i * 8.0
		var f := V.foot(Vector2(hx + 2.0, 0.0), walk, i * 2.1, 7.0, 4.0, mv)
		V.limb(ci, xf, Vector2(hx * 0.6, -18 + 2.0 * bob), Vector2(hx, -8), f + Vector2(3, 0), 2.4 - 0.3 * i, (far if i == 1 else chair)["ombre"])
	# Corps : un fuseau un peu tordu, ridé en travers.
	var body := PackedVector2Array([Vector2(-2, -60), Vector2(6, -54), Vector2(10, -40), Vector2(9, -26), Vector2(4, -16),
		Vector2(-5, -15), Vector2(-10, -24), Vector2(-11, -38), Vector2(-7, -52)])
	V.part(ci, x2, body, chair, 1.6, 1.0, 0.8)
	for i in 4:
		var y := -48.0 + i * 8.0
		V.stroke(ci, x2, PackedVector2Array([Vector2(-8, y), Vector2(0, y + 1.5), Vector2(7, y)]), 0.8, chair["ombre"], false)
	# Poils absorbants le long des flancs.
	for i in 6:
		var y := -46.0 + i * 5.5
		var s := 1.0 if i % 2 == 0 else -1.0
		var x := 9.0 if s > 0 else -10.0
		V.stroke(ci, x2, PackedVector2Array([Vector2(x, y), Vector2(x + 4.0 * s, y - 1.0 + br * 0.5)]), 0.6, far["ombre"], false)
	V.eye(ci, x2, Vector2(-1, -45), 2.6, Ink.blink(t, 0.3))
	V.eye(ci, x2, Vector2(6, -44), 2.3, Ink.blink(t, 0.3))
	# Bourgeon et deux feuilles au front.
	V.sprout(ci, x2, Vector2(0, -59), -1.7, 11.0, V.sap(), br, 2)
	V.blob(ci, x2, Vector2(1, -61), 3.0, 3.6, V.leafy(), 1.0)


## Silure : un poisson-chat brun marbré couché dans sa flaque claire, barbillons, nageoires ; la flaque le suit.
static func _silure(ci: CanvasItem, xf: Transform2D, o: Dictionary) -> void:
	var t: float = o.get("t", 0.0)
	var walk: float = o.get("walk", 0.0)
	var mv: float = o.get("moving", 0.0)
	var br := V.breath(t)
	var sway := sin(walk) * mv + 0.25 * br
	# Flaque : eau claire, liseré plus pâle, deux reflets.
	var eau := {"clair": Color("9ec9c4"), "ombre": Color("6f9e9c"), "reflet": Color("e6f4ef")}
	V.part(ci, xf, Ink.oval(Vector2(0, -4), 42.0, 10.0, 28), eau, 1.2, 1.0, 1.0)
	V.stroke(ci, xf, PackedVector2Array([Vector2(-30, -8), Vector2(-14, -11), Vector2(2, -11)]), 0.8, eau["reflet"], false)
	var peau := V.tint(V.wood(), Color("7a6448"), 0.45)
	var ventre := V.tint(V.cream(), Color("e7d6b4"), 0.4)
	# Queue qui godille, corps allongé, ventre clair.
	var tail := Vector2(-36, -12 + 4.0 * sway)
	V.part(ci, xf, PackedVector2Array([Vector2(-22, -14), tail + Vector2(-6, -6), tail + Vector2(-4, 6), Vector2(-22, -8)]), peau, 1.3, 1.0, 0.4)
	V.part(ci, xf, PackedVector2Array([Vector2(-26, -11), Vector2(-8, -19 - 0.6 * br), Vector2(12, -20 - 0.6 * br), Vector2(26, -15),
		Vector2(28, -9), Vector2(12, -6), Vector2(-8, -6)]), peau, 1.7, 1.0, 0.9)
	V.part(ci, xf, PackedVector2Array([Vector2(-14, -8), Vector2(6, -7), Vector2(22, -8), Vector2(10, -5), Vector2(-8, -5)]), ventre, 0.8, 1.0, 0.3)
	# Marbrures du dos.
	for p in [Vector2(-12, -15), Vector2(-2, -17), Vector2(8, -16), Vector2(-6, -12), Vector2(15, -13)]:
		V.flat(ci, xf, Ink.oval(p, 2.6, 1.5, 8), peau["ombre"])
	# Nageoire dorsale basse, pectorale qui bat.
	V.part(ci, xf, PackedVector2Array([Vector2(-4, -18), Vector2(2, -24 + br), Vector2(8, -19)]), peau, 1.0, 1.0, 0.3)
	V.part(ci, xf, PackedVector2Array([Vector2(10, -10), Vector2(4, -3 + 2.0 * sway), Vector2(14, -6)]), V.tint(peau, Color("9a8060"), 0.4), 0.9, 1.0, 0.3)
	# Tête, œil, barbillons.
	V.eye(ci, xf, Vector2(20, -15), 1.9, Ink.blink(t, 0.7))
	V.stroke(ci, xf, PackedVector2Array([Vector2(26, -12), Vector2(34, -15 + sway), Vector2(40, -12 + sway)]), 0.9, peau["ombre"])
	V.stroke(ci, xf, PackedVector2Array([Vector2(26, -10), Vector2(33, -6 - sway), Vector2(38, -2 - sway)]), 0.9, peau["ombre"])
	V.sprout(ci, xf, Vector2(2, -21), -1.5, 6.0, V.sap(), br, 1)
