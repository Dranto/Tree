## Outils de dessin des vraies formes de la descente (jalon 15, planche D) : palettes d'étage, fils de
## mycélium, éclats de verre, anneaux de corps, roche, racines qui pompent, braise d'étage.
## Même grammaire que le « Bestiaire d'herbier » (creature_art/ink.gd) : encre variable, deux tons, reflet.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")

## Palettes d'étage (planche D, proposition) : chaque étage assombrit et teinte la région d'origine.
## I « L'humus » : nuit de terre noire, chair pâle des champignons, fils blancs, lueur du masque.
## II « Les galeries » : argile rouge et ocre, racines brunes, braise plus vive.
## III « La nappe » : eau d'encre bleu-vert, pierre lavée, reflets de lune.
## Fond : cendre et braise, bois brûlé de la Flétrissure.
const ETAGE := {
	1: {"sol": Color("1d1814"), "sol_clair": Color("2c241d"), "tache": Color("120e0b"), "brume": Color("cfc6e6"),
		"chair": Color("e9e1d0"), "chair_ombre": Color("8d8273"), "chair_reflet": Color("fffaf0"),
		"chapeau": Color("7c4aa6"), "chapeau_ombre": Color("3a2152"), "chapeau_reflet": Color("d9b7f5"),
		"fil": Color("f2eee4"), "lame": Color("c99a5e"),
		"verre": Color("bfe6f2"), "verre_ombre": Color("4c6b7a"), "verre_reflet": Color("ffffff"), "or": Color("f2c449")},
	2: {"sol": Color("3a2219"), "sol_clair": Color("5a3424"), "tache": Color("261510"), "brume": Color("e6b48a"),
		"argile": Color("a8583a"), "argile_ombre": Color("5e2b1d"), "argile_reflet": Color("e89a74"),
		"ronce": Color("b8314a"), "ronce_ombre": Color("5c1224"), "ronce_reflet": Color("f093a0"),
		"plume": Color("5a5f6a"), "plume_ombre": Color("26282e"), "plume_reflet": Color("b9c0cc"), "cendre": Color("c9c2b8")},
	3: {"sol": Color("13262b"), "sol_clair": Color("1d3a40"), "tache": Color("0b1a1e"), "brume": Color("bfe8e4"),
		"eau": Color("1f5a66"), "eau_clair": Color("3f8f98"), "eau_reflet": Color("c8f2ee"),
		"bois": Color("6f7d5a"), "bois_ombre": Color("34402c"), "bois_reflet": Color("c6d6a6"), "feuille": Color("a9c98e"),
		"roche": Color("7a8487"), "roche_ombre": Color("3a4246"), "roche_reflet": Color("d2dcdc"), "veine": Color("6fe0d0")},
	4: {"sol": Color("1a1416"), "sol_clair": Color("2a2023"), "tache": Color("0e0a0b"), "brume": Color("ffb070"),
		"bois": Color("4a3a36"), "bois_ombre": Color("1f1718"), "bois_reflet": Color("8c7a72"), "cendre": Color("bdb4ad")},
}


static func c(etage: int, nom: String) -> Color:
	return ETAGE[etage][nom]


## Palette {clair, ombre, reflet} d'une matière d'étage (nom, nom_ombre, nom_reflet).
static func pal(etage: int, nom: String) -> Dictionary:
	var e: Dictionary = ETAGE[etage]
	return {"clair": e[nom], "ombre": e[nom + "_ombre"], "reflet": e.get(nom + "_reflet", e[nom].lightened(0.5))}


## Fil de mycélium (blanc), de a vers b, ondulé, épaisseur w (repère local).
static func hypha(ci: CanvasItem, xf: Transform2D, a: Vector2, b: Vector2, w: float, col: Color, wave := 4.0, salt := 0.0) -> void:
	var pts := PackedVector2Array()
	var n := (b - a).normalized().orthogonal()
	for i in 7:
		var u := i / 6.0
		pts.append(a.lerp(b, u) + n * sin(u * PI * 2.0 + salt) * wave * sin(u * PI))
	Ink.brush(ci, xf, pts, w, col, 0.6, 0.6)


