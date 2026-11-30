## Ce qui entoure l'Esprit masqué (états passagers, renaissance, barre de vie), dessiné à l'encre comme
## lui (30/11, suite de la direction B) : des cercles « au pinceau » faits de deux ou trois traits effilés
## qui se chevauchent, des feuilles cernées, des pousses courbes. Plus aucun cercle ni trait de compas.
## Tout est déterministe : t et les graines fixent le dessin (tests visuels).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const O = preload("res://scripts/creature_art/heros/organique.gd")
const Esprit = preload("res://scripts/creature_art/heros/esprit.gd")

const FEUILLE := {"clair": Color("9cc46a"), "ombre": Color("5d7f3c")}


## Arc au pinceau autour de c : rayon qui ondule un peu, trait effilé aux deux bouts. sy écrase en
## ellipse (au sol). Retourne les points (pour y poser des épines).
static func arc(ci: CanvasItem, c: Vector2, rad: float, a0: float, span: float, w: float, col: Color, seed: float, sy := 1.0) -> PackedVector2Array:
	var n := maxi(6, int(span * 5.0))
	var pts := PackedVector2Array()
	for i in n + 1:
		var u := i / float(n)
		var a := a0 + span * u
		var rr := rad * (1.0 + 0.035 * sin(a * 3.0 + seed) + 0.02 * sin(a * 7.0 + seed * 2.0))
		pts.append(c + Vector2(cos(a), sin(a) * sy) * rr)
	Ink.brush(ci, Transform2D.IDENTITY, pts, w, col, 0.0, 0.0)
	return pts


## Cercle au pinceau : trois traits qui se chevauchent, pas tout à fait fermés (geste de la main).
static func ring(ci: CanvasItem, c: Vector2, rad: float, w: float, col: Color, seed: float, sy := 1.0, rot := 0.0) -> void:
	for i in 3:
		var a0 := rot + seed + i * TAU / 3.0 + 0.3 * O.h1(i, seed)
		arc(ci, c, rad * (1.0 + 0.012 * (i - 1)), a0, TAU / 3.0 + 0.3, w * (0.8 + 0.3 * O.h1(i + 4, seed)), col, seed, sy)


## Feuille cernée d'encre (forme de la charte), base b, pointe vers a.
static func leaf(ci: CanvasItem, b: Vector2, a: float, l: float, pal: Dictionary, alpha := 1.0, curl := 0.08) -> void:
	if l < 0.6 or alpha <= 0.01:
		return
	var pts := Ink.leaf(b, a, l, l * 0.48, curl)
	if alpha < 0.98:
		ci.draw_colored_polygon(pts, Color(pal["clair"], alpha))
		return
	O.part(ci, Transform2D.IDENTITY, pts, pal, 0.55, 1.0, 0.0)
	Ink.brush(ci, Transform2D.IDENTITY, PackedVector2Array([b, b + Vector2.from_angle(a + curl) * l * 0.8]), maxf(l * 0.06, 0.5), Color(pal["ombre"].darkened(0.25), 0.8), 0.0, 0.0)


## Coup reçu : un cercle d'encre rouge qui s'ouvre, déchiré, et des éclats d'épine qui partent.
static func hurt(ci: CanvasItem, core: Vector2, r: float, k: float) -> void:
	var u := 1.0 - k
	var col := Color(Art.c("danger"), 0.9 * k)
	var rad := r * (1.1 + 0.6 * u)
	for i in 2:
		arc(ci, core, rad * (1.0 + 0.04 * i), 0.4 + i * PI, PI * 0.82, maxf(r * 0.13, 1.6), col, 3.1 + i)
	for i in 5:
		var a := 0.9 + i * TAU / 5.0 + 0.4 * O.h1(i, 2.0)
		var d := Vector2.from_angle(a)
		var q := core + d * rad * (1.05 + 0.35 * u)
		Ink.brush(ci, Transform2D.IDENTITY, PackedVector2Array([q, q + d * r * 0.25, q + d.rotated(0.25) * r * 0.42]), maxf(r * 0.09, 1.1), col, 0.6, 0.0)


## Vie basse : une couronne de ronce au pinceau qui bat (épines vers le héros), halo de sang.
static func low(ci: CanvasItem, core: Vector2, r: float, low_k: float, pulse: float) -> void:
	var col := Color(Art.c("danger"), (0.3 + 0.55 * pulse) * low_k)
	var rad := r * (1.35 + 0.25 * pulse)
	var w := maxf(r * 0.1, 1.4)
	for i in 3:
		var pts := arc(ci, core, rad, 1.1 + i * TAU / 3.0, TAU / 3.0 + 0.35, w * (0.85 + 0.25 * (i % 2)), col, 5.7 + i)
		for j in 3:
			var q := pts[int((j + 0.5) / 3.0 * (pts.size() - 1))]
			var d := (core - q).normalized()
			Ink.brush(ci, Transform2D.IDENTITY, PackedVector2Array([q - d.orthogonal() * w * 0.6, q + d * r * 0.2]), w * 0.9, col, 0.9, 0.0)
	Ink.halo(ci, core, r * 0.5 * (1.0 + 0.3 * pulse), Art.c("danger"), low_k * pulse)


