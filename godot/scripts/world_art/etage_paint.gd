## Dessin du décor fixe d'un étage de la descente (jalon 15, tâche N), dans le style du creux de la finale :
## chaque chambre est un petit creux vu de trois quarts, chaque couloir une tranchée.
##
## Ordre (un carreau à la fois, etage_decor.gd le cuit) :
##   1. la terre du dessus (racines de la graine, cailloux pris, fils) et l'ombre autour des creux ;
##   2. la croûte de la lèvre, puis les parois (au nord surtout) en strates teintées par la région de la
##      chambre, leurs joints, le rideau de racines qui pend de la lèvre (« racines au plafond »), la poche
##      de la région prise dans la paroi (celle du creux de la finale : ronces, chapeaux, ardoises, lianes,
##      cristaux, bois pétrifié) ;
##   3. les sols (chambres et couloirs) : lavis de la région, plaques, ombre au pied des parois ;
##   4. la matière du sol de la région (EtageFloor : world_bake/sol/<région>.gd, teintée par l'étage) ;
##   5. par-dessus : éboulis et racines couchées au pied des parois, touffes de la lèvre, et l'ambiance de
##      l'étage (humus : fils de mycélium, petits champignons, pieds des champignons qui luisent).
## Tout est tiré de la géométrie de la carte (etage_map.gd › rooms, corridors) et d'une graine fixe :
## un même endroit se dessine toujours pareil, quel que soit le carreau.
## Dessin seul : aucune collision (le bord marchable reste celui d'etage_map.gd).
extends RefCounted

const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const Creux = preload("res://scripts/world_art/finale_creux.gd")
const GroundLayers = preload("res://scripts/world_bake/ground_layers.gd")

## Lèvre (px) et hauteur de la paroi d'une chambre au nord ; hauteur de celle d'un couloir.
const T := 26.0
const H := 150.0
const H_COULOIR := 96.0
## Ombre de la terre autour des creux (px).
const FADE := 90.0
## Bandes des strates.
const BANDES := 7


## Contexte de dessin d'un étage : {n, palette, rooms, corridors, reg_pal}.
static func context(n: int, palette: String, rooms: Array, corridors: Array) -> Dictionary:
	var pals := {}
	# Rayon des salles aux deux bouts de chaque couloir (clipped).
	var cors := []
	for co in corridors:
		var c2: Dictionary = co.duplicate()
		for rm in rooms:
			if rm["pos"].distance_to(co["a"]) < 1.0:
				c2["ra"] = float(rm["r"])
			if rm["pos"].distance_to(co["b"]) < 1.0:
				c2["rb"] = float(rm["r"])
		cors.append(c2)
	corridors = cors
	for rm in rooms:
		var reg := str(rm["region"])
		if reg != "" and not pals.has(reg):
			pals[reg] = region_palette(reg, palette)
	return {"n": n, "palette": palette, "rooms": rooms, "corridors": corridors, "reg_pal": pals}


## Couleur d'étage (Art.ETAGES).
static func ec(g: Dictionary, key: String) -> Color:
	return Art.etc(str(g["palette"]), key)


## Une couleur de la surface ramenée sous terre : vers la terre de l'étage, plus sombre.
static func under(c: Color, palette: String, k := 0.45) -> Color:
	return c.lerp(Art.etc(palette, "sol"), k).darkened(0.18)


## Palette du sol d'une région (GroundLayers.world_palette, état flétri et ravivé) ramenée sous terre.
static func region_palette(reg: String, palette: String) -> Dictionary:
	var src := GroundLayers.world_palette(reg)
	var out := {}
	for etat in src:
		var e: Dictionary = src[etat]
		var d := {}
		for k in e:
			var v = e[k]
			if v is Color:
				d[k] = under(v, palette, 0.4 if k in ["fleur", "fleur_coeur"] else 0.5)
			elif v is Dictionary:
				var sub := {}
				for kk in v:
					sub[kk] = under(v[kk], palette, 0.45)
				d[k] = sub
			else:
				d[k] = v
		out[etat] = d
	return out


# --- Géométrie ---

## Part de la hauteur de paroi visible à l'angle a : 1 au nord, 0 au sud (comme le creux de la finale).
static func hk(a: float) -> float:
	return Creux.hk(a)


static func room_h(rm: Dictionary) -> float:
	return H * clampf(float(rm["r"]) / 340.0, 0.7, 1.4)


## Point de la paroi d'une chambre : f = 0 au pied, 1 à la lèvre.
static func wall_pt(rm: Dictionary, a: float, f: float, wob := 0.0) -> Vector2:
	return rm["pos"] + Vector2.from_angle(a) * (float(rm["r"]) + T * f + wob) - Vector2(0.0, room_h(rm) * hk(a) * f)


static func contour(rm: Dictionary, f: float, seed: float, amp := 0.0, d := 0.0, n := 120) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		var w := amp * O.wave(a * 7.0, seed) if amp > 0.0 else 0.0
		pts.append(wall_pt(rm, a, f, w + d))
	return pts


## Bout d'un couloir hors des salles qu'il relie (ses extrémités sont leurs centres) : [a, b].
static func clipped(co: Dictionary) -> Array:
	if co.has("_clip"):
		return co["_clip"]
	var a: Vector2 = co["a"]
	var b: Vector2 = co["b"]
	var d := (b - a).normalized()
	var ra := float(co.get("ra", 0.0))
	var rb := float(co.get("rb", 0.0))
	var out := [a + d * maxf(0.0, ra - 6.0), b - d * maxf(0.0, rb - 6.0)]
	co["_clip"] = out
	return out


## Côtés d'un couloir dont la paroi se voit (tournés vers le nord) : [p0, p1, normale, hauteur].
static func corridor_walls(co: Dictionary) -> Array:
	var cl := clipped(co)
	var a: Vector2 = cl[0]
	var b: Vector2 = cl[1]
	var hw := float(co["w"]) * 0.5
	var n := (b - a).orthogonal().normalized()
	var out := []
	for s in [n, -n]:
		if s.y < -0.08:
			out.append([a + s * hw, b + s * hw, s, H_COULOIR * pow(-s.y, 1.5)])
	return out


static func corridor_band(w: Array, f: float, d := 0.0) -> PackedVector2Array:
	var p0: Vector2 = w[0]
	var p1: Vector2 = w[1]
	var s: Vector2 = w[2]
	var h: float = w[3]
	var up := Vector2(0.0, -h * f) + s * (T * f + d)
	return PackedVector2Array([p0 - s * 2.0, p1 - s * 2.0, p1 + up, p0 + up])


## Région de la chambre la plus proche (le sol d'un couloir prend celle-là), "" près du puits.
static func region_near(g: Dictionary, p: Vector2) -> String:
	var best := ""
	var bd := INF
	for rm in g["rooms"]:
		var d: float = p.distance_to(rm["pos"]) - float(rm["r"])
		if d < bd:
			bd = d
			best = str(rm["region"])
	return best


## Distance au sol marchable le plus proche (négative dedans).
static func walk_dist(g: Dictionary, p: Vector2) -> float:
	var best := INF
	for rm in g["rooms"]:
		best = minf(best, p.distance_to(rm["pos"]) - float(rm["r"]))
	for co in g["corridors"]:
		var q := Geometry2D.get_closest_point_to_segment(p, co["a"], co["b"])
		best = minf(best, p.distance_to(q) - float(co["w"]) * 0.5)
	return best


## Le rectangle touche-t-il un creux (sol, paroi ou ombre) ? Sinon : terre unie.
static func rect_busy(g: Dictionary, rect: Rect2) -> bool:
	var c := rect.get_center()
	var reach := rect.size.length() * 0.5 + FADE + H
	return walk_dist(g, c) < reach


