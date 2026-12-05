## Masques d'avant : les dix masques fendus des Porte-Graine d'avant (secrets, data/masques.json), chacun avec un trait de sa zone, dessinés au code en DA Herbier.
##
## Un masque se dessine centré en mc, rayon rm (unités locales, comme le masque du héros dans esprit.gd),
## regard vers +x (3/4). o : « glow » (0 à 1, lueur des fentes des yeux : faible au sol ou accroché, plus
## vive porté), « t » (temps, pour ce qui bouge). Tous sont fendus (la fente des Porte-Graine), tous ont
## des fentes pour les yeux, jamais de sourcils ni d'yeux ronds.
##   ronce  : bois sombre, crête d'épines au front, liane de ronce et une baie en larme ;
##   spore  : chapeau de champignon à pois qui déborde du front, lamelles sous le bord ;
##   seve   : goutte de résine ambrée, veines claires, deux pétales au menton ;
##   vent   : long masque de plumes, franges en rangs sur les joues, plume fichée au front ;
##   aube   : verre doré, liseré d'or, auréole brisée et antennes de phalène ;
##   racine : pierre d'écorce lourde et carrée, mousse au front, racines qui pendent du menton ;
##   etage1 : terre de l'humus, trous de vers, une luciole prise dans la fente ;
##   etage2 : argile en plaques montées comme un mur, fentes des yeux en portes ;
##   etage3 : galet mouillé de la nappe, lignes de marée, goutte au menton, coquille ;
##   fond   : bois noirci par la Flétrissure, fentes de braise, cendre qui s'en détache.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const K = preload("res://scripts/creature_art/heros/commun.gd")
const O = preload("res://scripts/creature_art/heros/organique.gd")
const Signe = preload("res://scripts/world_art/signe_porte_graine.gd")

const IDS := ["ronce", "spore", "seve", "vent", "aube", "racine", "etage1", "etage2", "etage3", "fond"]

## Bois du masque (clair, ombre, reflet) et lueur des fentes, par masque.
const PAL := {
	"ronce": [Color("6e7a4a"), Color("3f4a2a"), Color("a7b27a"), Color("d9475c")],
	"spore": [Color("d9c7d6"), Color("9c86a0"), Color("f6eef4"), Color("b48ad6")],
	"seve": [Color("e0a75a"), Color("a86a2a"), Color("ffe0a6"), Color("ffd37a")],
	"vent": [Color("c9ccd0"), Color("858b94"), Color("f2f3f5"), Color("9fd0e8")],
	"aube": [Color("f1e6c4"), Color("c8b27a"), Color("fffaf0"), Color("ffe27a")],
	"racine": [Color("9a958a"), Color("5f5a52"), Color("cfcabc"), Color("9fd46a")],
	"etage1": [Color("7a5a40"), Color("45301f"), Color("a88a68"), Color("c8f07a")],
	"etage2": [Color("b0785a"), Color("6e4430"), Color("d8a88a"), Color("f0c070")],
	"etage3": [Color("7aa6a0"), Color("3f6a6a"), Color("bfe0da"), Color("8ae6e0")],
	"fond": [Color("3e3836"), Color("1e1a1a"), Color("6a605a"), Color("ff7a3a")],
}


static func pal(id: String) -> Dictionary:
	var p: Array = PAL.get(id, PAL["ronce"])
	return {"clair": p[0], "ombre": p[1], "reflet": p[2]}


## Lueur des fentes du masque (couleur de sa zone).
static func glow_color(id: String) -> Color:
	return (PAL.get(id, PAL["ronce"]) as Array)[3]