## Éclat de verre : losange irrégulier, centre p, taille s, angle a ; reflet en arête.
static func shard(ci: CanvasItem, xf: Transform2D, p: Vector2, s: float, a: float, etage := 1, light := 1.0) -> void:
	var pts := PackedVector2Array([Vector2(0, -s), Vector2(s * 0.38, -s * 0.1), Vector2(s * 0.12, s * 0.7), Vector2(-s * 0.3, s * 0.15)])
	var t := Transform2D(a, p)
	Ink.part(ci, xf, t * pts, {"clair": Color(c(etage, "verre"), 0.85), "ombre": Color(c(etage, "verre_ombre"), 0.85), "reflet": c(etage, "verre_reflet")}, 1.0, light)
	Ink.brush(ci, xf, PackedVector2Array([t * Vector2(0, -s * 0.85), t * Vector2(s * 0.06, s * 0.45)]), 0.9, Color(1, 1, 1, 0.8))


## Rayon de lumière renvoyé (verre, masque) : un fuseau transparent de p dans la direction a.
static func ray(ci: CanvasItem, xf: Transform2D, p: Vector2, a: float, l: float, w: float, col: Color, k := 1.0) -> void:
	if Ink.mono or k <= 0.0 or (Ink.trace >= 0.0 and Ink.pen() <= 0.0):
		return
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	for i in 3:
		var ww := w * (1.0 - i * 0.3)
		var poly := PackedVector2Array([p + n * ww * 0.15, p + d * l + n * ww, p + d * l - n * ww, p - n * ww * 0.15])
		ci.draw_colored_polygon(xf * poly, Color(col, 0.10 * k))


## Corps annelé (Rhizome) le long d'un chemin pts : segments ronds de rayon r(u), épines en dos.
static func coil(ci: CanvasItem, xf: Transform2D, pts: PackedVector2Array, r0: float, r1: float, pal_: Dictionary, thorn_col: Color, salt := 0.0) -> void:
	var n := pts.size()
	for i in n:
		var u := float(i) / maxf(n - 1, 1)
		var r := lerpf(r0, r1, u)
		var q := pts[i]
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		Ink.part(ci, xf, Ink.oval(q, r, r * 0.86, 16, d.angle()), pal_, 2.0, 0.9, 0.7)
		if i % 2 == 0:
			var up := -d.orthogonal() if d.orthogonal().y > 0 else d.orthogonal()
			Ink.part(ci, xf, Ink.thorn(q + up * r * 0.8, up.angle() + 0.3 * sin(i + salt), r * 0.9, r * 0.45, 0.2), {"clair": thorn_col.lightened(0.2), "ombre": thorn_col.darkened(0.4)}, 1.2, 0.8, 0.0)
		# Anneau : une ride sombre en travers.
		Ink.brush(ci, xf, PackedVector2Array([q + d.orthogonal() * r * 0.8 - d * r * 0.25, q - d * r * 0.3, q - d.orthogonal() * r * 0.8 - d * r * 0.25]), 1.4, Color(pal_["ombre"].darkened(0.35), 0.9))


## Trou dans un mur de terre (le corps en sort) : bourrelet d'argile, cœur noir.
static func hole(ci: CanvasItem, xf: Transform2D, p: Vector2, rx: float, ry: float, etage := 2) -> void:
	Ink.part(ci, xf, Ink.lumpy(p, rx * 1.3, ry * 1.3, 20, 0.12, 7.0, p.x), pal(etage, "argile"), 2.2)
	Ink.flat(ci, xf, Ink.lumpy(p, rx, ry, 18, 0.1, 5.0, p.y), c(etage, "tache").darkened(0.4))