static func _rng(salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = salt
	return r


# --- Le carreau ---

## Le contexte réduit aux salles et couloirs qui peuvent toucher le rectangle (un carreau ne dessine pas
## tout l'étage).
static func local(g: Dictionary, rect: Rect2) -> Dictionary:
	var zone := rect.grow(H * 1.4 + FADE + T + 40.0)
	var out := g.duplicate()
	var rooms := []
	for rm in g["rooms"]:
		var rr := float(rm["r"]) + T + 20.0
		if zone.intersects(Rect2(rm["pos"] - Vector2(rr, rr + room_h(rm)), Vector2(rr * 2.0, rr * 2.0 + room_h(rm)))):
			rooms.append(rm)
	var cors := []
	for co in g["corridors"]:
		var hw := float(co["w"]) * 0.5 + T + H_COULOIR
		var bb := Rect2(co["a"], Vector2.ZERO).expand(co["b"]).grow(hw)
		if zone.intersects(bb):
			cors.append(co)
	out["rooms"] = rooms
	out["corridors"] = cors
	return out


## Partie « dessous » d'un carreau (avant la matière du sol) : terre, parois, sols.
static func paint_base(ci: CanvasItem, rect: Rect2, g: Dictionary) -> void:
	g = local(g, rect)
	ci.draw_rect(rect, ec(g, "terre"))
	_paint_dessus(ci, rect, g)
	# Abords d'un lieu (le fond : world_art/fond_abords.gd), sur la terre du dessus et sous les creux.
	if g.has("abords"):
		(g["abords"] as Callable).call(ci, rect)
	if not rect_busy(g, rect):
		return
	_paint_rims(ci, g)
	_paint_walls(ci, g)
	_paint_floors(ci, g)


## Partie « dessus » (après la matière) : pied des parois, lèvres, ambiance d'étage.
static func paint_over(ci: CanvasItem, rect: Rect2, g: Dictionary) -> void:
	if not rect_busy(g, rect):
		return
	g = local(g, rect)
	_paint_foot(ci, g)
	_paint_lips(ci, g)
	if str(g["palette"]) == "humus":
		_humus_floor(ci, rect, g)
		for rm in g["rooms"]:
			if str(rm["region"]) != "":
				_fossil(ci, g, rm, str(rm["region"]))
		_paint_humus(ci, rect, g)


# --- 1. La terre du dessus ---

## Racines de la graine qui courent dans la terre, cailloux pris, fils : par cases de 160 px (même tirage
## quel que soit le carreau).
static func _paint_dessus(ci: CanvasItem, rect: Rect2, g: Dictionary) -> void:
	var top := ec(g, "dessus")
	var cell := 160.0
	var c0 := Vector2i(floori((rect.position.x - 80.0) / cell), floori((rect.position.y - 80.0) / cell))
	var c1 := Vector2i(floori((rect.end.x + 80.0) / cell), floori((rect.end.y + 80.0) / cell))
	var root := {"clair": ec(g, "racine"), "ombre": ec(g, "racine_ombre"), "reflet": ec(g, "racine_reflet")}
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var r := O.rng_at(Vector2i(cx, cy), 7700 + int(g["n"]))
			var o := Vector2(cx, cy) * cell
			# Grandes taches de terre plus claire ou plus sombre (lavis).
			var q := o + Vector2(r.randf(), r.randf()) * cell
			O.poly(ci, O.blob(q, r.randf_range(50, 110), r.randf_range(26, 60), r.randf() * 9.0, 0.25, 18), Color(top.lightened(0.04) if r.randf() < 0.5 else top.darkened(0.12), 0.35))
			if r.randf() < 0.55:
				var p := o + Vector2(r.randf(), r.randf()) * cell
				O.pebble(ci, p, r.randf_range(2.5, 6.0), {"clair": top.lightened(0.18), "ombre": top.darkened(0.3), "reflet": top.lightened(0.3)}, cx * 3.1 + cy)
			if r.randf() < 0.35:
				# Une racine de la graine qui affleure, de biais.
				var p := o + Vector2(r.randf(), r.randf()) * cell
				var a := r.randf_range(-0.6, 0.6) + (PI * 0.5 if r.randf() < 0.5 else 0.0)
				var l := r.randf_range(80.0, 180.0)
				var e := p + Vector2.from_angle(a) * l
				var pts := O.curve(p, p.lerp(e, 0.5) + Vector2.from_angle(a + PI * 0.5) * r.randf_range(-24, 24), e, 8)
				var w := r.randf_range(3.0, 7.0)
				O.brush(ci, pts, w + 2.0, Color(ec(g, "trait"), 0.8), 0.8, 0.8)
				O.brush(ci, pts, w, root["ombre"], 0.8, 0.8)
				O.brush(ci, Transform2D(0.0, Vector2(-w * 0.2, -w * 0.25)) * pts, w * 0.45, root["clair"].darkened(0.2), 0.7, 0.9)
			if r.randf() < 0.5:
				var p := o + Vector2(r.randf(), r.randf()) * cell
				_hypha(ci, p, p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(30, 70), Color(ec(g, "fil"), 0.07), r.randf() * 5.0)


## L'ombre de la terre autour de chaque creux, puis la croûte de la lèvre.
static func _paint_rims(ci: CanvasItem, g: Dictionary) -> void:
	var dark := ec(g, "terre").darkened(0.6)
	for i in 5:
		var d := FADE * (1.0 - i / 5.0)
		for co in g["corridors"]:
			var cl := clipped(co)
			ci.draw_line(cl[0], cl[1], Color(dark, 0.12), float(co["w"]) + 2.0 * (T + d))
		for rm in g["rooms"]:
			O.poly(ci, contour(rm, 1.0, 3.0, 6.0, d, 72), Color(dark, 0.12))
	var crust := ec(g, "croute")
	for co in g["corridors"]:
		var cl := clipped(co)
		ci.draw_line(cl[0], cl[1], crust.darkened(0.25), float(co["w"]) + 2.0 * (T + 12.0))
		for w in corridor_walls(co):
			O.poly(ci, corridor_band(w, 1.0, 14.0), crust.darkened(0.25))
			O.poly(ci, corridor_band(w, 1.0, 8.0), crust)
	for rm in g["rooms"]:
		O.poly(ci, contour(rm, 1.0, 3.0, 6.0, 14.0), crust.darkened(0.25))
		O.poly(ci, contour(rm, 1.0, 3.0, 6.0, 8.0), crust)


# --- 2. Les parois ---

static func _strata_col(g: Dictionary, reg: String, f: float) -> Color:
	var c := ec(g, "strate_bas").lerp(ec(g, "strate_haut"), f)
	if reg != "":
		c = c.lerp(Art.mc(reg, "fletri", "sol_sombre"), 0.22 * f).lerp(ec(g, "terre"), 0.1)
	return c


static func _paint_walls(ci: CanvasItem, g: Dictionary) -> void:
	# Les couloirs d'abord : les parois des chambres passent devant leurs bouts.
	for co in g["corridors"]:
		var reg := region_near(g, (co["a"] + co["b"]) * 0.5)
		for w in corridor_walls(co):
			for i in BANDES:
				var f := 1.0 - float(i) / BANDES
				O.poly(ci, corridor_band(w, f), _strata_col(g, reg, f))
			_corridor_details(ci, g, co, w)
	for rm in g["rooms"]:
		var reg := str(rm["region"])
		for i in BANDES:
			var f := 1.0 - float(i) / BANDES
			O.poly(ci, contour(rm, f, 11.0 + i * 1.7, 4.0 * f, 0.0), _strata_col(g, reg, f))
		_room_wall_details(ci, g, rm)


## Joints des strates, cailloux pris, rideau de racines, poche de la région.
static func _room_wall_details(ci: CanvasItem, g: Dictionary, rm: Dictionary) -> void:
	var reg := str(rm["region"])
	var crack := ec(g, "fissure")
	var r := _rng(hash([g["n"], rm["id"], "paroi"]))
	for i in range(1, BANDES):
		var f := 1.0 - float(i) / BANDES
		var pts := PackedVector2Array()
		for j in 61:
			var a := lerpf(-PI + 0.15, -0.15, j / 60.0)
			pts.append(wall_pt(rm, a, f, 4.0 * f * O.wave(a * 7.0, 11.0 + i * 1.7)))
		ci.draw_polyline(pts, Color(crack, 0.25 + 0.35 * f), 1.0 + f, true)
	# Cailloux et fossiles pris dans la paroi.
	for i in 22:
		var a := r.randf_range(-PI + 0.25, -0.25)
		var f := r.randf_range(0.15, 0.9)
		if hk(a) < 0.25:
			continue
		var p := wall_pt(rm, a, f)
		var s := _strata_col(g, reg, f)
		O.pebble(ci, p, r.randf_range(2.5, 6.5), {"clair": s.lightened(0.2), "ombre": s.darkened(0.35), "reflet": s.lightened(0.35)}, i + a)
	# La poche de la région, au nord, prise dans la paroi (celle du creux de la finale).
	if reg != "":
		var a := -PI * 0.5 + r.randf_range(-0.35, 0.35)
		var p := wall_pt(rm, a, 0.5)
		var s := 0.95 * clampf(float(rm["r"]) / 340.0, 0.7, 1.2)
		for i in 3:
			var k := 1.0 - 0.25 * i
			O.poly(ci, O.blob(p + Vector2(0, 4), 58.0 * s * k, 30.0 * s * k, a * 10.0, 0.2, 24), Color(0.02, 0.015, 0.01, 0.16))
		match reg:
			"ronce":
				Creux._poche_ronce(ci, p, s, false)
			"spore":
				Creux._poche_spore(ci, p, s, false)
			"vent":
				Creux._poche_vent(ci, p, s, false)
			"seve":
				# La sève suinte jusqu'au pied (Creux.wall_pt : repère centré sur le creux).
				var xf: Transform2D = g.get("xf", Transform2D.IDENTITY)
				ci.draw_set_transform_matrix(xf * Transform2D(0.0, rm["pos"]))
				Creux._poche_seve(ci, p - rm["pos"], s, false, float(rm["r"]) - 4.0, a)
				ci.draw_set_transform_matrix(xf)
			"aube":
				Creux._poche_aube(ci, p, s, false)
			"racine":
				Creux._poche_racine(ci, p, s, false)
		# Une seconde poche, plus petite, de biais.
		var a2 := a + (0.9 if r.randf() < 0.5 else -0.9)
		if hk(a2) > 0.3:
			var p2 := wall_pt(rm, a2, 0.45)
			match reg:
				"ronce":
					Creux._poche_ronce(ci, p2, s * 0.6, false)
				"spore":
					Creux._poche_spore(ci, p2, s * 0.6, false)
				"vent":
					Creux._poche_vent(ci, p2, s * 0.6, false)
				"aube":
					Creux._poche_aube(ci, p2, s * 0.6, false)
				"racine":
					Creux._poche_racine(ci, p2, s * 0.6, false)
	if str(g["palette"]) == "humus":
		_humus_wall(ci, g, rm)
	_root_curtain(ci, g, rm, r)
	if str(g["palette"]) == "humus" and reg != "":
		_surface_roots(ci, g, rm, reg)


## Le rideau de racines : elles passent la lèvre et pendent sur la paroi (les racines de la graine, au
## « plafond » de l'étage).
static func _root_curtain(ci: CanvasItem, g: Dictionary, rm: Dictionary, r: RandomNumberGenerator) -> void:
	var bark := {"clair": ec(g, "racine"), "ombre": ec(g, "racine_ombre"), "reflet": ec(g, "racine_reflet")}
	var n := int(float(rm["r"]) / 340.0 * 34.0)
	for i in n:
		var a := r.randf_range(-PI + 0.1, -0.1)
		var k := hk(a)
		if k < 0.2:
			continue
		var top := wall_pt(rm, a, 1.0) + Vector2(0, 3)
		var l := room_h(rm) * k * r.randf_range(0.3, 0.95)
		var sway := r.randf_range(-10.0, 10.0)
		var pts := PackedVector2Array([top, top + Vector2(sway * 0.3, l * 0.35), top + Vector2(sway * 0.8, l * 0.7), top + Vector2(sway, l)])
		var w := r.randf_range(1.4, 4.6)
		O.brush(ci, pts, w + 1.4, Color(ec(g, "trait"), 0.85), 1.0, 0.0)
		O.brush(ci, pts, w, bark["ombre"].lightened(0.05), 1.0, 0.0)
		if w > 3.0:
			O.brush(ci, Transform2D(0.0, Vector2(-0.6, 0)) * pts, w * 0.35, bark["clair"], 1.0, 0.0)
		var q := pts[2]
		ci.draw_polyline(PackedVector2Array([q, q + Vector2(5, 6), q + Vector2(7, 14)]), Color(bark["ombre"], 0.9), 1.0, true)
		if r.randf() < 0.3:
			# Une radicelle qui s'enroule au bout.
			var e := pts[3]
			ci.draw_arc(e + Vector2(3, 0), 3.0, PI, TAU * 0.9, 8, Color(bark["clair"].darkened(0.2), 0.9), 1.0, true)
	# Deux grosses racines qui descendent jusqu'au pied et s'y couchent.
	for i in 2:
		var a := -PI * 0.5 + (i * 2 - 1) * r.randf_range(0.5, 1.1)
		var top := wall_pt(rm, a, 1.0, 6.0)
		var foot := wall_pt(rm, a, 0.0, -14.0)
		var end := foot + Vector2.from_angle(a + PI + (0.7 if i == 0 else -0.7)) * r.randf_range(40.0, 80.0)
		Creux._root(ci, O.curve(top, foot + Vector2(r.randf_range(-12, 12), -16), end, 10), r.randf_range(7.0, 10.0), bark)


static func _corridor_details(ci: CanvasItem, g: Dictionary, co: Dictionary, w: Array) -> void:
	if str(g["palette"]) == "humus":
		_humus_corridor_wall(ci, g, w)
	var crack := ec(g, "fissure")
	var p0: Vector2 = w[0]
	var p1: Vector2 = w[1]
	for i in range(1, 4):
		var f := 1.0 - i / 4.0
		var b := corridor_band(w, f)
		ci.draw_line(b[3], b[2], Color(crack, 0.3 + 0.3 * f), 1.0 + f, true)
	var r := _rng(hash([g["n"], p0, p1]))
	var bark := {"clair": ec(g, "racine"), "ombre": ec(g, "racine_ombre"), "reflet": ec(g, "racine_reflet")}
	var len := p0.distance_to(p1)
	var s: Vector2 = w[2]
	var h: float = w[3]
	for i in int(len / 34.0):
		var u := r.randf()
		var top := p0.lerp(p1, u) + Vector2(0.0, -h) + s * T
		var l := h * r.randf_range(0.3, 0.9)
		var sway := r.randf_range(-8.0, 8.0)
		var pts := PackedVector2Array([top, top + Vector2(sway * 0.4, l * 0.5), top + Vector2(sway, l)])
		var ww := r.randf_range(1.2, 3.6)
		O.brush(ci, pts, ww + 1.2, Color(ec(g, "trait"), 0.85), 1.0, 0.0)
		O.brush(ci, pts, ww, bark["ombre"].lightened(0.05), 1.0, 0.0)


# --- 3. Les sols ---

static func _floor_col(g: Dictionary, reg: String, key := "sol") -> Color:
	if reg != "" and g["reg_pal"].has(reg):
		return g["reg_pal"][reg]["fletri"][key]
	var s := ec(g, "sol")
	return s.lightened(0.05) if key == "sol_clair" else (s.darkened(0.2) if key == "sol_sombre" else s)


static func _paint_floors(ci: CanvasItem, g: Dictionary) -> void:
	for co in g["corridors"]:
		var reg := region_near(g, (co["a"] + co["b"]) * 0.5)
		var w := float(co["w"])
		var col := _floor_col(g, reg).lerp(ec(g, "sol"), 0.5)
		ci.draw_line(co["a"], co["b"], col, w)
		ci.draw_circle(co["a"], w * 0.5, col)
		ci.draw_circle(co["b"], w * 0.5, col)
	for rm in g["rooms"]:
		var reg := str(rm["region"])
		O.poly(ci, contour(rm, 0.0, 5.0, 3.0, 0.0, 96), _floor_col(g, reg))
		# Plaques du lavis : plus claires au centre, plus sombres vers la paroi.
		var r := _rng(hash([g["n"], rm["id"], "sol"]))
		var rr := float(rm["r"])
		for i in 9:
			var q: Vector2 = rm["pos"] + Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.0, rr * 0.7) * Vector2(1.0, 0.8)
			var light := r.randf() < 0.55
			O.poly(ci, O.blob(q, r.randf_range(50, 120), r.randf_range(26, 60), r.randf() * 7.0, 0.25, 22),
				Color(_floor_col(g, reg, "sol_clair" if light else "sol_sombre"), 0.45))
	# Ombre au pied des parois (le nord est plus sombre : la paroi y fait de l'ombre).
	for co in g["corridors"]:
		for w in corridor_walls(co):
			var s: Vector2 = w[2]
			var hw := float(co["w"]) * 0.5
			for i in 3:
				var d := 10.0 + 14.0 * i
				ci.draw_line(w[0] - s * d, w[1] - s * d, Color(0.02, 0.015, 0.01, 0.13), 22.0)
	for rm in g["rooms"]:
		for i in 5:
			var d := -6.0 - 16.0 * i
			var pts := contour(rm, 0.0, 5.0, 3.0, 0.0, 96)
			var inner := contour(rm, 0.0, 5.0, 3.0, d, 96)
			# Anneau : la bande entre pts et inner, plus marquée au nord.
			for j in 96:
				var a := TAU * j / 96.0
				var k := 0.35 + 0.65 * hk(a)
				var quad := PackedVector2Array([pts[j], pts[(j + 1) % 96], inner[(j + 1) % 96], inner[j]])
				ci.draw_colored_polygon(quad, Color(0.02, 0.015, 0.01, 0.07 * k))