## Contour du masque (local), propre à chacun.
static func shape(id: String, mc: Vector2, rm: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 28
	for i in n:
		var a := TAU * i / n
		var d := Vector2(cos(a), sin(a))
		var r := Vector2(rm * 0.88, rm)
		match id:
			"ronce":
				# Graine anguleuse, menton en pointe.
				if d.y > 0.0:
					r.x *= 1.0 - 0.35 * d.y * d.y
					r.y *= 1.0 + 0.15 * d.y
			"spore":
				# Rond et court : le chapeau couvre le haut.
				r = Vector2(rm * 0.92, rm * 0.86)
			"seve":
				# Goutte : pointe en haut, ventre en bas.
				if d.y < 0.0:
					r.x *= 1.0 - 0.6 * d.y * d.y
					r.y *= 1.0 + 0.3 * pow(-d.y, 3.0)
				else:
					r.x *= 1.06
			"vent":
				# Long et étroit, comme une tête d'oiseau de nuit vue de trois quarts.
				r = Vector2(rm * 0.72, rm * 1.18)
				if d.y > 0.0:
					r.x *= 1.0 - 0.45 * d.y * d.y
			"aube":
				# Ovale fin, presque une aile repliée.
				r = Vector2(rm * 0.82, rm * 1.05)
				r.x *= 1.0 + 0.12 * absf(sin(a * 2.0))
			"racine":
				# Pierre lourde, presque carrée.
				var s := maxf(absf(d.x), absf(d.y))
				r = Vector2(rm * 0.95, rm * 1.02) * lerpf(1.0, 1.0 / maxf(s, 0.01), 0.55)
				r = r.clamp(Vector2.ZERO, Vector2(rm * 1.08, rm * 1.12))
			"etage1":
				# Motte bosselée.
				r *= 1.0 + 0.07 * sin(a * 5.0 + 1.3)
			"etage2":
				# Bouclier d'argile : haut plat, menton large.
				if d.y < -0.55:
					r.y *= 0.82 / maxf(-d.y, 0.6)
				r.x *= 1.04
			"etage3":
				# Galet poli, plus large que haut.
				r = Vector2(rm * 1.0, rm * 0.9)
				r *= 1.0 + 0.04 * sin(a * 3.0)
			"fond":
				# Graine fanée : bords rongés.
				if d.y < 0.0:
					r.x *= 1.0 - 0.4 * d.y * d.y
				r *= 1.0 - 0.08 * absf(sin(a * 7.0 + 0.4))
		r.x *= 1.0 + (0.06 if d.x < 0.0 else -0.04) * absf(d.x)
		pts.append(mc + d * r)
	return pts


## Fente des Porte-Graine : chaque masque est fendu à sa façon (points locaux, du haut vers le bas).
static func crack(id: String, mc: Vector2, rm: float) -> PackedVector2Array:
	var xs: Array = {
		"ronce": [0.05, 0.14, 0.02, 0.16, 0.1],
		"spore": [-0.2, -0.08, -0.22, -0.1, -0.16],
		"seve": [0.12, 0.02, 0.15, 0.06, 0.12],
		"vent": [0.2, 0.28, 0.16, 0.3, 0.24],
		"aube": [0.0, 0.12, -0.04, 0.1, 0.02],
		"racine": [-0.3, -0.18, -0.34, -0.2, -0.28],
		"etage1": [0.3, 0.18, 0.34, 0.22, 0.3],
		"etage2": [0.08, 0.08, 0.2, 0.2, 0.1],
		"etage3": [-0.1, 0.04, -0.14, 0.0, -0.08],
		"fond": [0.1, -0.06, 0.2, -0.02, 0.16],
	}.get(id, [0.1, 0.16, 0.08, 0.2, 0.12])
	var top := -1.05 if id != "etage3" else -0.88
	var out := PackedVector2Array()
	for i in 5:
		out.append(mc + Vector2(rm * float(xs[i]), lerpf(rm * top, rm * 0.92, i / 4.0)))
	return out


## Taille du signe des Porte-Graine au front (part du rayon du masque).
const SIGN_SCALE := 0.032


## Place du signe au front : du côté de la fente qui laisse le plus de place.
static func sign_pos(id: String, mc: Vector2, rm: float) -> Vector2:
	var cx: float = crack(id, mc, rm)[1].x - mc.x
	var x := cx - rm * 0.3 if cx > -rm * 0.05 else cx + rm * 0.3
	return mc + Vector2(x, -rm * 0.56)


## Dessine le masque id. xf : transformation vers la toile (comme esprit.gd).
static func draw(ci: CanvasItem, xf: Transform2D, mc: Vector2, rm: float, id: String, o := {}) -> void:
	var t: float = o.get("t", 0.0)
	var gk: float = o.get("glow", 0.4)
	var pl := pal(id)
	var gl := glow_color(id)
	var u := xf.get_scale().abs().x
	var sd := 31.0 + IDS.find(id) * 7.0
	# Derrière le masque : ce qui dépasse en arrière (plumes, auréole, chapeau).
	match id:
		"aube":
			if not Ink.mono:
				Ink.halo(ci, xf * (mc + Vector2(-rm * 0.1, -rm * 0.2)), rm * 1.6 * u, gl, 0.35 + 0.4 * gk)
			# Auréole brisée : un arc d'or ouvert, une pièce manque.
			var arc := PackedVector2Array()
			for i in 9:
				var a := -PI * 0.92 + PI * 0.62 * i / 8.0
				arc.append(mc + Vector2(-rm * 0.1, -rm * 0.15) + Vector2.from_angle(a) * rm * 1.38)
			Ink.brush(ci, xf, arc, 2.4, Color("c8a24a"), 0.5, 0.5)
			var arc2 := PackedVector2Array()
			for i in 5:
				var a := -PI * 0.12 + PI * 0.2 * i / 4.0 - PI * 0.12
				arc2.append(mc + Vector2(-rm * 0.1, -rm * 0.15) + Vector2.from_angle(a) * rm * 1.38)
			Ink.brush(ci, xf, arc2, 2.0, Color("c8a24a"), 0.3, 0.8)
		"vent":
			# Franges de plumes en rangs, des deux côtés.
			for j in 4:
				for sgn in [-1.0, 1.0]:
					var b := mc + Vector2(sgn * rm * 0.6, -rm * 0.5 + j * rm * 0.36)
					var f := Ink.leaf(b, PI * (0.5 - sgn * 0.42) + j * 0.04 * sgn, rm * (0.62 - j * 0.06), rm * 0.26, 0.04 * sgn)
					O.opart(ci, xf, f, {"clair": Color("b7bcc4"), "ombre": Color("6f7680")}, 0.9, sd + j * 2.0 + sgn, 0, 0.15, 2)
	var outline := shape(id, mc, rm)
	O.opart(ci, xf, outline, pl, 2.0, sd, 0, 0.12, 2)
	var w := xf * O.smooth(outline, 2)
	if not Ink.mono:
		# Joue fuyante : un croissant d'ombre côté arrière, comme le masque du héros.
		for poly in Geometry2D.intersect_polygons(w, xf * Ink.oval(mc + Vector2(-rm * 0.62, rm * 0.05), rm * 0.5, rm * 1.05, 24)):
			Ink._poly(ci, poly, Color(pl["ombre"], 0.45))
	# Trait de la zone, sur la face.
	_face(ci, xf, id, mc, rm, pl, gl, t, gk, u, sd)
	# Le signe des Porte-Graine, gravé au front, à côté de la fente (worldbuilding W5).
	Signe.draw(ci, sign_pos(id, mc, rm), rm * SIGN_SCALE, Color(Ink.encre(), 0.6), maxf(0.7, 0.75 * u * rm / 13.0), xf)
	# La fente : bord d'encre, lueur faible (un masque d'avant ne vit plus que par elle).
	var cr := crack(id, mc, rm)
	O.jag(ci, xf, cr, 2.0, Ink.encre())
	if not Ink.mono:
		Ink.halo(ci, xf * cr[2], rm * 0.35 * u, gl, 0.25 + 0.5 * gk)
	O.jag(ci, xf, cr, 0.7, Color(gl, 0.55 + 0.4 * gk))
	# Fentes des yeux : jamais d'yeux ronds ni de sourcils.
	var e1 := mc + Vector2(-rm * 0.16, -rm * 0.08)
	var e2 := mc + Vector2(rm * 0.48, -rm * 0.1)
	var tilt := -0.22
	var l1 := 7.6
	var l2 := 5.0
	match id:
		"vent":
			tilt = -0.42
			l1 = 8.6
		"racine":
			tilt = 0.0
			l1 = 6.6
			l2 = 4.6
		"etage2":
			tilt = 0.0
		"fond":
			tilt = 0.1
		"spore":
			e1.y += rm * 0.12
			e2.y += rm * 0.12
	var sc := rm / 13.0
	if id == "etage2":
		# Les yeux sont deux portes : des fentes droites, hautes, aux linteaux d'argile.
		for e: Vector2 in [e1, e2]:
			var hw := rm * (0.12 if e == e1 else 0.09)
			Ink.flat(ci, xf, PackedVector2Array([e + Vector2(-hw, rm * 0.16), e + Vector2(-hw, -rm * 0.12), e + Vector2(0, -rm * 0.2), e + Vector2(hw, -rm * 0.12), e + Vector2(hw, rm * 0.16)]), Ink.encre(), 0.6)
			if not Ink.mono:
				Ink.halo(ci, xf * e, rm * 0.3 * u, gl, 0.3 + 0.6 * gk)
				ci.draw_line(xf * (e + Vector2(0, -rm * 0.1)), xf * (e + Vector2(0, rm * 0.12)), Color(gl, 0.5 + 0.4 * gk), maxf(1.0, hw * 0.7 * u))
	else:
		K.slit(ci, xf, e1, tilt, l1 * sc, 4.0 * sc, gl, 0.25 + 0.6 * gk)
		K.slit(ci, xf, e2, tilt - 0.12, l2 * sc, 3.2 * sc, gl, 0.25 + 0.6 * gk)
	# Devant le masque : ce qui le couvre (chapeau, crête, racines).
	_front(ci, xf, id, mc, rm, pl, gl, t, gk, u, sd)


## Ornements sur la face (sous la fente).
static func _face(ci: CanvasItem, xf: Transform2D, id: String, mc: Vector2, rm: float, pl: Dictionary, gl: Color, t: float, gk: float, u: float, sd: float) -> void:
	match id:
		"ronce":
			# Liane de ronce en travers de la joue, avec ses épines.
			var vine := PackedVector2Array([mc + Vector2(-rm * 0.8, rm * 0.1), mc + Vector2(-rm * 0.3, rm * 0.42), mc + Vector2(rm * 0.2, rm * 0.3), mc + Vector2(rm * 0.75, rm * 0.55)])
			Ink.brush(ci, xf, vine, 2.4, Ink.encre(), 0.6, 0.6)
			Ink.brush(ci, xf, vine, 1.3, Color("5d7a3a"), 0.6, 0.6)
			for i in 4:
				var b := vine[0].lerp(vine[3], (i + 0.5) / 4.0) + Vector2(0, rm * 0.08 * sin(i * 2.1))
				Ink.flat(ci, xf, Ink.thorn(b, -PI * 0.5 + (0.4 if i % 2 == 0 else -0.5), rm * 0.22, rm * 0.1), Color("2f3a1f"))
			# Une baie en larme sous l'œil.
			var e1 := mc + Vector2(-rm * 0.16, rm * 0.3)
			O.opart(ci, xf, Ink.oval(e1, rm * 0.13, rm * 0.15, 12), {"clair": Color("d9475c"), "ombre": Color("8a1f30"), "reflet": Color("ffd0d6")}, 0.9, sd + 3.0, 0, 0.0, 2)
		"spore":
			# Pois pâles sur la joue (la peau du champignon).
			for q: Vector3 in [Vector3(-0.45, 0.35, 0.1), Vector3(0.1, 0.55, 0.08), Vector3(0.55, 0.3, 0.07)]:
				Ink.flat(ci, xf, Ink.oval(mc + Vector2(rm * q.x, rm * q.y), rm * q.z, rm * q.z * 0.8, 10), Color("f6eef4"), 0.5)
		"seve":
			# Veines de résine claires qui descendent du front.
			for j in 3:
				var x := (-0.4 + 0.35 * j) * rm
				Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(x, -rm * 0.6), mc + Vector2(x + rm * 0.08, -rm * 0.1), mc + Vector2(x - rm * 0.04, rm * 0.5)]), 1.2, Color("fff0c8", 0.7), 0.0, 0.0)
			if not Ink.mono:
				Ink.halo(ci, xf * (mc + Vector2(-rm * 0.2, -rm * 0.3)), rm * 0.6 * u, Color("ffd37a"), 0.25)
		"aube":
			# Liseré d'or le long du bord, comme une vitre sertie.
			var ring := shape(id, mc, rm * 0.86)
			ring.append(ring[0])
			Ink.brush(ci, xf, ring, 1.1, Color("c8a24a"), 0.0, 0.0)
		"racine":
			# Veines de pierre et lichen.
			Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(-rm * 0.7, rm * 0.35), mc + Vector2(-rm * 0.3, rm * 0.5), mc + Vector2(rm * 0.1, rm * 0.4)]), 0.9, Color(pl["ombre"], 0.8), 0.0, 0.0)
			for q: Vector3 in [Vector3(0.45, 0.45, 0.12), Vector3(0.6, 0.3, 0.08)]:
				Ink.flat(ci, xf, Ink.lumpy(mc + Vector2(rm * q.x, rm * q.y), rm * q.z, rm * q.z * 0.8, 10, 0.3, 4.0), Color("b8c46a", 0.8))
		"etage1":
			# Trous de vers : petites galeries sombres, une luciole dans l'une.
			for q: Vector3 in [Vector3(-0.5, 0.4, 0.09), Vector3(0.0, 0.62, 0.07), Vector3(0.62, 0.38, 0.06), Vector3(-0.3, -0.55, 0.06)]:
				Ink.flat(ci, xf, Ink.oval(mc + Vector2(rm * q.x, rm * q.y), rm * q.z, rm * q.z * 0.8, 10), Color("2a1c12"))
			var fl := mc + Vector2(rm * 0.62, rm * 0.38)
			if not Ink.mono:
				Ink.halo(ci, xf * fl, rm * 0.4 * u, Color("c8f07a"), 0.5 + 0.4 * sin(t * 3.0))
			ci.draw_circle(xf * fl, maxf(0.8, rm * 0.05 * u), Color("eaffb0"))
		"etage2":
			# Plaques d'argile montées comme un mur (joints décalés).
			for j in 3:
				var y := -rm * 0.42 + j * rm * 0.42
				Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(-rm * 0.8, y + rm * 0.18), mc + Vector2(rm * 0.75, y + rm * 0.2)]), 0.9, Color(pl["ombre"], 0.7), 0.0, 0.0)
				var x := (-0.3 if j % 2 == 0 else 0.25) * rm
				Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(x, y + rm * 0.2), mc + Vector2(x, y + rm * 0.6)]), 0.9, Color(pl["ombre"], 0.7), 0.0, 0.0)
		"etage3":
			# Lignes de marée (l'eau a laissé ses traces), goutte au menton.
			for j in 3:
				var y := rm * (0.15 + 0.2 * j)
				var line := PackedVector2Array()
				for i in 6:
					line.append(mc + Vector2(rm * (-0.7 + 0.28 * i), y + rm * 0.05 * sin(i * 1.7 + j)))
				Ink.brush(ci, xf, line, 0.9, Color(pl["reflet"], 0.7), 0.0, 0.0)
			var dp := mc + Vector2(rm * 0.05, rm * 1.0 + rm * 0.12 * fposmod(t * 0.4, 1.0))
			O.opart(ci, xf, Ink.leaf(dp + Vector2(0, -rm * 0.2), PI * 0.5, rm * 0.26, rm * 0.15), {"clair": Color("bfe0da"), "ombre": Color("5a8a8a"), "reflet": Color.WHITE}, 0.7, sd + 5.0, 0, 0.0, 2)
		"fond":
			# Pourriture de la Flétrissure : des veines de cendre qui se ramifient.
			for j in 3:
				var b := mc + Vector2(rm * (-0.6 + 0.3 * j), rm * 0.7)
				Ink.brush(ci, xf, PackedVector2Array([b, b + Vector2(rm * 0.08, -rm * 0.3), b + Vector2(-rm * 0.05, -rm * 0.55)]), 1.0, Color("6a605a"), 0.0, 0.0)


