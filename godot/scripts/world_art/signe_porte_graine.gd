## Le signe des Porte-Graine (worldbuilding W5) : la graine gravée des sanctuaires (une amande, une pousse qui en sort), devenue l'écriture de ceux qui ont gardé les gardiens, sur les pierres des sanctuaires, les autels, les ruines et le front des masques d'avant.
##
## Une seule forme partout, à l'échelle s (1 : la graine gravée des pierres levées, 14 px de haut),
## centrée sur c : l'amande en bas, la pousse en haut à droite.
extends RefCounted

const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")


## Les deux traits du signe (amande fermée vers la pousse, puis la pousse), en points locaux.
static func strokes(c: Vector2, s: float) -> Array:
	var almond := Ink.oval(c + Vector2(0, 2) * s, 2.6 * s, 4.0 * s, 12) + PackedVector2Array([c + Vector2(0, -2) * s])
	var sprout := O.curve(c + Vector2(0, -2) * s, c + Vector2(1, -6) * s, c + Vector2(3.5, -8) * s, 4)
	return [almond, sprout]


## Grave le signe : trait w (px de la toile), couleur col ; xf porte les points vers la toile.
static func draw(ci: CanvasItem, c: Vector2, s: float, col: Color, w := 1.2, xf := Transform2D.IDENTITY) -> void:
	for st in strokes(c, s):
		ci.draw_polyline(xf * st, col, w, true)


## Le signe qui luit (autels, ruines dont le gardien est vaincu) : un halo doux sous le trait.
static func glow(ci: CanvasItem, c: Vector2, s: float, col: Color, k: float) -> void:
	if k <= 0.0:
		return
	ci.draw_circle(c, 7.5 * s, Color(col, 0.16 * k))
	draw(ci, c, s, Color(col, k), 1.3)