# --- 5. Par-dessus la matière ---

## Pied des parois : éboulis, racines couchées.
static func _paint_foot(ci: CanvasItem, g: Dictionary) -> void:
	var bark := {"clair": ec(g, "racine"), "ombre": ec(g, "racine_ombre"), "reflet": ec(g, "racine_reflet")}
	for rm in g["rooms"]:
		var reg := str(rm["region"])
		var r := _rng(hash([g["n"], rm["id"], "pied"]))
		var stone := {"clair": _floor_col(g, reg, "sol_clair").lightened(0.12), "ombre": _floor_col(g, reg, "sol_sombre").darkened(0.2), "reflet": _floor_col(g, reg, "sol_clair").lightened(0.3)}
		for i in 40:
			var a := r.randf_range(-PI, 0.0) if i < 30 else r.randf() * TAU
			var p := wall_pt(rm, a, 0.0, -r.randf_range(4.0, 26.0))
			O.pebble(ci, p, r.randf_range(2.0, 7.0) * (0.5 + hk(a)), stone, i * 1.3)
		for i in 3:
			var a := r.randf_range(-PI + 0.3, -0.3)
			var p := wall_pt(rm, a, 0.0, -8.0)
			var e := wall_pt(rm, a + r.randf_range(0.25, 0.5) * (1 if i % 2 == 0 else -1), 0.0, -12.0)
			Creux._root(ci, O.curve(p, p.lerp(e, 0.5) + Vector2(0, -8), e, 8), r.randf_range(4.0, 7.0), bark)