## Voile de sève (invulnérable) : un cercle au pinceau, pâle, et six feuilles cernées qui tournent.
static func shield(ci: CanvasItem, p: Vector2, r: float, t: float, k: float) -> void:
	ring(ci, p, r * 1.55, maxf(r * 0.08, 1.1), Color(Art.ec("seve", "clair"), 0.3 * k), t * 0.4)
	var pal := {"clair": Color(Art.ec("seve", "clair"), 1.0), "ombre": Art.ec("seve")}
	for i in 6:
		var a := t * 1.8 + i * TAU / 6.0
		var q := p + Vector2.from_angle(a) * r * 1.55
		leaf(ci, q - Vector2.from_angle(a + PI / 2.0) * r * 0.14, a + PI / 2.0, r * 0.32, pal, 0.6 * k)


## Lancer : un éventail de traits de pinceau courbes qui partent de la main.
static func cast_rays(ci: CanvasItem, hand: Vector2, facing: float, r: float, k: float, col: Color) -> void:
	for i in 5:
		var a: float = facing + (i - 2) * 0.35
		var d := Vector2.from_angle(a)
		var l := r * (0.85 + 0.5 * k) * (0.8 + 0.3 * O.h1(i, 7.0))
		var b := hand + d * r * 0.45
		var pts := PackedVector2Array([b, b + d * (l - r * 0.45) * 0.5 + d.orthogonal() * r * 0.06 * (i - 2), hand + d * l])
		Ink.brush(ci, Transform2D.IDENTITY, pts, maxf(r * 0.1, 1.2), Color(col.lightened(0.2), 0.85 * k), 0.3, 0.0)


## Changement de tenue : un cercle de sève au pinceau qui s'ouvre, feuilles de la nouvelle branche.
static func morph(ci: CanvasItem, core: Vector2, r: float, t: float, m: float, acc: Color) -> void:
	var u := 1.0 - m
	ring(ci, core, r * (0.8 + 2.4 * Anim.ease_out(u)), maxf(r * 0.12, 1.4), Color(Art.ec("seve", "clair"), 0.8 * m), 1.3)
	for i in 8:
		var a := i * TAU / 8.0 + t * 0.6
		var q := core + Vector2.from_angle(a) * r * (0.6 + 2.0 * u) + Vector2(0, r * 0.6 * u * u)
		var c := acc if i % 2 == 0 else Art.ec("seve", "clair")
		leaf(ci, q, a + u * 4.0, r * 0.3, {"clair": c, "ombre": c.darkened(0.35)}, m)


## « Chez soi » : un tapis de mousse aux bords doux, des touffes d'herbe effilées, des lueurs qui montent.
static func home(ci: CanvasItem, p: Vector2, r: float, t: float) -> void:
	var col := Art.ec("racine", "clair")
	var c := p + Vector2(0, r * 0.6)
	var mat := O.smooth(O.wobble(Ink.oval(c, r * 1.5, r * 0.55, 14), r * 0.08, 2.0), 3)
	ci.draw_colored_polygon(mat, Color(col, 0.22))
	ci.draw_colored_polygon(O.smooth(Ink.oval(c + Vector2(r * 0.1, -r * 0.05), r * 0.9, r * 0.3, 10), 3), Color(col, 0.14))
	for i in 5:
		var a := i * TAU / 5.0 + 0.4
		var q := p + Vector2(cos(a) * r * 1.3, r * 0.6 + sin(a) * r * 0.45)
		for j in 3:
			var lean := (j - 1) * 0.35 + 0.15 * sin(t * 1.3 + i)
			var tip := q + Vector2.from_angle(-PI / 2.0 + lean) * r * (0.28 + 0.08 * O.h1(i * 3 + j, 1.0))
			var mid := q.lerp(tip, 0.5) + Vector2(lean * r * 0.06, 0)
			Ink.brush(ci, Transform2D.IDENTITY, PackedVector2Array([q, mid, tip]), maxf(r * 0.08, 1.0), Color(col, 0.85), 0.8, 0.0)
	for i in 3:
		var k := fposmod(t * 0.6 + i / 3.0, 1.0)
		var q := p + Vector2(sin(i * 2.3 + t) * r * 1.1, r * 0.4 - k * r * 2.2)
		Ink.halo(ci, q, r * 0.22 * (1.0 - k * 0.5), Art.ec("seve", "clair"), 1.2 * (1.0 - k))
		ci.draw_circle(q, r * 0.07 * (1.0 - k * 0.5), Color(Art.ec("seve", "clair"), 0.9 * (1.0 - k)))


