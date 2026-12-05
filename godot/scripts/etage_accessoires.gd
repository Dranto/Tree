## Accessoires des Flétris terrés (finition W7) : une petite pièce par étage, posée sur le dos de chaque Flétri sous terre (placée d'après la boîte de son image cuite : un Flétri haut et un Flétri bas la portent chacun au bon endroit), en plus du shader de variante (sprite_tint.gdshader) : une coiffe de mycélium (humus), des mottes d'argile (galeries), une algue qui goutte (nappe).
##
## Dessinés dans le calque des états (enemy.gd › _draw_over), à la couleur de la palette de l'étage (Art.ETAGES), sans rien changer au combat.
extends RefCounted

const STROKE := 1.1


## Dessine l'accessoire de la variante « look » (sprite_bake.gd › ETAGE_LOOKS) sur un Flétri dont l'image cuite tient dans la boîte « box » (repère du Flétri, tourné vers la droite), qui regarde du côté sgn (1 : droite, -1 : gauche).
static func draw(ci: CanvasItem, look: int, box: Rect2, sgn: float) -> void:
	if box.size.x <= 0.0 or box.size.y <= 0.0:
		return
	var g := {"box": box, "sgn": sgn, "u": clampf(sqrt(box.size.x * box.size.y), 10.0, 70.0)}
	match look:
		1:
			_coiffe(ci, g)
		2:
			_mottes(ci, g)
		3:
			_algue(ci, g)


## Point de la boîte : fx de -1 (dos) à 1 (face), fy de 0 (haut) à 1 (bas) ; mirroir selon le côté.
static func _at(g: Dictionary, fx: float, fy: float) -> Vector2:
	var b: Rect2 = g["box"]
	var sgn: float = g["sgn"]
	return Vector2((b.get_center().x + fx * b.size.x * 0.5) * sgn, b.position.y + fy * b.size.y)


## Un disque aplati, d'un seul trait d'encre : petit volume lisible à l'échelle d'un Flétri.
static func _blob(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, ink: Color) -> void:
	ci.draw_colored_polygon(Art.ellipse(c, rx + STROKE, ry + STROKE, 12), ink)
	ci.draw_colored_polygon(Art.ellipse(c, rx, ry, 12), col)


## Humus : une coiffe de mycélium, petit chapeau violet sur un pied pâle, deux fils qui pendent.
static func _coiffe(ci: CanvasItem, g: Dictionary) -> void:
	var u: float = g["u"]
	var sgn: float = g["sgn"]
	var base := _at(g, -0.3, 0.34)
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-1.5, 0), base + Vector2(1.5, 0), base + Vector2(1.0, -u * 0.13), base + Vector2(-1.0, -u * 0.13)]), Art.etc("humus", "chair"))
	var cap := base + Vector2(0, -u * 0.15)
	_blob(ci, cap, u * 0.12, u * 0.065, Art.etc("humus", "chapeau"), Art.etc("humus", "trait"))
	ci.draw_colored_polygon(Art.ellipse(cap + Vector2(-u * 0.03 * sgn, -u * 0.02), u * 0.05, u * 0.02, 8), Art.etc("humus", "chapeau").lightened(0.35))
	for i in 2:
		var x := (-0.06 if i == 0 else 0.07) * u * sgn
		var a := base + Vector2(x, 0)
		ci.draw_polyline(PackedVector2Array([a, a + Vector2(x * 0.6, u * 0.12), a + Vector2(x * 0.1, u * 0.26)]), Art.etc("humus", "fil"), 1.0, true)


## Galeries : trois mottes d'argile collées au dos, claires dessus, sombres dessous.
static func _mottes(ci: CanvasItem, g: Dictionary) -> void:
	var u: float = g["u"]
	var sgn: float = g["sgn"]
	var spots := [[-0.3, 0.34, 0.11, 0.075], [0.0, 0.26, 0.075, 0.055], [-0.5, 0.5, 0.07, 0.055]]
	for s in spots:
		var c := _at(g, s[0], s[1])
		var rx: float = u * s[2]
		var ry: float = u * s[3]
		_blob(ci, c, rx, ry, Art.etc("galeries", "argile"), Art.etc("galeries", "trait"))
		ci.draw_colored_polygon(Art.ellipse(c + Vector2(-rx * 0.15 * sgn, -ry * 0.3), rx * 0.6, ry * 0.5, 10), Art.etc("galeries", "argile_clair"))
		ci.draw_colored_polygon(Art.ellipse(c + Vector2(rx * 0.2 * sgn, ry * 0.55), rx * 0.7, ry * 0.32, 10), Art.etc("galeries", "argile_ombre"))


## Nappe : une algue qui retombe du dos, une goutte qui s'en détache.
static func _algue(ci: CanvasItem, g: Dictionary) -> void:
	var u: float = g["u"]
	var sgn: float = g["sgn"]
	var a := _at(g, -0.35, 0.3)
	var strand := PackedVector2Array([a, a + Vector2(-u * 0.1 * sgn, u * 0.07), a + Vector2(-u * 0.05 * sgn, u * 0.17), a + Vector2(-u * 0.13 * sgn, u * 0.28)])
	ci.draw_polyline(strand, Art.etc("nappe", "trait"), 4.6, true)
	ci.draw_polyline(strand, Art.etc("nappe", "algue"), 3.0, true)
	ci.draw_polyline(PackedVector2Array([a + Vector2(u * 0.05 * sgn, 0), a + Vector2(u * 0.02 * sgn, u * 0.1), a + Vector2(u * 0.07 * sgn, u * 0.19)]), Art.etc("nappe", "mousse_clair"), 2.0, true)
	var d := a + Vector2(-u * 0.13 * sgn, u * 0.36)
	ci.draw_colored_polygon(PackedVector2Array([d + Vector2(0, -u * 0.05), d + Vector2(u * 0.03, 0), d + Vector2(0, u * 0.035), d + Vector2(-u * 0.03, 0)]), Art.etc("nappe", "eau_reflet"))