## Lèvres : touffes sèches de la région, brindilles qui pendent, cailloux.
static func _paint_lips(ci: CanvasItem, g: Dictionary) -> void:
	for rm in g["rooms"]:
		var reg := str(rm["region"])
		var r := _rng(hash([g["n"], rm["id"], "levre"]))
		var t1 := under(Art.mc(reg, "fletri", "touffe") if reg != "" else ec(g, "racine"), str(g["palette"]), 0.35)
		var t2 := under(Art.mc(reg, "fletri", "touffe_2") if reg != "" else ec(g, "racine_ombre"), str(g["palette"]), 0.35)
		var n := int(float(rm["r"]) / 340.0 * 56.0)
		for i in n:
			var a := TAU * i / n + r.randf_range(-0.04, 0.04)
			var q := wall_pt(rm, a, 1.0, 10.0 + r.randf_range(-2.0, 6.0))
			if i % 2 == 0:
				O.tuft(ci, q, r.randf_range(8.0, 14.0), t1, t2, i + int(rm["pos"].x), true)
			if hk(a) > 0.35 and i % 3 == 0:
				var top := wall_pt(rm, a, 1.0, 2.0)
				var l := r.randf_range(10.0, 26.0) * hk(a)
				ci.draw_polyline(PackedVector2Array([top, top + Vector2(2, l * 0.5), top + Vector2(-1, l)]), Color(t2.darkened(0.3), 0.9), 1.3, true)


# --- L'humus ---

static func _hypha(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, salt: float) -> void:
	var pts := PackedVector2Array()
	var n := (b - a).normalized().orthogonal()
	for i in 7:
		var u := i / 6.0
		pts.append(a.lerp(b, u) + n * sin(u * PI * 2.0 + salt) * 5.0 * sin(u * PI))
	ci.draw_polyline(pts, col, 1.0, true)


## Fils de mycélium sur les sols, petits champignons pâles et violets au pied des parois, pieds des
## grands champignons phosphorescents (leur lueur est vivante : etage_decor.gd).
static func _paint_humus(ci: CanvasItem, rect: Rect2, g: Dictionary) -> void:
	var fil := ec(g, "fil")
	var cell := 120.0
	var c0 := Vector2i(floori((rect.position.x - 60.0) / cell), floori((rect.position.y - 60.0) / cell))
	var c1 := Vector2i(floori((rect.end.x + 60.0) / cell), floori((rect.end.y + 60.0) / cell))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var r := O.rng_at(Vector2i(cx, cy), 9100)
			var p := Vector2(cx, cy) * cell + Vector2(r.randf(), r.randf()) * cell
			if walk_dist(g, p) > -6.0:
				continue
			# Un réseau de fils : un tronc et deux ou trois branches.
			var e := p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(40, 90) * Vector2(1.0, 0.7)
			_hypha(ci, p, e, Color(fil, 0.22), r.randf() * 6.0)
			for j in r.randi_range(1, 3):
				var m := p.lerp(e, r.randf_range(0.3, 0.8))
				_hypha(ci, m, m + Vector2.from_angle(r.randf() * TAU) * r.randf_range(18, 40) * Vector2(1.0, 0.7), Color(fil, 0.16), r.randf() * 6.0)
			if r.randf() < 0.25:
				ci.draw_circle(e, 1.6, Color(fil, 0.4))
	for rm in g["rooms"]:
		var r := _rng(hash([g["n"], rm["id"], "champis"]))
		for i in 26:
			var a := r.randf_range(-PI - 0.4, 0.4) if i < 20 else r.randf() * TAU
			var p := wall_pt(rm, a, 0.0, -r.randf_range(10.0, 40.0))
			var n := r.randi_range(1, 4)
			for j in n:
				var q := p + Vector2(r.randf_range(-12, 12), r.randf_range(-4, 4))
				small_mushroom(ci, g, q, r.randf_range(3.0, 7.0), r.randf() < 0.55, r.randf_range(-0.25, 0.25))
	for m in moss_spots(g):
		if rect.grow(60.0).has_point(m["pos"]):
			glow_moss_body(ci, g, m["pos"], m["size"], m["seed"])
	for gl in glow_spots(g):
		var p: Vector2 = gl["pos"]
		if not rect.grow(60.0).has_point(p):
			continue
		for j in gl["caps"]:
			var c: Array = j
			glow_mushroom_body(ci, g, p + c[0], c[1], c[2])


## Petit champignon de l'humus : pied pâle, chapeau violet (ou pâle), encre fine.
static func small_mushroom(ci: CanvasItem, g: Dictionary, base: Vector2, s: float, purple: bool, lean: float) -> void:
	var top := base + Vector2(lean * s * 2.0, -s * 2.4)
	O.poly(ci, O.blob(base + Vector2(s * 0.4, 1.0), s * 0.9, s * 0.3, base.x, 0.1, 10), Color(0, 0, 0, 0.25))
	ci.draw_line(base, top, ec(g, "trait"), s * 0.42 + 1.0, true)
	ci.draw_line(base, top, ec(g, "chair_ombre"), s * 0.42, true)
	ci.draw_line(base + Vector2(-s * 0.08, 0), top + Vector2(-s * 0.08, 0), ec(g, "chair"), s * 0.16, true)
	var cap_c := ec(g, "chapeau") if purple else ec(g, "chair")
	var cap_s := ec(g, "chapeau_ombre") if purple else ec(g, "chair_ombre")
	var cap := PackedVector2Array()
	for i in 13:
		var u := PI + PI * i / 12.0
		cap.append(top + Vector2(cos(u) * s, sin(u) * s * 0.62))
	cap.append(top + Vector2(s * 0.9, s * 0.12))
	cap.append(top + Vector2(-s * 0.9, s * 0.12))
	O.part(ci, cap, {"clair": cap_c, "ombre": cap_s, "reflet": cap_c.lightened(0.4)}, 1.0, 1.0, 0.5)


## Grands champignons phosphorescents (sources de lumière de la nuit) : par chambre, des grappes au pied
## des parois et quelques-unes sur les parois ; aussi au bord des couloirs. Toujours le même tirage.
## [{pos, caps: [[décalage, taille, penchant]], power}]
static func glow_spots(g: Dictionary) -> Array:
	if g.has("_glow"):
		return g["_glow"]
	var out := []
	for rm in g["rooms"]:
		var r := _rng(hash([g["n"], rm["id"], "lueurs"]))
		var n := 3 if rm["kind"] == "puits" else 5
		for i in n:
			var a := -PI * 0.5 + (i - (n - 1) * 0.5) * (TAU / (n + 1)) + r.randf_range(-0.2, 0.2)
			var p := wall_pt(rm, a, 0.0, -r.randf_range(22.0, 46.0))
			var caps := []
			for j in r.randi_range(2, 4):
				caps.append([Vector2(r.randf_range(-16, 16), r.randf_range(-5, 5)) if j > 0 else Vector2.ZERO, r.randf_range(7.0, 13.0) if j == 0 else r.randf_range(4.0, 8.0), r.randf_range(-0.3, 0.3)])
			caps.sort_custom(func(x, y): return x[0].y < y[0].y)
			out.append({"pos": p, "caps": caps, "power": r.randf_range(0.75, 1.0)})
	for co in g["corridors"]:
		var r := _rng(hash([g["n"], co["a"], co["b"], "lueurs"]))
		var len: float = co["a"].distance_to(co["b"])
		var hw := float(co["w"]) * 0.5
		var n: Vector2 = (co["b"] - co["a"]).orthogonal().normalized()
		for i in int(len / 520.0):
			var u := (i + 0.5) / maxf(1.0, floorf(len / 520.0)) + r.randf_range(-0.08, 0.08)
			var side := 1.0 if r.randf() < 0.5 else -1.0
			var p: Vector2 = co["a"].lerp(co["b"], u) + n * side * (hw - 18.0)
			if walk_dist(g, p) > -8.0:
				continue
			out.append({"pos": p, "caps": [[Vector2.ZERO, r.randf_range(6.0, 10.0), r.randf_range(-0.3, 0.3)], [Vector2(r.randf_range(8, 14), 3), 4.5, 0.2]], "power": r.randf_range(0.55, 0.8)})
	g["_glow"] = out
	return out