## Renaissance, premier temps (k de 0 à 1) : la graine du masque, posée sur une butte de terre, se
## fend le long de sa fente ; la pousse en sort, ses deux cotylédons s'ouvrent.
static func sprout(ci: CanvasItem, p: Vector2, r: float, t: float, k: float) -> void:
	var g := Anim.ease_out(clampf(k / 0.55, 0.0, 1.0))
	var ground := p + Vector2(0, r * 0.55)
	# Butte de terre (et sa lèvre d'encre).
	var mound := O.smooth(PackedVector2Array([ground + Vector2(-r * 0.95, r * 0.12), ground + Vector2(-r * 0.4, -r * 0.16), ground + Vector2(r * 0.35, -r * 0.18), ground + Vector2(r * 0.95, r * 0.1), ground + Vector2(0, r * 0.3)]), 4)
	O.part(ci, Transform2D.IDENTITY, mound, {"clair": Color("8a6a4a"), "ombre": Color("5a4330")}, 0.7, 1.0, 0.0)
	# La graine (forme du masque, en petit), qui s'ouvre en deux valves le long de la fente.
	var seed_c := ground + Vector2(0, -r * 0.3)
	var rm := r * 0.36
	var open := Anim.ease_out(clampf((k - 0.15) / 0.5, 0.0, 1.0))
	var shell := Esprit.mask_shape(Vector2.ZERO, rm)
	for sgn: int in [-1, 1]:
		# Demi-coque : du sommet (indice 18) au bas (6) par la droite, ou du bas au sommet par la gauche.
		var half := PackedVector2Array()
		for j in 13:
			half.append(shell[(18 + j) % 24] if sgn > 0 else shell[6 + j])
		var xf := Transform2D(sgn * 0.75 * open, seed_c + Vector2(sgn * rm * 0.35 * open, rm * 0.25 * open))
		O.part(ci, Transform2D.IDENTITY, xf * half, Esprit.MASQUE, 0.6, 1.0, 0.4)
	if open < 0.15:
		# Graine encore fermée : sa fente luit.
		var top := seed_c + Vector2(0, -rm * 0.95)
		O.jag(ci, Transform2D.IDENTITY, PackedVector2Array([top, seed_c + Vector2(rm * 0.08, -rm * 0.3), seed_c + Vector2(-rm * 0.05, rm * 0.2)]), rm * 0.09, Art.ec("seve", "clair"))
		Ink.halo(ci, seed_c, r * 0.6, Art.ec("seve", "clair"), 1.0 + sin(t * 6.0))
	if g <= 0.02:
		return
	# Tige courbe, puis deux cotylédons qui se déplient.
	var sway := 0.12 * sin(t * 2.4)
	var base := seed_c + Vector2(0, -rm * 0.2)
	var tip := base + Vector2(r * (0.1 + sway) * g, -r * 1.15 * g)
	var stem := PackedVector2Array([base, base.lerp(tip, 0.5) + Vector2(-r * 0.12 * g, 0), tip])
	Ink.brush(ci, Transform2D.IDENTITY, stem, maxf(r * 0.2, 2.2), Ink.encre(), 0.6, 0.2)
	Ink.brush(ci, Transform2D.IDENTITY, stem, maxf(r * 0.12, 1.4), FEUILLE["ombre"].lightened(0.1), 0.6, 0.2)
	var unf := Anim.ease_out(clampf((k - 0.3) / 0.6, 0.0, 1.0))
	for sgn: int in [-1, 1]:
		var a := -PI / 2.0 + sgn * (0.25 + 1.0 * unf) + sway * 0.5
		leaf(ci, tip, a, r * (0.25 + 0.4 * unf), FEUILLE, 1.0, -0.1 * sgn)
	# Le cœur de sève au bout de la pousse.
	Ink.halo(ci, tip, r * 0.45 * g, Art.ec("seve", "clair"), 1.5)
	ci.draw_circle(tip, r * 0.1 * g, Art.ec("seve", "clair"))


## Barre de vie : une tige au pinceau sous les pieds ; la sève la remplit, une feuille au bout du plein.
static func life_bar(ci: CanvasItem, ratio: float, y: float, w: float, danger: bool) -> void:
	var a := Vector2(-w / 2.0, y)
	var b := Vector2(w / 2.0, y)
	var bend := Vector2(0, 0.8)
	Ink.brush(ci, Transform2D.IDENTITY, PackedVector2Array([a, a.lerp(b, 0.5) + bend, b]), 6.0, Art.c("contour"), 0.7, 0.7)
	if ratio <= 0.0:
		return
	var col := Art.c("danger") if danger else Art.c("accent")
	var e := a.lerp(b, ratio) + bend * 4.0 * ratio * (1.0 - ratio)
	var m := a.lerp(e, 0.5) + bend * 0.8
	Ink.brush(ci, Transform2D.IDENTITY, PackedVector2Array([a + Vector2(0.5, 0), m, e]), 3.6, col, 0.85, 0.95)
	Ink.brush(ci, Transform2D.IDENTITY, PackedVector2Array([a + Vector2(1.5, -0.8), m + Vector2(0, -0.9), e + Vector2(-0.5, -0.9)]), 1.0, Color(1, 1, 1, 0.3), 0.0, 0.0)
	if ratio > 0.08:
		var pal := {"clair": col.lightened(0.25), "ombre": col.darkened(0.2)}
		leaf(ci, e + Vector2(-0.5, -0.5), -PI / 2.0 + 0.7, 5.0, pal, 1.0, 0.05)