## Bloc de roche anguleux (Socle) : polygone à facettes, une arête claire.
static func rock(ci: CanvasItem, xf: Transform2D, cen: Vector2, rx: float, ry: float, salt: float, pal_: Dictionary, ink := 2.2) -> void:
	var pts := PackedVector2Array()
	var n := 7
	for i in n:
		var a := TAU * i / n + salt
		var m := 0.78 + 0.22 * absf(sin(i * 2.3 + salt * 3.1))
		pts.append(cen + Vector2(cos(a) * rx, sin(a) * ry) * m)
	Ink.part(ci, xf, pts, pal_, ink, 1.0, 0.5)


## Fente de braise (fissure) le long de pts, qui couve (glow 0 → 1).
static func crack(ci: CanvasItem, xf: Transform2D, pts: PackedVector2Array, w: float, glow: float) -> void:
	if not Ink.mono and glow > 0.0:
		Ink.brush(ci, xf, pts, w * 3.2, Color(Art.bc("braise"), 0.25 * glow))
	Ink.brush(ci, xf, pts, w + 1.0, Ink.encre())
	Ink.brush(ci, xf, pts, w * 0.7, Art.bc("braise").lerp(Art.bc("braise_coeur"), glow * 0.6))


## Œil de braise rond (yeux multiples des vraies formes) : r, ouverture open (0 fermé → 1).
static func eye(ci: CanvasItem, xf: Transform2D, p: Vector2, r: float, open: float, glow: float) -> void:
	var h := r * maxf(open, 0.08)
	Ink.ember(ci, xf, PackedVector2Array([p + Vector2(-r, 0), p + Vector2(0, -h), p + Vector2(r, 0), p + Vector2(0, h)]), glow)


## Gouttes / jets d'eau (Buveur) : arc de gouttes de p dans la direction a.
static func jet(ci: CanvasItem, xf: Transform2D, p: Vector2, a: float, l: float, s: float, t: float, etage := 3, k := 1.0) -> void:
	if Ink.mono or k <= 0.0 or (Ink.trace >= 0.0 and Ink.pen() <= 0.0):
		return
	var d := Vector2.from_angle(a)
	for i in 9:
		var u := fposmod(i / 9.0 + t * 0.8, 1.0)
		var q := p + d * l * u + Vector2(0, 0.9 * l * u * u)
		var sc := xf.get_scale().abs().x
		ci.draw_circle(xf * q, s * (1.0 - 0.5 * u) * sc + 0.6, Color(c(etage, "eau_reflet"), 0.75 * k * (1.0 - u * 0.6)))


## Ondes à la surface de l'eau autour de p (ellipses aplaties).
static func ripples(ci: CanvasItem, xf: Transform2D, p: Vector2, r: float, n: int, t: float, col: Color) -> void:
	if Ink.mono or (Ink.trace >= 0.0 and Ink.pen() <= 0.0):
		return
	for i in n:
		var u := fposmod(t * 0.4 + i / float(n), 1.0)
		var pts := Ink.oval(p, r * (0.4 + u), r * (0.4 + u) * 0.28, 28)
		pts.append(pts[0])
		ci.draw_polyline(xf * pts, Color(col, 0.55 * (1.0 - u)), 1.4 * xf.get_scale().abs().x, true)


## Cendre qui s'envole (souffle du Harfang terré, mort, fond) : flocons gris de p, direction dir.
static func ash_flakes(ci: CanvasItem, xf: Transform2D, p: Vector2, dir: Vector2, spread: float, n: int, t: float, s: float, col: Color, k := 1.0) -> void:
	if Ink.mono or k <= 0.0 or (Ink.trace >= 0.0 and Ink.pen() <= 0.0):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.x * 13.0 + p.y * 7.0) + n
	for i in n:
		var u := fposmod(rng.randf() + t * 0.3, 1.0)
		var side := rng.randf_range(-1.0, 1.0)
		var q := p + dir * u + dir.orthogonal() * side * spread * u
		var sz := s * rng.randf_range(0.6, 1.4) * xf.get_scale().abs().x
		var w := xf * q
		ci.draw_colored_polygon(PackedVector2Array([w + Vector2(-sz, 0), w + Vector2(0, -sz * 0.6), w + Vector2(sz, 0), w + Vector2(0, sz * 0.6)]), Color(col, k * (0.85 - 0.6 * u)))