## Corps d'un champignon phosphorescent (cuit) : pied pâle, chapeau large et pâle, lamelles bleutées.
static func glow_mushroom_body(ci: CanvasItem, g: Dictionary, base: Vector2, s: float, lean: float) -> void:
	var top := base + Vector2(lean * s * 1.5, -s * 2.8)
	O.poly(ci, O.blob(base + Vector2(s * 0.5, 1.5), s * 1.2, s * 0.35, base.y, 0.1, 12), Color(0, 0, 0, 0.3))
	var stem := PackedVector2Array([base + Vector2(-s * 0.3, 0), top + Vector2(-s * 0.18, 0), top + Vector2(s * 0.18, 0), base + Vector2(s * 0.34, 0)])
	O.part(ci, stem, {"clair": ec(g, "chair"), "ombre": ec(g, "chair_ombre"), "reflet": Color.WHITE}, 1.0, 1.0, 0.6)
	var cap := PackedVector2Array()
	for i in 15:
		var u := PI + PI * i / 14.0
		cap.append(top + Vector2(cos(u) * s * 1.15, sin(u) * s * 0.7))
	cap.append(top + Vector2(s * 1.0, s * 0.2))
	cap.append(top + Vector2(-s * 1.0, s * 0.2))
	var lum := ec(g, "champi_lueur")
	O.part(ci, cap, {"clair": ec(g, "chair").lerp(lum, 0.35), "ombre": ec(g, "chair_ombre").lerp(lum, 0.2), "reflet": Color.WHITE}, 1.0, 1.0, 0.7)
	# Lamelles et taches qui luisent.
	ci.draw_line(top + Vector2(-s * 0.95, s * 0.16), top + Vector2(s * 0.95, s * 0.16), Color(lum, 0.9), maxf(1.0, s * 0.14), true)
	for k in 3:
		ci.draw_circle(top + Vector2((k - 1) * s * 0.45, -s * 0.28 - (k % 2) * s * 0.12), s * 0.11, Color(lum.lightened(0.3), 0.9))


# --- La vie de l'humus (finitions D1 : le niveau de détail de la surface) ---

## Litière (pas en px) : feuilles tombées d'en haut, brindilles, miettes de terreau, turricules des vers,
## coussins de mousse au pied des parois ; dense contre les parois, clairsemée au milieu (le combat reste
## lisible).
const LITTER_CELL := 52.0


## Le sol de l'humus : litière, mousses, grosses racines qui traversent les chambres.
static func _humus_floor(ci: CanvasItem, rect: Rect2, g: Dictionary) -> void:
	var leaves := [ec(g, "feuille"), ec(g, "feuille_2"), ec(g, "feuille_3")]
	var shade := ec(g, "feuille_ombre")
	var twig := ec(g, "brindille")
	var crumb := ec(g, "terreau")
	var cell := LITTER_CELL
	var c0 := Vector2i(floori((rect.position.x - 30.0) / cell), floori((rect.position.y - 30.0) / cell))
	var c1 := Vector2i(floori((rect.end.x + 30.0) / cell), floori((rect.end.y + 30.0) / cell))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var r := O.rng_at(Vector2i(cx, cy), 9300)
			var o := Vector2(cx, cy) * cell
			var mid := o + Vector2(cell, cell) * 0.5
			var wd := walk_dist(g, mid)
			if wd > -4.0:
				continue
			# Près des parois (0) : tout ; au milieu (1) : peu.
			var inner := clampf((-wd - 40.0) / 160.0, 0.0, 1.0)
			var reg := region_near(g, mid)
			var tie := _floor_col(g, reg, "sol_sombre")
			for i in int(round(lerpf(5.0, 1.6, inner) * r.randf_range(0.6, 1.3))):
				var p := o + Vector2(r.randf(), r.randf()) * cell
				if walk_dist(g, p) > -3.0:
					continue
				var c: Color = leaves[r.randi() % 3].lerp(tie, r.randf_range(0.15, 0.5))
				leaf(ci, p, r.randf_range(3.5, 7.5), r.randf() * TAU, c, shade, r.randf() < 0.3)
			if r.randf() < lerpf(0.35, 0.12, inner):
				var p := o + Vector2(r.randf(), r.randf()) * cell
				var e := p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(10.0, 22.0) * Vector2(1.0, 0.7)
				ci.draw_line(p + Vector2(1, 1.5), e + Vector2(1, 1.5), Color(shade, 0.5), 2.2, true)
				ci.draw_line(p, e, twig, 1.6, true)
				var m := p.lerp(e, r.randf_range(0.3, 0.7))
				ci.draw_line(m, m + Vector2.from_angle(r.randf() * TAU) * 5.0, twig, 1.0, true)
			for i in r.randi_range(2, 5):
				var p := o + Vector2(r.randf(), r.randf()) * cell
				ci.draw_circle(p, r.randf_range(0.8, 1.8), Color(crumb.lightened(r.randf_range(0.0, 0.25)), 0.7))
			if r.randf() < 0.025:
				snail_shell(ci, g, o + Vector2(r.randf(), r.randf()) * cell, r.randf_range(3.0, 5.0), r.randf() * TAU)
			elif r.randf() < 0.04:
				acorn_cup(ci, g, o + Vector2(r.randf(), r.randf()) * cell, r.randf_range(2.5, 4.0))
			if r.randf() < 0.05:
				wormcast(ci, g, o + Vector2(r.randf(), r.randf()) * cell, r.randf_range(4.0, 7.0), r.randf() * 9.0)
			if wd > -70.0 and r.randf() < 0.3:
				moss_cushion(ci, g, mid + Vector2(r.randf_range(-12, 12), r.randf_range(-8, 8)), r.randf_range(7.0, 15.0), r.randf() * 9.0)
	# Grosses racines de la graine qui sortent du sol et y replongent, au bord des chambres.
	var bark := {"clair": ec(g, "racine"), "ombre": ec(g, "racine_ombre"), "reflet": ec(g, "racine_reflet")}
	for rm in g["rooms"]:
		var r := _rng(hash([g["n"], rm["id"], "racines_sol"]))
		var rr := float(rm["r"])
		for i in 3:
			var a := r.randf_range(0.2, PI - 0.2) if i < 2 else r.randf_range(-PI, 0.0)
			var p0: Vector2 = rm["pos"] + Vector2.from_angle(a) * rr * 0.97 * Vector2(1.0, 0.95)
			var a1 := a + PI + r.randf_range(-0.5, 0.5)
			var p1 := p0 + Vector2.from_angle(a1) * rr * r.randf_range(0.22, 0.34)
			var pts := O.curve(p0, p0.lerp(p1, 0.5) + Vector2.from_angle(a1 + PI * 0.5) * r.randf_range(-20, 20), p1, 10)
			var w := r.randf_range(6.0, 10.0)
			O.poly(ci, O.blob(p1 + Vector2(2, 2), w * 1.1, w * 0.6, a, 0.1, 12), Color(ec(g, "trait"), 0.5))
			Creux._root(ci, pts, w, bark)
			# Une radicelle et un peu de mousse dessus.
			var m := pts[4]
			ci.draw_polyline(O.curve(m, m + Vector2(8, 6), m + Vector2(14, 16), 5), Color(bark["ombre"], 0.9), 1.2, true)
			if r.randf() < 0.7:
				moss_cushion(ci, g, pts[6] + Vector2(0, -w * 0.3), w * 0.9, a)
			else:
				polypore(ci, g, pts[3] + Vector2(0, -w * 0.4), w * 0.8, true)


## Une feuille morte, vue de dessus : amande, nervure, bord un peu relevé.
static func leaf(ci: CanvasItem, p: Vector2, s: float, rot: float, col: Color, shade: Color, curled: bool) -> void:
	var pts := PackedVector2Array()
	var w := 0.42 if not curled else 0.28
	for i in 10:
		var u := TAU * i / 10.0
		pts.append(p + Vector2(cos(u) * s, sin(u) * s * w * (1.0 + 0.3 * cos(u))).rotated(rot))
	ci.draw_colored_polygon(Transform2D(0.0, Vector2(0.8, 1.2)) * pts, Color(shade, 0.55))
	ci.draw_colored_polygon(pts, col)
	ci.draw_line(p - Vector2(s, 0).rotated(rot), p + Vector2(s * 1.2, 0).rotated(rot), col.darkened(0.35), 0.8, true)
	if curled:
		ci.draw_line(p + Vector2(-s * 0.6, -s * 0.12).rotated(rot), p + Vector2(s * 0.6, -s * 0.12).rotated(rot), col.lightened(0.18), 1.0, true)