## Ornements par-dessus le masque (ce qui le couvre ou s'en échappe).
static func _front(ci: CanvasItem, xf: Transform2D, id: String, mc: Vector2, rm: float, pl: Dictionary, gl: Color, t: float, gk: float, u: float, sd: float) -> void:
	match id:
		"ronce":
			# Crête d'épines au front.
			for i in 5:
				var a := -PI * 0.5 + (i - 2) * 0.32
				var b := mc + Vector2.from_angle(a) * rm * 0.92
				O.opart(ci, xf, Ink.thorn(b, a, rm * (0.36 if i == 2 else 0.26), rm * 0.18, 0.1), {"clair": Color("4f5a30"), "ombre": Color("2a3218")}, 1.0, sd + i, 0, 0.0, 1)
		"spore":
			# Chapeau de champignon qui déborde du front, à pois, lamelles dessous.
			var cap := PackedVector2Array()
			for i in 17:
				var a := PI + PI * i / 16.0
				cap.append(mc + Vector2(rm * 0.05, -rm * 0.42) + Vector2(cos(a) * rm * 1.25, sin(a) * rm * 0.78))
			cap.append(mc + Vector2(rm * 1.0, -rm * 0.3))
			cap.append(mc + Vector2(-rm * 0.9, -rm * 0.3))
			O.opart(ci, xf, cap, {"clair": Color("a35a8a"), "ombre": Color("6a3058"), "reflet": Color("e0a8c8")}, 1.6, sd + 9.0, 0, 0.1, 2)
			for i in 7:
				var x := -0.85 + 0.28 * i
				Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(rm * x, -rm * 0.34), mc + Vector2(rm * (x + 0.04), -rm * 0.22)]), 0.7, Color("e9dbe6"), 0.0, 0.0)
			for q: Vector3 in [Vector3(-0.6, -0.75, 0.14), Vector3(-0.05, -0.98, 0.12), Vector3(0.5, -0.72, 0.1), Vector3(0.15, -0.6, 0.07)]:
				Ink.flat(ci, xf, Ink.oval(mc + Vector2(rm * q.x, rm * q.y), rm * q.z, rm * q.z * 0.75, 10), Color("f6eef4"), 0.5)
		"seve":
			# Deux pétales au menton.
			for sgn in [-1.0, 1.0]:
				var b := mc + Vector2(rm * 0.05, rm * 0.92)
				O.opart(ci, xf, Ink.leaf(b, PI * 0.5 + sgn * 0.55, rm * 0.5, rm * 0.3, 0.05 * sgn), {"clair": Color("f2b8a8"), "ombre": Color("b86a5a"), "reflet": Color("ffe8e0")}, 1.0, sd + sgn, 0, 0.1, 2)
		"vent":
			# Une plume fichée au front, qui bouge au vent.
			var b := mc + Vector2(rm * 0.1, -rm * 1.05)
			var a := -PI * 0.5 - 0.35 + 0.08 * sin(t * 2.2)
			O.opart(ci, xf, Ink.leaf(b, a, rm * 1.1, rm * 0.32, -0.08), {"clair": Color("e8e8ea"), "ombre": Color("8a909a"), "reflet": Color.WHITE}, 1.0, sd + 4.0, 0, 0.1, 2)
			Ink.brush(ci, xf, PackedVector2Array([b, b + Vector2.from_angle(a - 0.08) * rm * 1.05]), 0.8, Color("5f6670"), 1.0, 0.0)
		"aube":
			# Antennes de phalène, plumeuses.
			for sgn in [-1.0, 1.0]:
				var b := mc + Vector2(rm * (0.1 + 0.25 * sgn), -rm * 0.95)
				var tip := b + Vector2(rm * 0.35 * sgn + rm * 0.2, -rm * 0.75)
				var ant := PackedVector2Array([b, b.lerp(tip, 0.5) + Vector2(-rm * 0.1 * sgn, -rm * 0.05), tip])
				Ink.brush(ci, xf, ant, 1.1, Color("8a6a2a"), 1.0, 0.0)
				for i in 4:
					var q := ant[1].lerp(tip, i / 4.0)
					Ink.brush(ci, xf, PackedVector2Array([q, q + Vector2(rm * 0.1, -rm * 0.04)]), 0.6, Color("c8a24a"), 1.0, 0.0)
		"racine":
			# Mousse au front, racines qui pendent du menton.
			var moss := Ink.lumpy(mc + Vector2(-rm * 0.1, -rm * 0.92), rm * 0.6, rm * 0.2, 16, 0.35, 6.0)
			O.opart(ci, xf, moss, {"clair": Color("7f9a4a"), "ombre": Color("4a6028")}, 1.0, sd + 2.0, 0, 0.2, 2)
			for i in 4:
				var b := mc + Vector2(rm * (-0.5 + 0.33 * i), rm * 1.0)
				var r := PackedVector2Array([b, b + Vector2(rm * 0.08 * sin(i * 2.0 + t), rm * 0.3), b + Vector2(rm * 0.02 * i, rm * (0.5 + 0.12 * (i % 2)))])
				Ink.brush(ci, xf, r, 1.6, Color("5e4430"), 0.6, 0.0)
		"etage1":
			# Un ver qui sort du front et y retourne.
			var b := mc + Vector2(-rm * 0.45, -rm * 0.78)
			Ink.tendril(ci, xf, b, -PI * 0.5 - 0.3, rm * 0.5, 0.6, 1.4, Color("c98a7a"), sin(t * 1.5) * 0.2)
		"etage3":
			# Une coquille accrochée à la tempe.
			var b := mc + Vector2(-rm * 0.55, -rm * 0.55)
			var shell := PackedVector2Array()
			for i in 9:
				var a := PI * 1.05 + PI * 0.9 * i / 8.0
				shell.append(b + Vector2.from_angle(a) * rm * 0.3)
			shell.append(b + Vector2(0, rm * 0.08))
			O.opart(ci, xf, shell, {"clair": Color("f0e4d0"), "ombre": Color("b8a488"), "reflet": Color.WHITE}, 1.0, sd + 7.0, 0, 0.0, 1)
			for i in 3:
				var a := PI * 1.25 + PI * 0.25 * i
				Ink.brush(ci, xf, PackedVector2Array([b + Vector2(0, rm * 0.04), b + Vector2.from_angle(a) * rm * 0.26]), 0.6, Color("9a8a70"), 0.0, 0.0)
		"fond":
			# Cendre qui s'en détache, braise au fond de la fente.
			if not Ink.mono:
				for i in 4:
					var k := fposmod(t * 0.3 + i * 0.25, 1.0)
					var p := mc + Vector2(rm * (0.2 * sin(i * 2.4) + 0.3 * k), -rm * (1.0 + 0.9 * k))
					ci.draw_circle(xf * p, maxf(0.6, rm * 0.05 * u * (1.0 - k)), Color(Color("6a605a"), 0.8 * (1.0 - k)))
				Ink.halo(ci, xf * (mc + Vector2(0, rm * 0.2)), rm * 0.7 * u, Color("ff7a3a"), 0.2 + 0.3 * gk)