## Polypore en console (champignon des souches) : demi-lune bombée, bandes de croissance.
static func polypore(ci: CanvasItem, g: Dictionary, p: Vector2, s: float, flip: bool) -> void:
	var c := ec(g, "polypore")
	var sh := ec(g, "polypore_ombre")
	var dx := -1.0 if flip else 1.0
	var pts := PackedVector2Array()
	for i in 11:
		var u := PI * i / 10.0
		pts.append(p + Vector2(cos(u) * s * dx, -sin(u) * s * 0.45 + s * 0.12))
	pts.append(p + Vector2(-s * dx, s * 0.2))
	ci.draw_colored_polygon(Transform2D(0.0, Vector2(1.5, 2.5)) * pts, Color(ec(g, "trait"), 0.5))
	ci.draw_colored_polygon(pts, sh)
	var top := PackedVector2Array()
	for i in 11:
		var u := PI * i / 10.0
		top.append(p + Vector2(cos(u) * s * 0.92 * dx, -sin(u) * s * 0.4 + s * 0.02))
	ci.draw_colored_polygon(top, c)
	for k in 2:
		var f := 0.55 + 0.25 * k
		ci.draw_arc(p + Vector2(0, s * 0.05), s * f, PI, TAU, 10, c.lightened(0.18 - 0.1 * k), 1.0, true)
	ci.draw_line(p + Vector2(-s * 0.95, s * 0.14), p + Vector2(s * 0.95, s * 0.14), Color(ec(g, "trait"), 0.8), 1.0, true)


## Coquille d'escargot vide, en spirale.
static func snail_shell(ci: CanvasItem, g: Dictionary, p: Vector2, s: float, rot: float) -> void:
	var c := ec(g, "chair").lerp(ec(g, "feuille_2"), 0.5)
	O.poly(ci, O.blob(p + Vector2(1.2, 1.5), s * 1.1, s * 0.7, rot, 0.1, 10), Color(ec(g, "trait"), 0.45))
	ci.draw_circle(p, s, c.darkened(0.2))
	var pts := PackedVector2Array()
	for i in 18:
		var u := i / 17.0
		pts.append(p + Vector2.from_angle(rot + u * TAU * 1.6) * s * (1.0 - u * 0.85))
	ci.draw_polyline(pts, ec(g, "trait"), 0.9, true)
	ci.draw_circle(p + Vector2(-s * 0.35, -s * 0.35), s * 0.25, Color(c.lightened(0.35), 0.8))


## Cupule de gland tombée d'en haut.
static func acorn_cup(ci: CanvasItem, g: Dictionary, p: Vector2, s: float) -> void:
	var c := ec(g, "feuille_3")
	ci.draw_circle(p + Vector2(1, 1.2), s, Color(ec(g, "trait"), 0.5))
	ci.draw_circle(p, s, c)
	ci.draw_circle(p, s * 0.6, c.darkened(0.3))
	for k in 4:
		ci.draw_circle(p + Vector2.from_angle(k * 1.57 + 0.4) * s * 0.8, 0.6, c.lightened(0.25))
	ci.draw_line(p + Vector2(s * 0.7, -s * 0.5), p + Vector2(s * 1.4, -s * 1.1), ec(g, "brindille"), 1.0, true)


## Turricule de ver : petit tas de terre roulée en spirale.
static func wormcast(ci: CanvasItem, g: Dictionary, p: Vector2, s: float, seed: float) -> void:
	var c := ec(g, "terreau")
	O.poly(ci, O.blob(p + Vector2(1.5, 1.5), s * 1.1, s * 0.6, seed, 0.15, 12), Color(ec(g, "trait"), 0.4))
	for i in 4:
		var k := 1.0 - i * 0.22
		O.poly(ci, O.blob(p + Vector2(0, -i * s * 0.18), s * k, s * 0.55 * k, seed + i, 0.2, 12), c.lightened(0.06 * i))
	ci.draw_arc(p + Vector2(0, -s * 0.5), s * 0.35, PI * 0.9, TAU * 1.1, 8, c.lightened(0.3), 1.0, true)


## Coussin de mousse sombre : quelques dômes serrés, reflet en haut à gauche, brins.
static func moss_cushion(ci: CanvasItem, g: Dictionary, p: Vector2, s: float, seed: float) -> void:
	var dark := ec(g, "mousse")
	var light := ec(g, "mousse_clair")
	O.poly(ci, O.blob(p + Vector2(s * 0.25, s * 0.2), s * 1.05, s * 0.55, seed, 0.2, 14), Color(ec(g, "trait"), 0.45))
	var r := RandomNumberGenerator.new()
	r.seed = int(seed * 1000.0) ^ int(p.x) * 31 ^ int(p.y)
	for i in 4:
		var q := p + Vector2(r.randf_range(-s * 0.55, s * 0.55), r.randf_range(-s * 0.25, s * 0.2))
		var k := r.randf_range(0.4, 0.65)
		O.poly(ci, O.blob(q, s * k, s * k * 0.62, seed + i, 0.15, 12), dark)
		O.poly(ci, O.blob(q + Vector2(-s * k * 0.25, -s * k * 0.2), s * k * 0.55, s * k * 0.32, seed + i + 3, 0.2, 10), light)
	for i in 3:
		var q := p + Vector2(r.randf_range(-s * 0.6, s * 0.6), -s * 0.2)
		ci.draw_line(q, q + Vector2(r.randf_range(-1.5, 1.5), -r.randf_range(2.0, 4.0)), light.lightened(0.15), 0.8, true)


## Paroi d'une chambre de l'humus : mousse qui coule de la lèvre, lichens, voiles de mycélium, trous de
## vers, mousse qui luit (les « moss_spots » au nord).
static func _humus_wall(ci: CanvasItem, g: Dictionary, rm: Dictionary) -> void:
	var r := _rng(hash([g["n"], rm["id"], "paroi_humus"]))
	var dark := ec(g, "mousse")
	var light := ec(g, "mousse_clair")
	var n := int(float(rm["r"]) / 340.0 * 30.0)
	# Mousse qui passe la lèvre et coule sur la paroi en langues.
	for i in n:
		var a := lerpf(-PI + 0.12, -0.12, (i + r.randf()) / n)
		var k := hk(a)
		if k < 0.25 or r.randf() < 0.3:
			continue
		var l := r.randf_range(0.12, 0.35)
		var w := r.randf_range(9.0, 18.0)
		var top := wall_pt(rm, a, 1.0, 1.0)
		var bot := wall_pt(rm, a, 1.0 - l)
		# Un bourrelet de mousse à la lèvre, puis des brins qui pendent.
		O.poly(ci, O.blob(top + Vector2(2.0, 4.0), w, w * 0.42, a * 9.0, 0.25, 14), Color(ec(g, "trait"), 0.45))
		O.poly(ci, O.blob(top + Vector2(0, 2.0), w, w * 0.4, a * 9.0, 0.25, 14), dark)
		O.poly(ci, O.blob(top + Vector2(-w * 0.25, 0.0), w * 0.55, w * 0.2, a * 7.0, 0.2, 10), light)
		for j in r.randi_range(2, 4):
			var x := r.randf_range(-w * 0.7, w * 0.7)
			var q := top + Vector2(x, w * 0.3)
			var e := q.lerp(bot, r.randf_range(0.4, 1.0)) + Vector2(x * 0.2, 0)
			var mid := q.lerp(e, 0.5) + Vector2(r.randf_range(-3, 3), 0)
			ci.draw_polyline(PackedVector2Array([q, mid, e]), Color(dark.lightened(0.05), 0.95), r.randf_range(1.6, 2.8), true)
			ci.draw_circle(e, 1.4, light)
	# Lichens en rosettes sur les strates.
	var lich := ec(g, "lichen")
	for i in 26:
		var a := r.randf_range(-PI + 0.2, -0.2)
		if hk(a) < 0.3:
			continue
		var p := wall_pt(rm, a, r.randf_range(0.15, 0.8))
		var s := r.randf_range(2.0, 4.5)
		for j in 5:
			ci.draw_circle(p + Vector2.from_angle(TAU * j / 5.0 + a) * s * 0.7, s * 0.45, Color(lich, 0.55))
		ci.draw_circle(p, s * 0.35, Color(lich.lightened(0.2), 0.7))
	# Voiles de mycélium sur la paroi : des fils qui descendent en éventail.
	var fil := ec(g, "fil")
	for i in 5:
		var a := r.randf_range(-PI + 0.3, -0.3)
		if hk(a) < 0.35:
			continue
		var top := wall_pt(rm, a, r.randf_range(0.7, 0.95))
		for j in r.randi_range(5, 9):
			var e := top + Vector2(r.randf_range(-26, 26), room_h(rm) * hk(a) * r.randf_range(0.3, 0.6))
			_hypha(ci, top, e, Color(fil, r.randf_range(0.12, 0.28)), r.randf() * 6.0)
	# Polypores en consoles, étagés sur la paroi.
	for i in 5:
		var a := r.randf_range(-PI + 0.35, -0.35)
		if hk(a) < 0.4:
			continue
		var p := wall_pt(rm, a, r.randf_range(0.3, 0.75))
		for j in r.randi_range(2, 4):
			polypore(ci, g, p + Vector2(r.randf_range(-8, 8), -j * r.randf_range(7.0, 10.0)), r.randf_range(5.0, 10.0) * (1.0 - j * 0.15), r.randf() < 0.5)
	# Trous de vers dans la paroi.
	for i in 6:
		var a := r.randf_range(-PI + 0.3, -0.3)
		if hk(a) < 0.3:
			continue
		var p := wall_pt(rm, a, r.randf_range(0.2, 0.7))
		var s := r.randf_range(3.0, 6.0)
		O.poly(ci, O.blob(p, s * 1.3, s, a, 0.1, 10), _strata_col(g, str(rm["region"]), 0.8).lightened(0.12))
		O.poly(ci, O.blob(p + Vector2(0.5, 0.8), s, s * 0.75, a, 0.1, 10), ec(g, "trait"))


## Parois des couloirs de l'humus : mousse à la lèvre, lichens.
static func _humus_corridor_wall(ci: CanvasItem, g: Dictionary, w: Array) -> void:
	var p0: Vector2 = w[0]
	var p1: Vector2 = w[1]
	var s: Vector2 = w[2]
	var h: float = w[3]
	var r := _rng(hash([g["n"], p0, p1, "humus"]))
	var dark := ec(g, "mousse")
	var light := ec(g, "mousse_clair")
	var lich := ec(g, "lichen")
	var len := p0.distance_to(p1)
	for i in int(len / 60.0):
		var top := p0.lerp(p1, r.randf()) + Vector2(0.0, -h) + s * T
		if r.randf() < 0.6:
			var ww := r.randf_range(8.0, 18.0)
			var l := h * r.randf_range(0.12, 0.35)
			O.poly(ci, O.blob(top + Vector2(0, 2.0), ww, ww * 0.4, top.x, 0.25, 12), dark)
			O.poly(ci, O.blob(top + Vector2(-ww * 0.25, 0.0), ww * 0.5, ww * 0.18, top.y, 0.2, 10), light)
			for j in 2:
				var q0 := top + Vector2(r.randf_range(-ww * 0.6, ww * 0.6), ww * 0.3)
				ci.draw_polyline(PackedVector2Array([q0, q0 + Vector2(1, l * 0.5), q0 + Vector2(-1, l)]), dark, 1.8, true)
		var q := top + Vector2(r.randf_range(-20, 20), h * r.randf_range(0.3, 0.8))
		ci.draw_circle(q, r.randf_range(1.5, 3.2), Color(lich, 0.5))


## Mousse qui luit (sources de lumière douces de la nuit, avec les champignons) : par chambre, des plaques
## au pied des parois loin des grappes de champignons, et une ou deux dans la paroi au nord ; au bord des
## couloirs. Toujours le même tirage. [{pos, size, seed, power}]
static func moss_spots(g: Dictionary) -> Array:
	if g.has("_moss"):
		return g["_moss"]
	var out := []
	var glows := glow_spots(g)
	for rm in g["rooms"]:
		var r := _rng(hash([g["n"], rm["id"], "mousse_lueur"]))
		var n := 2 if rm["kind"] == "puits" else 8
		var tries := 0
		var got := 0
		while got < n and tries < 40:
			tries += 1
			var a := r.randf() * TAU
			var on_wall: bool = got < 3 and rm["kind"] != "puits"
			if on_wall:
				a = r.randf_range(-PI + 0.5, -0.5)
			var p := wall_pt(rm, a, r.randf_range(0.25, 0.55)) if on_wall else wall_pt(rm, a, 0.0, -r.randf_range(26.0, 60.0))
			var near := false
			for gl in glows:
				if p.distance_to(gl["pos"]) < 140.0:
					near = true
					break
			for m in out:
				if p.distance_to(m["pos"]) < 140.0:
					near = true
					break
			if near:
				continue
			out.append({"pos": p, "size": r.randf_range(9.0, 15.0) * (0.75 if on_wall else 1.0), "seed": r.randf() * 9.0, "power": r.randf_range(0.5, 0.75)})
			got += 1
	for co in g["corridors"]:
		var r := _rng(hash([g["n"], co["a"], co["b"], "mousse_lueur"]))
		var cl := clipped(co)
		var len: float = cl[0].distance_to(cl[1])
		var hw := float(co["w"]) * 0.5
		var nn: Vector2 = (co["b"] - co["a"]).orthogonal().normalized()
		for i in int(len / 380.0):
			var p: Vector2 = cl[0].lerp(cl[1], (i + r.randf_range(0.3, 0.7)) / floorf(len / 380.0)) + nn * (1.0 if r.randf() < 0.5 else -1.0) * (hw - 22.0)
			if walk_dist(g, p) > -8.0:
				continue
			var near := false
			for gl in glows:
				if p.distance_to(gl["pos"]) < 140.0:
					near = true
			if not near:
				out.append({"pos": p, "size": r.randf_range(7.0, 11.0), "seed": r.randf() * 9.0, "power": r.randf_range(0.4, 0.6)})
	g["_moss"] = out
	return out


## Corps d'une plaque de mousse qui luit (cuit) : coussin sombre piqué de points vert d'eau.
static func glow_moss_body(ci: CanvasItem, g: Dictionary, p: Vector2, s: float, seed: float) -> void:
	moss_cushion(ci, g, p, s, seed)
	var lum := ec(g, "mousse_lueur")
	var r := RandomNumberGenerator.new()
	r.seed = int(seed * 977.0)
	for i in 9:
		var q := p + Vector2(r.randf_range(-s * 0.8, s * 0.8), r.randf_range(-s * 0.45, s * 0.25))
		ci.draw_circle(q, r.randf_range(0.8, 1.7), Color(lum, r.randf_range(0.6, 0.95)))


# --- Détails de l'humus (trouvailles, vague 2 : sans récompense) ---

## Teinte d'une région ramenée sous terre (palette franche du bestiaire).
static func _reg_tint(g: Dictionary, reg: String, key := "clair", k := 0.4) -> Color:
	var b: Dictionary = Art.BESTIAIRE.get(reg, Art.BESTIAIRE["commun"])
	return under(b.get(key, b["clair"]), str(g["palette"]), k)


## Les racines des arbres de surface de la région, qui passent la lèvre au nord de sa chambre et pendent :
## ronces à épines, faisceaux de mycélium à petits chapeaux, radicelles du saule qui gouttent, racines
## fines des landes, racines perlées de verre, racines pétrifiées en tronçons.
static func _surface_roots(ci: CanvasItem, g: Dictionary, rm: Dictionary, reg: String) -> void:
	var r := _rng(hash([g["n"], rm["id"], "surface"]))
	var ink := Color(ec(g, "trait"), 0.85)
	var main := _reg_tint(g, reg, "ombre", 0.35)
	var lit := _reg_tint(g, reg, "clair", 0.3)
	var hi := _reg_tint(g, reg, "reflet", 0.25)
	for i in 9:
		var a := -PI * 0.5 + r.randf_range(-0.95, 0.95)
		var k := hk(a)
		if k < 0.35:
			continue
		var top := wall_pt(rm, a, 1.0) + Vector2(0, 2)
		var l := room_h(rm) * k * r.randf_range(0.45, 0.8)
		var sway := r.randf_range(-14.0, 14.0)
		var pts := O.curve(top, top + Vector2(sway * 0.4, l * 0.5), top + Vector2(sway, l), 8)
		var w := r.randf_range(2.0, 4.0)
		match reg:
			"ronce":
				O.brush(ci, pts, w + 1.4, ink, 1.0, 0.2)
				O.brush(ci, pts, w, main, 1.0, 0.2)
				for j in range(1, pts.size() - 1):
					var d := (pts[j + 1] - pts[j]).normalized()
					var side := d.orthogonal() * (1.0 if j % 2 == 0 else -1.0)
					ci.draw_colored_polygon(PackedVector2Array([pts[j] + d * 2.0, pts[j] - d * 2.0, pts[j] + side * (w + 4.0) + d * 1.5]), lit)
			"spore":
				for j in 3:
					var off := Vector2(r.randf_range(-5.0, 5.0), 0)
					var q := O.curve(top + off, top + off * 2.0 + Vector2(sway * 0.3, l * 0.5), top + off * 3.0 + Vector2(sway, l * r.randf_range(0.7, 1.0)), 8)
					ci.draw_polyline(q, Color(ec(g, "fil"), 0.55), 1.0, true)
				var e := pts[pts.size() - 1]
				ci.draw_colored_polygon(Art.ellipse(e + Vector2(0, 2), 5.0, 3.0, 10), ec(g, "chapeau"))
				ci.draw_line(e - Vector2(0, 1), e + Vector2(0, 4), ec(g, "chair"), 1.0, true)
			"seve":
				O.brush(ci, pts, w + 1.0, ink, 1.0, 0.6)
				O.brush(ci, pts, w * 0.7, main, 1.0, 0.6)
				for j in 4:
					var q0 := pts[2 + j]
					var q := O.curve(q0, q0 + Vector2(r.randf_range(-6, 6), 14.0), q0 + Vector2(r.randf_range(-8, 8), r.randf_range(24.0, 40.0)), 6)
					ci.draw_polyline(q, Color(main.lightened(0.1), 0.8), 1.0, true)
				Art._drop(ci, pts[pts.size() - 1] + Vector2(0, 6), 2.6, _reg_tint(g, "aube", "clair", 0.35))
			"vent":
				for j in 4:
					var q := O.curve(top, top + Vector2(r.randf_range(-14, 14), l * 0.4), top + Vector2(sway + r.randf_range(-10, 10), l * r.randf_range(0.6, 1.0)), 7)
					ci.draw_polyline(q, Color(hi.darkened(0.25), 0.75), 1.0, true)
				O.tuft(ci, top + Vector2(0, -1), 7.0, lit, main, i, true)
			"aube":
				O.brush(ci, pts, w + 1.2, ink, 1.0, 0.3)
				O.brush(ci, pts, w * 0.8, main, 1.0, 0.3)
				for j in [3, 5, 7]:
					if j < pts.size():
						var c := pts[j]
						ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(3, 0), c + Vector2(0, 5), c + Vector2(-3, 0)]), Color(hi, 0.9))
			"racine":
				# Tronçons de pierre, cassés net.
				for j in range(0, pts.size() - 1, 2):
					var a0 := pts[j]
					var a1 := pts[mini(j + 2, pts.size() - 1)]
					ci.draw_line(a0, a1, ink, w + 3.0, true)
					ci.draw_line(a0, a1, main.lerp(Color(0.5, 0.5, 0.48), 0.4), w + 1.0, true)
					ci.draw_line(a1 + (a1 - a0).orthogonal().normalized() * (w * 0.6), a1 - (a1 - a0).orthogonal().normalized() * (w * 0.6), ink, 1.0, true)


## Un fossile dans le sol de la chambre, à la forme vague du gardien de la région à la surface : la rose
## de la Mère-Ronce, le chapeau de l'Amanite-Mère, les branches du Saule, le Harfang ailes ouvertes, la
## Phalène, l'Ancien. Une empreinte claire à peine marquée, au sud-est de la chambre.
static func _fossil(ci: CanvasItem, g: Dictionary, rm: Dictionary, reg: String) -> void:
	var r := _rng(hash([g["n"], rm["id"], "fossile"]))
	var rad := float(rm["r"])
	var c: Vector2 = rm["pos"] + Vector2.from_angle(r.randf_range(0.3, 1.2)) * rad * 0.5
	var s := 0.85 * clampf(rad / 340.0, 0.7, 1.2)
	var slab := _floor_col(g, reg, "sol_clair").lightened(0.06)
	O.poly(ci, O.blob(c, 74.0 * s, 44.0 * s, r.randf() * 9.0, 0.16, 28), Color(slab, 0.35))
	var line := Color(_floor_col(g, reg, "sol_sombre").darkened(0.35), 0.55)
	var rim := Color(slab.lightened(0.2), 0.35)
	var lines: Array = []
	match reg:
		"ronce":
			# Une rose et deux bras de ronce enroulés.
			for i in 5:
				var a := TAU * i / 5.0
				lines.append(_arc_pts(c + Vector2.from_angle(a) * 9.0 * s, 10.0 * s, a - 1.3, a + 1.3))
			for sd: float in [-1.0, 1.0]:
				var sp := PackedVector2Array()
				for j in 16:
					var u := j / 15.0
					sp.append(c + Vector2(sd * (14.0 + 40.0 * u) * s, (-6.0 + 22.0 * sin(u * 5.0)) * s * 0.6))
				lines.append(sp)
		"spore":
			lines.append(_arc_pts(c + Vector2(0, 4) * s, 40.0 * s, PI, TAU, Vector2(1.0, 0.55)))
			for i in 7:
				var x := lerpf(-32.0, 32.0, i / 6.0) * s
				lines.append(PackedVector2Array([c + Vector2(x * 0.6, 4.0 * s), c + Vector2(x, -10.0 * s + absf(x) * 0.25)]))
			lines.append(PackedVector2Array([c + Vector2(-7, 4) * s, c + Vector2(-9, 30) * s, c + Vector2(9, 30) * s, c + Vector2(7, 4) * s]))
		"seve":
			lines.append(PackedVector2Array([c + Vector2(0, 28) * s, c + Vector2(2, 0) * s, c + Vector2(0, -22) * s]))
			for i in 7:
				var x := lerpf(-46.0, 46.0, i / 6.0) * s
				lines.append(O.curve(c + Vector2(x * 0.3, -22.0 * s), c + Vector2(x, -18.0 * s), c + Vector2(x * 1.1, 14.0 * s), 6))
		"vent":
			lines.append(_arc_pts(c + Vector2(0, -12) * s, 13.0 * s, 0.0, TAU))
			lines.append(_arc_pts(c + Vector2(-5, -13) * s, 3.5 * s, 0.0, TAU))
			lines.append(_arc_pts(c + Vector2(5, -13) * s, 3.5 * s, 0.0, TAU))
			for sd: float in [-1.0, 1.0]:
				lines.append(O.curve(c + Vector2(sd * 10.0, -4.0) * s, c + Vector2(sd * 40.0, -24.0) * s, c + Vector2(sd * 62.0, 6.0) * s, 8))
				for j in 4:
					var x := sd * (24.0 + 10.0 * j)
					lines.append(PackedVector2Array([c + Vector2(x, -8.0 - 3.0 * j) * s, c + Vector2(x + sd * 4.0, 10.0) * s]))
		"aube":
			lines.append(PackedVector2Array([c + Vector2(0, -20) * s, c + Vector2(0, 22) * s]))
			for sd: float in [-1.0, 1.0]:
				lines.append(_arc_pts(c + Vector2(sd * 22.0, -8.0) * s, 20.0 * s, 0.0, TAU, Vector2(1.0, 0.75)))
				lines.append(_arc_pts(c + Vector2(sd * 16.0, 14.0) * s, 13.0 * s, 0.0, TAU, Vector2(1.0, 0.8)))
				lines.append(O.curve(c + Vector2(0, -20) * s, c + Vector2(sd * 6.0, -34.0) * s, c + Vector2(sd * 14.0, -38.0) * s, 6))
		"racine":
			lines.append(PackedVector2Array([c + Vector2(-8, 26) * s, c + Vector2(-6, -16) * s, c + Vector2(6, -16) * s, c + Vector2(8, 26) * s]))
			lines.append(_arc_pts(c + Vector2(0, -24) * s, 9.0 * s, 0.0, TAU))
			for sd: float in [-1.0, 1.0]:
				lines.append(O.curve(c + Vector2(sd * 6.0, -8.0) * s, c + Vector2(sd * 30.0, -14.0) * s, c + Vector2(sd * 44.0, -34.0) * s, 6))
				lines.append(O.curve(c + Vector2(sd * 8.0, 24.0) * s, c + Vector2(sd * 26.0, 26.0) * s, c + Vector2(sd * 42.0, 34.0) * s, 6))
	# Empreinte : un trait creux, et son rebord clair décalé vers la lumière.
	for pl in lines:
		if pl.size() < 2:
			continue
		ci.draw_polyline(Transform2D(0.0, Vector2(-1.2, -1.2)) * pl, rim, 2.2, true)
		ci.draw_polyline(pl, line, 1.6, true)


static func _arc_pts(c: Vector2, rad: float, a0: float, a1: float, k := Vector2.ONE, n := 14) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		out.append(c + Vector2(cos(a) * k.x, sin(a) * k.y) * rad)
	return out
