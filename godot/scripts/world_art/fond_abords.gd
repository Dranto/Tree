## Les abords du fond de la descente (finitions D4, « le fond devient un lieu ») : la terre autour de l'arène de la Racine de la Flétrissure et du puits de lumière, cuite dans les carreaux d'etage_decor.gd comme les abords du creux de la finale.
##
## Vu d'en haut, de trois quarts, tout autour des deux creux (l'arène au nord, le puits au sud) :
##   - la terre de cendre affaissée vers l'arène : failles concentriques, dalles soulevées, reflet de braise
##     au nord (derrière le pivot), la lumière du puits qui déborde au sud ;
##   - les racines latérales de la Racine, calcinées, qui partent de l'arène dans toutes les directions, et les
##     veines noires de la Flétrissure fendues de braise (ces points chauds sont animés en direct) ;
##   - au nord, la couronne du pivot : trois racines énormes qui plongent dans l'arène, et l'éboulis de sa chute ;
##   - le lien avec les trois étages au-dessus, chacun d'un côté, ce que la descente a traversé et qui a coulé
##     jusqu'ici : l'humus à l'ouest (mycélium, chapeaux pâles, lueurs bleues, éclats de la coque de la Nymphe),
##     les galeries à l'est (argile rouge, bouches de terriers, anneaux du Rhizome, plumes du Harfang terré),
##     la nappe au sud, autour du puits (flaques d'eau de cendre, pierres mouillées, algues, un éclat du Socle) ;
##   - les racines pâles de la graine, venues de la surface, qui descendent vers le puits ;
##   - le menu : cendre, galets, os, touffes sèches.
## Tout est tiré une fois (graines fixes) de la géométrie de la carte (etage_map.gd › rooms), en liste
## d'éléments avec leur boîte : chaque carreau ne dessine que ceux qui le touchent. Dessin seul : aucune
## collision ; ce qui touche le sol marchable est recouvert par les parois et les sols (etage_paint.gd).
extends RefCounted

const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const Paint = preload("res://scripts/world_art/etage_paint.gd")
const Finale = preload("res://scripts/world_art/finale_abords.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

## Distance au sol marchable jusqu'où l'on dessine (px) : l'écran le plus large, caméra reculée, n'en voit pas
## plus pendant le combat.
const PORTEE := 1350.0
## Au-delà (assombri), les carreaux sont cuits à demi-résolution (etage_decor.gd).
const LOIN := 700.0
## Côtés des étages autour de l'arène (angle en degrés depuis son centre, 0 : est, 90 : sud).
const HUMUS := 180.0
const GALERIES := 0.0
## Couronne du pivot (nord de l'arène).
const COURONNE := -90.0

static var _items: Array = []
static var _key := ""
static var _glows: Array = []
## Ce qui bouge en direct (draw_live) : lumières qui courent le long d'un tracé [pts, couleur, vitesse,
## phase, taille], flaques où tombent des gouttes [centre, rx, ry, période, phase], champignons qui luisent
## [pos, rayon, phase], points de la lèvre d'où la terre s'égrène [pos, phase].
static var _pulses: Array = []
static var _pools: Array = []
static var _caps: Array = []
static var _dust: Array = []
static var _g := {}


# --- Géométrie ---

## L'arène (chambre « racine ») et le puits ; à défaut, la chambre la plus loin du puits.
static func arena(g: Dictionary) -> Dictionary:
	var best := {}
	for rm in g["rooms"]:
		if str(rm["id"]) == "racine":
			return rm
		if rm["kind"] == "chambre" and (best.is_empty() or float(rm["r"]) > float(best["r"])):
			best = rm
	return best if not best.is_empty() else g["rooms"][0]


static func well(g: Dictionary) -> Dictionary:
	for rm in g["rooms"]:
		if rm["kind"] == "puits":
			return rm
	return g["rooms"][0]


## Point de la lèvre de la chambre rm à l'angle deg (degrés), poussé de d px vers l'extérieur.
static func atd(rm: Dictionary, deg: float, d: float) -> Vector2:
	return Paint.wall_pt(rm, deg_to_rad(deg), 1.0, d)


## Distance au sol marchable, la paroi du nord comprise (elle monte au-dessus de la lèvre).
static func dist(p: Vector2) -> float:
	return minf(Paint.walk_dist(_g, p), Paint.walk_dist(_g, p + Vector2(0.0, Paint.H * 1.45)) + Paint.T)


## Un objet de rayon rad tient-il dans la terre (hors des creux, de leurs parois et de leur ombre) ?
static func is_free(p: Vector2, rad: float) -> bool:
	var d := dist(p)
	return d > rad + 40.0 and d < PORTEE


static func far_k(d: float) -> float:
	return clampf(d / 1000.0, 0.0, 1.0)


static func kp(p: Vector2) -> float:
	return far_k(maxf(0.0, dist(p)))


## Plus c'est loin des creux, plus c'est sombre.
static func dim(col: Color, k: float) -> Color:
	return col.darkened(0.12 + 0.42 * k)


static func dpal(pal: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in pal:
		out[key] = dim(pal[key], k)
	return out


## Couleur du fond (Art.ETAGES.fond).
static func fc(key: String) -> Color:
	return Art.etc("fond", key)


## Couleur d'un étage au-dessus, ramenée dans la cendre du fond.
static func up(col: Color, k := 0.4) -> Color:
	return Paint.under(col, "fond", k)


static func _box(pts: PackedVector2Array, m: float) -> Rect2:
	var b := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		b = b.expand(p)
	return b.grow(m)


static func _add(box: Rect2, fn: Callable) -> void:
	_items.append([box, fn])


## Un point tiré dans la terre autour de l'arène, entre deg ± span (degrés) et d0..d1 px de sa lèvre.
static func _spread(rng: RandomNumberGenerator, rm: Dictionary, deg: float, span: float, d0: float, d1: float) -> Vector2:
	return atd(rm, deg + rng.randf_range(-span, span), rng.randf_range(d0, d1))


## Un point libre tiré par spread (ou Vector2.INF après quelques essais).
static func _place(rng: RandomNumberGenerator, rm: Dictionary, deg: float, span: float, d0: float, d1: float, rad: float) -> Vector2:
	for i in 12:
		var p := _spread(rng, rm, deg, span, d0, d1)
		if is_free(p, rad):
			return p
	return Vector2.INF


# --- Carreaux ---

## Le carreau rect est-il dans les abords (à cuire) ?
static func wants(g: Dictionary, rect: Rect2) -> bool:
	if not is_fond(g):
		return false
	return Paint.walk_dist(g, rect.get_center()) < PORTEE + rect.size.length() * 0.5


## Le carreau est-il tout entier loin des creux (cuit à demi-résolution) ?
static func is_far(g: Dictionary, rect: Rect2) -> bool:
	return is_fond(g) and Paint.walk_dist(g, rect.get_center()) - rect.size.length() * 0.5 > LOIN


static func is_fond(g: Dictionary) -> bool:
	return str(g.get("palette", "")) == "fond"


## Dessine les abords qui touchent le carreau rect (px du monde), sur la terre du dessus et sous les creux.
static func paint_tile(ci: CanvasItem, rect: Rect2, g: Dictionary) -> void:
	for it in items(g):
		if (it[0] as Rect2).intersects(rect):
			(it[1] as Callable).call(ci)


## Points chauds des veines (braises animées en direct, draw_embers).
static func glows(g: Dictionary) -> Array:
	items(g)
	return _glows


## Les braises des veines, vivantes (etage_decor.gd › Glow) : seulement celles de la vue.
static func _embers(pts: Array, t: float, view: Rect2) -> void:
	var ember := Art.bc("braise")
	var hot := Art.bc("braise_coeur")
	for i in pts.size():
		var q: Vector2 = pts[i]
		if not view.has_point(q):
			continue
		var beat := 0.5 + 0.5 * sin(t * (1.3 + 0.17 * (i % 5)) + i * 2.1)
		var a := 0.12 + 0.12 * beat
		_dot(q, 9.0 + 4.0 * beat, Color(ember, a * 0.6))
		_dot(q, 3.0 + 1.5 * beat, Color(hot, a * 1.6), 6)
		var f := fposmod(t * 0.35 + i * 0.381, 1.0)
		_dot(q + Vector2(6.0 * sin(t * 1.7 + i), -f * 70.0), 1.6 * (1.0 - f) + 0.6, Color(hot, 0.7 * sin(PI * f)), 4)


# --- Liste des éléments ---

## Les éléments des abords, dans l'ordre du dessin : [boîte (Rect2), Callable(ci)].
static func items(g: Dictionary) -> Array:
	var key := str([g["n"], g["rooms"].size(), arena(g)["pos"], arena(g)["r"], well(g)["pos"], well(g)["r"]])
	if key == _key and not _items.is_empty():
		return _items
	_key = key
	_items = []
	_glows = []
	_pulses = []
	_pools = []
	_caps = []
	_dust = []
	_g = {"n": g["n"], "palette": g["palette"], "rooms": g["rooms"], "corridors": g["corridors"]}
	var ar := arena(g)
	var wl := well(g)
	_wash(ar, wl)
	_faults(ar)
	_seep(wl)
	_humus(ar)
	_galeries(ar)
	_veins(ar)
	_roots(ar)
	_seed_roots(wl)
	_crown(ar)
	_relics(ar)
	_nappe(ar, wl)
	_scatter(ar, wl)
	return _items


# --- Couche 1 : la terre de cendre ---

## Lavis : anneaux de terre remuée autour des lèvres, grandes taches ; un reflet de braise derrière le pivot
## (nord de l'arène), la lumière du puits qui déborde au sud.
static func _wash(ar: Dictionary, wl: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	var light := fc("croute")
	var dark := fc("terre").darkened(0.4)
	for rm in [ar, wl]:
		for i in 5:
			var d := 50.0 + i * 90.0
			var pts := PackedVector2Array()
			for j in 120:
				var a := TAU * j / 120.0
				pts.append(Paint.wall_pt(rm, a, 1.0, d + 20.0 * O.wave(a * 5.0, 3.0 + i)))
			var col := Color(light, 0.15 - 0.025 * i)
			_add(_box(pts, 2.0), func(ci): O.poly(ci, pts, col))
	for i in 70:
		var ap: Vector2 = ar["pos"]
		var wp: Vector2 = wl["pos"]
		var ar_r := float(ar["r"])
		var p := ap + Vector2(rng.randf_range(-1.0, 1.0) * (ar_r + PORTEE), rng.randf_range(-ar_r - PORTEE, (wp.y - ap.y) + float(wl["r"]) + PORTEE))
		var d := dist(p)
		if d < 0.0 or d > PORTEE:
			continue
		var rx := rng.randf_range(140.0, 360.0)
		var pts := O.blob(p, rx, rx * rng.randf_range(0.45, 0.7), i * 1.7, 0.22, 36, rng.randf_range(-0.4, 0.4))
		var col := Color(light if i % 3 else dark, rng.randf_range(0.10, 0.2) * (1.0 - 0.5 * far_k(d)))
		_add(_box(pts, 2.0), func(ci): O.poly(ci, pts, col))
	# Le reflet de la braise du pivot sur la terre du nord.
	var ember := Art.bc("braise")
	var c := atd(ar, COURONNE, 160.0)
	for i in 6:
		var k := 1.0 - i * 0.14
		var pts := O.blob(c, 760.0 * k, 360.0 * k, 2.0 + i, 0.14, 48)
		var col := Color(ember, 0.022)
		_add(_box(pts, 2.0), func(ci): O.poly(ci, pts, col))
	# La lumière du puits déborde un peu sur la terre autour de lui.
	var lc := fc("lueur")
	for i in 6:
		var k := 1.0 - i * 0.13
		var wpos: Vector2 = wl["pos"]
		var wr := float(wl["r"])
		var pts := O.blob(wpos + Vector2(0, 30), (wr + 420.0) * k, (wr + 260.0) * k, 5.0 + i, 0.12, 48)
		var col := Color(lc, 0.016)
		_add(_box(pts, 2.0), func(ci): O.poly(ci, pts, col))


## La terre affaissée vers l'arène : failles concentriques (fente noire, bord soulevé plus clair du côté de
## l'arène), fentes qui en rayonnent ; dalles soulevées entre elles.
static func _faults(ar: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4402
	var crack := fc("fissure")
	var lip := fc("croute").lightened(0.06)
	var apos: Vector2 = ar["pos"]
	var cen: Vector2 = apos - Vector2(0, Paint.room_h(ar) * 0.3)
	for ring: float in [170.0, 420.0, 720.0, 1060.0]:
		var a := rng.randf() * TAU
		var end := a + TAU
		while a < end:
			var span := rng.randf_range(0.3, 0.8) * (600.0 / (ring + 400.0))
			var pts := PackedVector2Array()
			var n := 14
			for j in n + 1:
				var u := a + span * j / n
				pts.append(Paint.wall_pt(ar, u, 1.0, ring + 26.0 * O.wave(u * 9.0, ring) + rng.randf_range(-4.0, 4.0)))
			a += span + rng.randf_range(0.05, 0.3) * (600.0 / (ring + 400.0))
			var mid := pts[n / 2]
			if dist(mid) < 30.0:
				continue
			var k := far_k(dist(mid))
			var w := rng.randf_range(8.0, 15.0) * (1.0 - 0.3 * k)
			var lipc := Color(dim(lip, k), 0.7)
			var cr := Color(crack, 0.9)
			var inner := PackedVector2Array()
			for p in pts:
				inner.append(p - (p - cen).normalized() * (w * 0.6 + 2.0))
			_add(_box(pts, 30.0), func(ci):
				O.brush(ci, inner, w * 0.5, lipc, 0.8, 0.8)
				O.brush(ci, pts, w, cr, 0.9, 0.9)
				O.brush(ci, pts, w * 0.35, Color(0, 0, 0, 0.8), 0.9, 0.9))
			if rng.randf() < 0.75:
				var from := pts[rng.randi_range(3, n - 3)]
				var dir := (from - cen).normalized().rotated(rng.randf_range(-0.5, 0.5)) * (1.0 if rng.randf() < 0.5 else -1.0)
				var q := PackedVector2Array([from])
				for j in 4:
					q.append(q[q.size() - 1] + dir.rotated(rng.randf_range(-0.5, 0.5)) * rng.randf_range(18.0, 40.0))
				var cw := w * 0.6
				_add(_box(q, 8.0), func(ci): O.brush(ci, q, cw, cr, 0.0, 1.0))
	for i in 40:
		var c := _place(rng, ar, rng.randf_range(-180.0, 180.0), 0.0, 60.0, 1150.0, 90.0)
		if c == Vector2.INF:
			continue
		var k := kp(c)
		var w := rng.randf_range(50.0, 110.0)
		var top := O.blob(c, w, w * 0.45, i * 2.1, 0.14, 9, rng.randf_range(-0.5, 0.5))
		var edge := Transform2D(0.0, Vector2(0, 7)) * top
		var tc := Color(dim(fc("croute"), k), 0.55)
		var ec := Color(crack, 0.8)
		_add(_box(edge, 4.0), func(ci):
			O.poly(ci, edge, ec)
			O.poly(ci, top, tc)
			ci.draw_polyline(top + PackedVector2Array([top[0]]), Color(crack, 0.6), 1.2, true))


## L'eau de la nappe suinte jusqu'au fond : une auréole sombre et mouillée autour du puits (sous la vase).
static func _seep(wl: Dictionary) -> void:
	var wet := fc("vase")
	for i in 4:
		var pts := PackedVector2Array()
		for j in 96:
			var a := TAU * j / 96.0
			var sud := 0.5 + 0.5 * sin(a)
			pts.append(Paint.wall_pt(wl, a, 1.0, 40.0 + 70.0 * i + 120.0 * sud + 30.0 * O.wave(a * 4.0, 7.0 + i)))
		var col := Color(wet, 0.28 - 0.05 * i)
		_add(_box(pts, 2.0), func(ci): O.poly(ci, pts, col))


# --- Couche 2 : les étages au-dessus ---

## Ouest : l'humus. Le mycélium a coulé jusqu'ici : un réseau de fils blancs dans la cendre, des chapeaux
## pâles et violets, des lueurs bleues, des éclats de la coque de la Nymphe.
static func _humus(ar: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	var fil := Art.etc("humus", "fil")
	# Le réseau : des nœuds reliés à leurs voisins.
	var nodes := []
	for i in 60:
		var p := _place(rng, ar, HUMUS, 48.0, 40.0, 1250.0, 10.0)
		if p != Vector2.INF:
			nodes.append(p)
	for i in nodes.size():
		var a: Vector2 = nodes[i]
		for j in nodes.size():
			var b: Vector2 = nodes[j]
			if j <= i or a.distance_to(b) > 240.0:
				continue
			var k := kp(a.lerp(b, 0.5))
			var col := Color(fil, 0.16 * (1.0 - 0.6 * k))
			var salt := float(i * 7 + j)
			_add(_box(PackedVector2Array([a, b]), 20.0), func(ci): D.hypha(ci, Transform2D.IDENTITY, a, b, 1.3, col, 9.0, salt))
			# Le réseau s'allume encore : un éclat bleu court sur un fil sur trois.
			if (i + j) % 3 == 0:
				_pulses.append([PackedVector2Array([a, a.lerp(b, 0.5) + (b - a).orthogonal().normalized() * 4.0, b]), Art.etc("humus", "champi_lueur"), rng.randf_range(0.25, 0.45), rng.randf(), 2.2 * (1.0 - 0.6 * k)])
		var kk := kp(a)
		var dot := Color(fil, 0.3 * (1.0 - 0.6 * kk))
		_add(Rect2(a - Vector2(6, 6), Vector2(12, 12)), func(ci): ci.draw_circle(a, 2.4, dot))
	# Grappes de champignons, et leur lueur (cuite : la lumière vivante est celle des braises).
	for i in 16:
		var c := _place(rng, ar, HUMUS, 44.0, 70.0, 1100.0, 70.0)
		if c == Vector2.INF:
			continue
		var k := kp(c)
		var s := rng.randf_range(0.7, 1.25) * (1.0 - 0.25 * k)
		var seed := 4410 + i * 13
		var glow := i % 3 == 0
		var lum := Art.etc("humus", "champi_lueur")
		if glow:
			_caps.append([c + Vector2(0, -16) * s, 60.0 * s * (1.0 - 0.4 * k), rng.randf() * TAU])
		_add(Rect2(c - Vector2(110, 110) * s, Vector2(220, 170) * s), func(ci):
			if glow:
				for j in 4:
					var rr := (100.0 - 20.0 * j) * s
					O.poly(ci, O.blob(c + Vector2(0, -10) * s, rr, rr * 0.6, j, 0.1, 24), Color(lum, 0.035 * (1.0 - k)))
			_mushrooms(ci, c, s, k, seed, glow))
	# Éclats de la coque de la Nymphe (verre et or), pris dans la cendre.
	for i in 9:
		var c := _place(rng, ar, HUMUS + 12.0, 30.0, 120.0, 800.0, 30.0)
		if c == Vector2.INF:
			continue
		var s := rng.randf_range(9.0, 18.0)
		var a := rng.randf() * TAU
		var l := 0.55 * (1.0 - kp(c))
		_add(Rect2(c - Vector2(s, s) * 1.6, Vector2(s, s) * 3.2), func(ci):
			O.cast_shadow(ci, c + Vector2(0, s * 0.5), s * 1.6, 6.0, 0.25)
			D.shard(ci, Transform2D.IDENTITY, c, s, a, 1, l))


## Une grappe de champignons de l'humus vue de trois quarts : pied pâle, chapeau violet ou pâle.
static func _mushrooms(ci: CanvasItem, c: Vector2, s: float, k: float, seed: int, glow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var chair := dpal({"clair": up(Art.etc("humus", "chair"), 0.3), "ombre": up(Art.etc("humus", "chair_ombre"), 0.3), "reflet": Art.etc("humus", "chair")}, k)
	var violet := dpal({"clair": up(Art.etc("humus", "chapeau"), 0.25), "ombre": up(Art.etc("humus", "chapeau_ombre"), 0.25), "reflet": Art.etc("humus", "chapeau").lightened(0.4)}, k)
	var lum := Art.etc("humus", "champi_lueur")
	O.cast_shadow(ci, c + Vector2(0, 12) * s, 110.0 * s, 46.0 * s, 0.3)
	var caps := []
	for i in rng.randi_range(3, 6):
		caps.append([c + Vector2(rng.randf_range(-42, 42), rng.randf_range(-18, 18)) * s, rng.randf_range(10.0, 26.0) * s, rng.randf_range(12.0, 36.0) * s, rng.randf() < 0.55])
	caps.sort_custom(func(x, y): return x[0].y < y[0].y)
	for cp in caps:
		var base: Vector2 = cp[0]
		var w: float = cp[1]
		var h: float = cp[2]
		var top := base + Vector2(0, -h)
		O.part(ci, PackedVector2Array([base + Vector2(-w * 0.2, 0), top + Vector2(-w * 0.15, 0), top + Vector2(w * 0.15, 0), base + Vector2(w * 0.2, 0)]), chair, 1.4, 1.0, 0.4)
		var dome := PackedVector2Array()
		for j in 13:
			var u := PI + PI * j / 12.0
			dome.append(top + Vector2(cos(u) * w, sin(u) * w * 0.6))
		for j in 7:
			var u := PI * j / 6.0
			dome.append(top + Vector2(cos(u) * w, sin(u) * w * 0.22))
		O.part(ci, dome, violet if cp[3] else chair, 1.6, 1.0, 0.7)
		if glow:
			ci.draw_circle(top + Vector2(0, w * 0.1), w * 0.45, Color(lum, 0.25 * (1.0 - k)))
			ci.draw_circle(top + Vector2(w * 0.2, -w * 0.35), 1.8 * s, Color(lum, 0.7 * (1.0 - k)))


## Est : les galeries. L'argile rouge affleure dans la cendre, des bouches de terriers, les anneaux d'un
## Rhizome à moitié enfoui, les plumes grises du Harfang terré.
static func _galeries(ar: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4420
	for i in 22:
		var c := _place(rng, ar, GALERIES, 50.0, 40.0, 1200.0, 60.0)
		if c == Vector2.INF:
			continue
		var k := kp(c)
		var rx := rng.randf_range(70.0, 190.0)
		var pts := O.blob(c, rx, rx * rng.randf_range(0.4, 0.6), i * 3.1, 0.25, 28, rng.randf_range(-0.5, 0.5))
		var col := Color(dim(up(D.c(2, "argile"), 0.55), k), 0.42)
		var edge := Color(dim(up(D.c(2, "argile_ombre"), 0.5), k), 0.5)
		_add(_box(pts, 4.0), func(ci):
			O.poly(ci, Transform2D(0.0, Vector2(0, 5)) * pts, edge)
			O.poly(ci, pts, col))
	# Bouches de terriers : un bourrelet d'argile, un cœur noir ; des grumeaux devant.
	for i in 9:
		var c := _place(rng, ar, GALERIES, 45.0, 90.0, 1000.0, 50.0)
		if c == Vector2.INF:
			continue
		var k := kp(c)
		var rx := rng.randf_range(22.0, 40.0) * (1.0 - 0.2 * k)
		var lum := 1.0 - 0.5 * k
		_add(Rect2(c - Vector2(rx, rx) * 2.0, Vector2(rx, rx) * 4.0), func(ci):
			O.cast_shadow(ci, c + Vector2(0, rx * 0.4), rx * 3.0, 10.0, 0.3)
			_hole(ci, c, rx, rx * 0.55, lum))
	# Un Rhizome mort, à moitié dans la terre : ses anneaux sortent par trois endroits.
	var body := _place(rng, ar, GALERIES - 10.0, 10.0, 260.0, 420.0, 160.0)
	if body != Vector2.INF:
		var k := kp(body)
		var pal := dpal({"clair": up(D.c(2, "ronce"), 0.5), "ombre": up(D.c(2, "ronce_ombre"), 0.5), "reflet": up(D.c(2, "ronce_reflet"), 0.6)}, k + 0.15)
		var thorn := dim(up(D.c(2, "cendre"), 0.5), k)
		for part in 3:
			var a0 := body + Vector2(-150.0 + part * 130.0, 26.0 * sin(part * 2.1))
			var pts := PackedVector2Array()
			for j in 5:
				pts.append(a0 + Vector2(j * 15.0, -sin(j / 4.0 * PI) * 34.0))
			var r0 := 17.0 - part * 2.5
			var dirt := Color(dim(up(D.c(2, "argile_ombre"), 0.5), k), 0.8)
			_add(_box(pts, 50.0), func(ci):
				O.poly(ci, O.blob(pts[0] + Vector2(0, 4), r0 * 1.4, r0 * 0.6, part, 0.2, 14), dirt)
				O.poly(ci, O.blob(pts[pts.size() - 1] + Vector2(0, 4), r0 * 1.4, r0 * 0.6, part + 3, 0.2, 14), dirt)
				D.coil(ci, Transform2D.IDENTITY, pts, r0, r0 * 0.85, pal, thorn, part))
	# Plumes du Harfang terré, grises, couchées dans la cendre.
	var plume := {"clair": up(D.c(2, "plume"), 0.3), "ombre": up(D.c(2, "plume_ombre"), 0.3), "reflet": D.c(2, "plume_reflet")}
	for i in 14:
		var c := _place(rng, ar, GALERIES + 20.0, 45.0, 60.0, 900.0, 30.0)
		if c == Vector2.INF:
			continue
		var k := kp(c)
		var pal := dpal(plume, k)
		var a := rng.randf_range(-PI, PI)
		var l := rng.randf_range(26.0, 48.0)
		_add(Rect2(c - Vector2(l, l), Vector2(l, l) * 2.0), func(ci): _feather(ci, c, a, l, pal))


static func _hole(ci: CanvasItem, p: Vector2, rx: float, ry: float, lum: float) -> void:
	var clay := {"clair": up(D.c(2, "argile"), 0.5).darkened(0.3 * (1.0 - lum)), "ombre": up(D.c(2, "argile_ombre"), 0.5), "reflet": up(D.c(2, "argile_reflet"), 0.6)}
	Ink.part(ci, Transform2D.IDENTITY, Ink.lumpy(p, rx * 1.35, ry * 1.35, 20, 0.12, 7.0, p.x), clay, 1.4)
	Ink.flat(ci, Transform2D.IDENTITY, Ink.lumpy(p + Vector2(0, -ry * 0.1), rx, ry, 18, 0.1, 5.0, p.y), fc("terre").darkened(0.5))
	for i in 4:
		var q := p + Vector2((i - 1.5) * rx * 0.6, ry * 1.6 + (i % 2) * 5.0)
		O.pebble(ci, q, 3.0 + (i % 3), clay, p.x + i)


## Une plume couchée : rachis, barbes de part et d'autre, deux tons.
static func _feather(ci: CanvasItem, c: Vector2, a: float, l: float, pal: Dictionary) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var pts := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		var w := l * 0.24 * sin(PI * minf(1.0, u * 1.1))
		pts.append(c - d * l * 0.5 + d * l * u + n * w)
	for i in 13:
		var u := 1.0 - i / 12.0
		var w := l * 0.18 * sin(PI * minf(1.0, u * 1.1))
		pts.append(c - d * l * 0.5 + d * l * u - n * w)
	O.cast_shadow(ci, c + Vector2(0, 3), l * 0.9, 3.0, 0.22)
	O.part(ci, pts, pal, 1.0, 1.0, 0.4)
	ci.draw_line(c - d * l * 0.62, c + d * l * 0.5, pal["reflet"].darkened(0.2), 1.2, true)
	for i in 5:
		var q := c - d * l * 0.3 + d * l * 0.15 * i
		ci.draw_line(q, q + (n * 0.8 + d * 0.5) * l * 0.16, Color(pal["ombre"], 0.8), 1.0, true)


# --- Couche 3 : la Flétrissure ---

## Les veines noires de la Flétrissure : elles sortent de l'arène, se ramifient, fendues de braise par
## endroits (points chauds animés en direct).
static func _veins(ar: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4430
	var black := Art.bc("ronge").darkened(0.35)
	var ember := Art.bc("braise")
	var hot := Art.bc("braise_coeur")
	for i in 20:
		var a := TAU * i / 20.0 + rng.randf_range(-0.1, 0.1)
		# Pas vers le puits : le couloir et la lumière restent propres.
		if absf(angle_difference(a, PI * 0.5)) < 0.55:
			continue
		var pts := PackedVector2Array([Paint.wall_pt(ar, a, 1.0, -6.0)])
		var dir := Vector2.from_angle(a)
		var len := rng.randf_range(600.0, 1300.0)
		var step := 34.0
		var n := int(len / step)
		for j in n:
			dir = dir.rotated(rng.randf_range(-0.38, 0.38)).lerp(Vector2.from_angle(a), 0.25).normalized()
			pts.append(pts[pts.size() - 1] + dir * step * rng.randf_range(0.8, 1.2))
		var w := rng.randf_range(9.0, 15.0)
		_vein(pts, w, black, ember, hot, rng)
		for b in rng.randi_range(2, 4):
			var k := rng.randi_range(2, n - 3)
			var bd := (pts[k + 1] - pts[k]).normalized().rotated(rng.randf_range(0.5, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0))
			var bp := PackedVector2Array([pts[k]])
			for j in rng.randi_range(4, 9):
				bd = bd.rotated(rng.randf_range(-0.45, 0.45))
				bp.append(bp[bp.size() - 1] + bd * rng.randf_range(20.0, 34.0))
			_vein(bp, w * 0.55, black, ember, hot, rng)


static func _vein(pts: PackedVector2Array, w: float, black: Color, ember: Color, hot: Color, rng: RandomNumberGenerator) -> void:
	var halo := Color(black, 0.35)
	var core := Color(black, 0.95)
	var line := Color(ember, 0.6)
	var i0 := rng.randi_range(0, maxi(0, pts.size() / 3))
	var i1 := mini(pts.size(), i0 + rng.randi_range(3, maxi(4, pts.size() / 2)))
	var fire := pts.slice(i0, i1)
	_add(_box(pts, w * 2.0), func(ci):
		O.brush(ci, pts, w * 2.2, halo, 0.2, 1.0)
		O.brush(ci, pts, w, core, 0.1, 1.0)
		if fire.size() >= 2:
			O.brush(ci, fire, w * 0.32, line, 1.0, 1.0)
			ci.draw_polyline(fire, Color(hot, 0.35), 1.0, true))
	if fire.size() >= 2 and w > 6.0:
		var q: Vector2 = fire[fire.size() / 2]
		if dist(q) > 20.0:
			_glows.append(q)
		# La braise remonte la veine vers l'arène (le pivot boit).
		var back := fire.duplicate()
		back.reverse()
		_pulses.append([back, Art.bc("braise_coeur"), rng.randf_range(0.12, 0.22), rng.randf(), w * 0.5])


## Les racines latérales de la Racine : elles partent de la lèvre de l'arène et filent loin dans la cendre,
## calcinées, fendues de braise ; certaines sortent de terre en arche.
static func _roots(ar: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4440
	var bark := D.pal(4, "bois")
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0 + rng.randf_range(-0.12, 0.12)
		if absf(angle_difference(a, PI * 0.5)) < 0.6:
			continue
		var bend := rng.randf_range(-0.25, 0.25) * (1.0 if i % 2 else -1.0)
		var pts := PackedVector2Array()
		var n := 10
		var far := PORTEE * rng.randf_range(0.75, 1.0)
		for j in n + 1:
			var u := float(j) / n
			var d := lerpf(-6.0, far, u)
			pts.append(Paint.wall_pt(ar, a + bend * u * u + 0.04 * sin(u * 9.0 + i), 1.0, d))
		var pal := dpal(bark, 0.15)
		var w := rng.randf_range(36.0, 64.0)
		var arch := i % 4 == 1
		var lift := rng.randi_range(4, 7)
		# Une fente de braise courte sur une racine sur deux, près de l'arène.
		var c0 := rng.randi_range(1, 3)
		var cracks := pts.slice(c0, c0 + 2) if i % 2 == 0 else PackedVector2Array()
		var cw := w * 0.045
		_add(_box(pts, w + 30.0), func(ci):
			Finale._big_root(ci, pts, w, pal, lift if arch else -1)
			if cracks.size() >= 2:
				D.crack(ci, Transform2D.IDENTITY, Transform2D(0.0, Vector2(-w * 0.1, -w * 0.12)) * cracks, cw, 0.25))
		if cracks.size() >= 2:
			_glows.append(cracks[0].lerp(cracks[1], 0.5) + Vector2(-w * 0.1, -w * 0.12))
		# Une lueur de braise suit la racine jusqu'à l'arène, lentement (la Racine respire).
		var lit := Transform2D(0.0, Vector2(-w * 0.16, -w * 0.2)) * pts
		lit.reverse()
		_pulses.append([lit, Art.bc("braise"), rng.randf_range(0.05, 0.08), rng.randf(), w * 0.18])
		for b in rng.randi_range(2, 3):
			var kk := rng.randi_range(2, n - 3)
			var dir := (pts[kk + 1] - pts[kk]).normalized().rotated(rng.randf_range(0.6, 1.1) * (1.0 if b % 2 else -1.0))
			var bp := PackedVector2Array([pts[kk]])
			for j in 5:
				dir = dir.rotated(rng.randf_range(-0.25, 0.25))
				bp.append(bp[bp.size() - 1] + dir * rng.randf_range(45.0, 80.0))
			var bw := w * rng.randf_range(0.3, 0.45)
			var bpal := dpal(bark, 0.3)
			_add(_box(bp, bw + 10.0), func(ci): Finale._big_root(ci, bp, bw, bpal, -1))


## Les racines de la graine, venues de la surface par le puits : pâles, fines, elles descendent vers sa lèvre
## (on les a suivies pendant toute la descente : elles courent dans la terre des trois étages).
static func _seed_roots(wl: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4450
	var pal := {"clair": up(Art.etc("humus", "racine_reflet"), 0.25), "ombre": up(Art.etc("humus", "racine"), 0.25), "reflet": Art.etc("humus", "racine_reflet").lightened(0.2)}
	for i in 7:
		var a := deg_to_rad(-5.0 + i * 32.0 + rng.randf_range(-8.0, 8.0))
		var pts := PackedVector2Array()
		var far := rng.randf_range(600.0, 1100.0)
		var bend := rng.randf_range(0.25, 0.5) * (1.0 if i % 2 else -1.0)
		var ph := rng.randf() * TAU
		for j in 13:
			var u := float(j) / 12.0
			pts.append(Paint.wall_pt(wl, a + bend * u * u + 0.07 * sin(u * 11.0 + ph) * u, 1.0, lerpf(-4.0, far, u)))
		var w := rng.randf_range(9.0, 16.0)
		var p := dpal(pal, 0.2)
		_add(_box(pts, w + 20.0), func(ci): Finale._big_root(ci, pts, w, p, -1))
		# Radicelles.
		for b in 3:
			var kk := rng.randi_range(3, 10)
			var dir := (pts[kk + 1] - pts[kk]).normalized().rotated(rng.randf_range(0.5, 1.0) * (1.0 if b % 2 else -1.0))
			var bp := PackedVector2Array([pts[kk]])
			for j in 4:
				dir = dir.rotated(rng.randf_range(-0.4, 0.4))
				bp.append(bp[bp.size() - 1] + dir * rng.randf_range(20.0, 40.0))
			var bc := Color(p["ombre"], 0.9)
			_add(_box(bp, 8.0), func(ci): O.brush(ci, bp, w * 0.3, bc, 0.2, 1.0))


## Nord : la couronne du pivot. Trois racines énormes plongent dans l'arène par sa paroi ; l'éboulis de la
## terre qu'il a fendue en descendant.
static func _crown(ar: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4460
	var bark := D.pal(4, "bois")
	for i in 3:
		var a := COURONNE + (i - 1) * 24.0 + rng.randf_range(-4.0, 4.0)
		var pts := PackedVector2Array()
		for j in 9:
			var u := float(j) / 8.0
			pts.append(atd(ar, a + (i - 1) * 16.0 * u * u, lerpf(-10.0, PORTEE * 0.9, u)))
		var w := 96.0 - absf(i - 1) * 22.0
		var pal := dpal(bark, 0.05)
		var cracks := pts.slice(1, 4)
		_add(_box(pts, w + 40.0), func(ci):
			Finale._big_root(ci, pts, w, pal, -1)
			D.crack(ci, Transform2D.IDENTITY, Transform2D(0.0, Vector2(-w * 0.12, -w * 0.15)) * cracks, w * 0.04, 0.4))
		_glows.append(pts[2] + Vector2(-w * 0.12, -w * 0.15))
		for d in 3:
			_dust.append([atd(ar, a + (d - 1) * 5.0, 6.0), rng.randf()])
	# La terre s'égrène aussi ailleurs sur la lèvre du nord (là où la paroi se voit).
	for d in 9:
		_dust.append([atd(ar, -165.0 + d * 18.0 + rng.randf_range(-5.0, 5.0), 4.0), rng.randf()])
	for i in 7:
		var c := _place(rng, ar, COURONNE, 40.0, 70.0, 520.0, 90.0)
		if c == Vector2.INF:
			continue
		var k := kp(c)
		var s := rng.randf_range(0.8, 1.5)
		var col := fc("roche")
		var seed := 4460 + i * 7
		_add(Rect2(c - Vector2(110, 70) * s, Vector2(220, 120) * s), func(ci): Finale._rubble(ci, c, s, col, k, seed))


## Reliques plus grandes : le squelette d'un ancien gardien que la Racine a bu, au nord-ouest ; des
## grappes de verre de la Nymphe (étage I) ; des fossiles de Flétris pris dans la cendre.
static func _relics(ar: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4465
	var c := _place(rng, ar, -138.0, 10.0, 380.0, 640.0, 260.0)
	if c != Vector2.INF:
		var k := kp(c) + 0.1
		_add(Rect2(c - Vector2(420, 330), Vector2(840, 620)), func(ci): Finale._skeleton(ci, c, k))
		_glows.append(c + Vector2(-40, -60))
	for i in 5:
		var q := _place(rng, ar, HUMUS - 20.0, 30.0, 160.0, 900.0, 60.0)
		if q == Vector2.INF:
			continue
		var kk := kp(q) + 0.15
		var s := rng.randf_range(0.6, 0.95)
		var seed := 4465 + i * 11
		_add(Rect2(q - Vector2(90, 120) * s, Vector2(180, 160) * s), func(ci): Finale._crystals(ci, q, s, kk, seed))
		_caps.append([q + Vector2(0, -30) * s, 46.0 * s, rng.randf() * TAU])
	# Fossiles de Flétris : un crâne à cornes, des côtes, imprimés en creux dans les dalles de cendre.
	var bone := Art.bc("os")
	for i in 10:
		var q := _place(rng, ar, rng.randf_range(-180.0, 180.0), 0.0, 120.0, 1100.0, 50.0)
		if q == Vector2.INF:
			continue
		var kk := kp(q)
		var col := dim(bone, kk + 0.45)
		var slab := dim(fc("croute"), kk)
		var a := rng.randf_range(-0.6, 0.6)
		var seed := float(i)
		_add(Rect2(q - Vector2(70, 50), Vector2(140, 100)), func(ci): _fossil(ci, q, a, col, slab, seed))


static func _fossil(ci: CanvasItem, c: Vector2, a: float, bone: Color, slab: Color, seed: float) -> void:
	var top := O.blob(c, 58.0, 30.0, seed, 0.15, 12, a)
	O.poly(ci, Transform2D(0.0, Vector2(0, 6)) * top, slab.darkened(0.5))
	O.poly(ci, top, slab)
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	# Échine, côtes en arceaux, crâne à deux cornes.
	ci.draw_line(c - d * 40.0, c + d * 22.0, Color(bone, 0.7), 2.0, true)
	for j in 5:
		var q := c - d * (30.0 - j * 11.0)
		for side: float in [-1.0, 1.0]:
			var pts := O.curve(q, q + n * side * 12.0 + d * 3.0, q + n * side * 16.0 - d * 6.0, 5)
			ci.draw_polyline(pts, Color(bone, 0.55), 1.4, true)
	var head := c + d * 30.0
	O.poly(ci, O.blob(head, 9.0, 7.0, seed + 1.0, 0.1, 10, a), Color(bone, 0.65))
	ci.draw_circle(head + n * 3.0 + d * 2.0, 1.8, Color(0, 0, 0, 0.7))
	ci.draw_circle(head - n * 3.0 + d * 2.0, 1.8, Color(0, 0, 0, 0.7))
	for side: float in [-1.0, 1.0]:
		ci.draw_polyline(O.curve(head + n * side * 6.0, head + n * side * 14.0 - d * 2.0, head + n * side * 12.0 - d * 12.0, 5), Color(bone, 0.6), 1.6, true)


# --- Ce qui bouge (en direct, seulement dans la vue) ---

## Ce qui vit dans les abords, dessiné à chaque image par etage_decor.gd › Glow : braise qui remonte les
## veines et les racines vers l'arène, éclats bleus sur les fils du mycélium, champignons et verre qui
## luisent, gouttes qui tombent du plafond dans les flaques, terre qui s'égrène de la lèvre du nord, cendre
## en suspension. reduce : effets réduits (Settings.reduce_effects) : la moitié, sans cendre.
static func draw_live(ci: CanvasItem, embers: Array, t: float, view: Rect2, reduce := false) -> void:
	_bp.clear()
	_bc.clear()
	_bi.clear()
	_embers(embers, t, view)
	var step := 2 if reduce else 1
	var near := view.grow(40.0)
	# Lumières qui courent.
	for i in range(0, _pulses.size(), step):
		var pl: Array = _pulses[i]
		var pts: PackedVector2Array = pl[0]
		var u := fposmod(t * float(pl[2]) + float(pl[3]), 1.0)
		var q := _along(pts, u)
		if not near.has_point(q):
			continue
		var col: Color = pl[1]
		var sz: float = pl[4]
		var fade := sin(PI * u)
		_dot(q, sz * 2.2, Color(col, 0.18 * fade))
		_dot(q, maxf(1.0, sz * 0.6), Color(col.lightened(0.5), 0.8 * fade), 6)
	# Champignons et verre qui luisent.
	for cp in _caps:
		var p: Vector2 = cp[0]
		if not near.has_point(p):
			continue
		var r: float = cp[1]
		var beat := 0.5 + 0.5 * sin(t * 1.1 + float(cp[2]))
		var lum := Art.etc("humus", "champi_lueur")
		var rr := r * 0.8 * (0.9 + 0.15 * beat)
		_dot(p, rr, Color(lum, 0.04 + 0.05 * beat), 12, 0.6)
		# Une spore qui monte.
		var f := fposmod(t * 0.2 + float(cp[2]), 1.0)
		_dot(p + Vector2(8.0 * sin(t + float(cp[2])), -f * r * 1.6), 1.4, Color(lum, 0.6 * sin(PI * f)), 4)
	# Gouttes dans les flaques : la goutte tombe, puis deux ronds s'élargissent.
	var drop := fc("eau_reflet")
	for pl in _pools:
		var c: Vector2 = pl[0]
		if not near.has_point(c):
			continue
		var per: float = pl[3]
		var u := fposmod(t / per + float(pl[4]), 1.0)
		var fall := 0.12
		if u < fall:
			var h := (1.0 - u / fall) * 150.0
			_dot(c - Vector2(0, h + 3.5), 1.6, Color(drop, 0.6), 4, 2.5)
		else:
			var v := (u - fall) / (1.0 - fall)
			for j in 2:
				var w := clampf(v * 1.4 - j * 0.25, 0.0, 1.0)
				if w <= 0.0 or w >= 1.0:
					continue
				var rx: float = pl[1] * 0.55 * w
				var pts := Art.ellipse(c, rx, rx * float(pl[2]) / float(pl[1]), 28)
				pts.append(pts[0])
				ci.draw_polyline(pts, Color(drop, 0.35 * (1.0 - w)), 1.2, true)
	# La terre qui s'égrène de la lèvre du nord, le long de la paroi.
	var grain := fc("croute").lightened(0.25)
	for d in _dust:
		var p: Vector2 = d[0]
		if not near.has_point(p):
			continue
		for j in 3:
			var f := fposmod(t * 0.45 + float(d[1]) + j * 0.33, 1.0)
			_dot(p + Vector2(3.0 * sin(j * 2.1 + float(d[1]) * 9.0), f * f * 120.0), 1.3, Color(grain, 0.75 * (1.0 - f)), 4)
	if reduce:
		_flush(ci)
		return
	# Cendre en suspension, sur toute la vue : elle descend du plafond en dérivant.
	var ash := D.c(4, "cendre")
	var span := view.size + Vector2(200, 200)
	for i in 32:
		var seed := float(i) * 12.9898
		var base := Vector2(fposmod(sin(seed) * 43758.5, 1.0), fposmod(sin(seed * 1.7) * 24634.6, 1.0)) * span
		var drift := Vector2(sin(t * 0.3 + i) * 30.0, t * (10.0 + (i % 7) * 3.0))
		var q := base + drift
		var p := view.position - Vector2(100, 100) + Vector2(fposmod(q.x, span.x), fposmod(q.y, span.y))
		var a := 0.18 + 0.12 * sin(t * 1.3 + i)
		_dot(p, 0.9 + (i % 3) * 0.45, Color(ash, a), 4)
	_flush(ci)


## Tout ce qui bouge part en un seul appel de dessin (le rendu logiciel paie chaque appel) : des disques en
## éventail (ry : aplatissement), puis _flush.
static var _bp := PackedVector2Array()
static var _bc := PackedColorArray()
static var _bi := PackedInt32Array()


static func _dot(p: Vector2, r: float, col: Color, seg := 8, ry := 1.0) -> void:
	if col.a <= 0.003 or r <= 0.0:
		return
	var o := _bp.size()
	_bp.append(p)
	_bc.append(col)
	for j in seg:
		var a := TAU * j / seg
		_bp.append(p + Vector2(cos(a) * r, sin(a) * r * ry))
		_bc.append(col)
		_bi.append(o)
		_bi.append(o + 1 + j)
		_bi.append(o + 1 + (j + 1) % seg)


static func _flush(ci: CanvasItem) -> void:
	if _bi.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _bi, _bp, _bc)


## Point à la fraction u (0 → 1) d'une ligne brisée.
static func _along(pts: PackedVector2Array, u: float) -> Vector2:
	if pts.size() < 2:
		return pts[0]
	var f := u * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)


# --- Couche 4 : la nappe, autour du puits ---

## Sud : la nappe a suinté jusqu'au fond. Flaques d'eau de cendre aux reflets de braise, pierres mouillées,
## algues couchées, mousse grise ; un éclat du Socle, son œil fermé.
static func _nappe(ar: Dictionary, wl: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4470
	var rock := {"clair": fc("roche"), "ombre": fc("roche").darkened(0.45), "reflet": fc("roche_clair")}
	var pools := []
	for i in 26:
		var c := _place(rng, wl, 90.0 + rng.randf_range(-1.0, 1.0) * 115.0, 0.0, 40.0, 900.0, 60.0)
		if c == Vector2.INF or pools.any(func(q): return q.distance_to(c) < 260.0):
			continue
		pools.append(c)
		var k := kp(c)
		var rx := rng.randf_range(60.0, 150.0) * (1.0 - 0.3 * k)
		var ry := rx * rng.randf_range(0.35, 0.5)
		var seed := float(i) * 2.7
		var stones := []
		for j in rng.randi_range(1, 3):
			var ang := rng.randf() * TAU
			stones.append([c + Vector2(cos(ang) * rx, sin(ang) * ry) * rng.randf_range(0.95, 1.2), rng.randf_range(7.0, 16.0), rng.randf() * 3.0])
		_add(Rect2(c - Vector2(rx, ry) * 1.6, Vector2(rx, ry) * 3.2), func(ci): _pool(ci, c, rx, ry, k, seed, stones, rock))
		_pools.append([c + Vector2(rng.randf_range(-0.3, 0.3) * rx, rng.randf_range(-0.2, 0.2) * ry), rx, ry, rng.randf_range(2.5, 5.5), rng.randf()])
	# Algues couchées et mousse sur la terre mouillée.
	for i in 30:
		var c := _place(rng, wl, 90.0 + rng.randf_range(-1.0, 1.0) * 120.0, 0.0, 30.0, 950.0, 20.0)
		if c == Vector2.INF:
			continue
		var k := kp(c)
		var col := dim(fc("algue").lightened(0.15), k)
		var moss := Color(dim(fc("mousse"), k), 0.7)
		# Couchées par l'eau qui s'est retirée vers le puits.
		var wpos: Vector2 = wl["pos"]
		var a := (wpos - c).angle() + rng.randf_range(-0.35, 0.35)
		var l := rng.randf_range(30.0, 64.0)
		var seed := float(i)
		_add(Rect2(c - Vector2(l, l) * 1.2, Vector2(l, l) * 2.4), func(ci):
			O.poly(ci, O.blob(c + Vector2.from_angle(a) * l * 0.4, l * 0.7, l * 0.22, seed, 0.3, 14, a), moss)
			var r := RandomNumberGenerator.new()
			r.seed = int(seed) + 77
			for j in 7:
				var p0 := c + Vector2.from_angle(a + PI * 0.5) * r.randf_range(-10.0, 10.0)
				var ll := l * r.randf_range(0.6, 1.0)
				var d := Vector2.from_angle(a + r.randf_range(-0.12, 0.12))
				var pts := O.curve(p0, p0 + d * ll * 0.5 + d.orthogonal() * r.randf_range(-6.0, 6.0), p0 + d * ll, 6)
				O.brush(ci, pts, 1.8, col, 0.4, 1.0))
	# L'éclat du Socle : un bloc de roche-mère, une moitié de visage, l'œil fermé.
	var c := _place(rng, wl, 150.0, 8.0, 160.0, 320.0, 110.0)
	if c != Vector2.INF:
		var k := kp(c)
		var pal := dpal({"clair": up(D.c(3, "roche"), 0.45), "ombre": up(D.c(3, "roche_ombre"), 0.45), "reflet": up(D.c(3, "roche_reflet"), 0.5)}, k)
		_add(Rect2(c - Vector2(140, 120), Vector2(280, 210)), func(ci): _socle_shard(ci, c, pal))


## Une flaque d'eau de cendre : bord de vase, eau sombre, reflet de braise, pierres posées autour.
static func _pool(ci: CanvasItem, c: Vector2, rx: float, ry: float, k: float, seed: float, stones: Array, rock: Dictionary) -> void:
	O.poly(ci, O.blob(c + Vector2(0, 3), rx * 1.18, ry * 1.25, seed, 0.16, 32), Color(dim(fc("vase"), k), 0.95))
	O.poly(ci, O.blob(c, rx, ry, seed, 0.14, 32), dim(fc("eau_fond").lerp(fc("eau"), 0.45), k))
	O.poly(ci, O.blob(c + Vector2(-rx * 0.05, -ry * 0.12), rx * 0.86, ry * 0.7, seed + 1.0, 0.12, 28), Color(dim(fc("eau"), k), 0.55))
	# Le ciel de l'eau : la lumière du puits (pâle) d'un côté, la braise de l'autre ; deux traits de reflet.
	O.poly(ci, O.blob(c + Vector2(-rx * 0.35, -ry * 0.3), rx * 0.4, ry * 0.25, seed + 2.0, 0.2, 18), Color(fc("lueur"), 0.10 * (1.0 - k)))
	O.poly(ci, O.blob(c + Vector2(rx * 0.4, ry * 0.1), rx * 0.3, ry * 0.2, seed + 3.0, 0.2, 18), Color(Art.bc("braise"), 0.12 * (1.0 - k)))
	var hi := Color(fc("eau_reflet"), 0.55 * (1.0 - k))
	ci.draw_line(c + Vector2(-rx * 0.55, -ry * 0.35), c + Vector2(-rx * 0.05, -ry * 0.48), hi, 2.0, true)
	ci.draw_line(c + Vector2(rx * 0.1, -ry * 0.18), c + Vector2(rx * 0.4, -ry * 0.24), Color(hi, hi.a * 0.6), 1.4, true)
	var outline := O.blob(c, rx, ry, seed, 0.14, 32)
	outline.append(outline[0])
	ci.draw_polyline(outline, Color(fc("trait"), 0.5), 1.0, true)
	var pal := dpal(rock, k)
	for st in stones:
		O.pebble(ci, st[0], st[1], pal, st[2])


static func _socle_shard(ci: CanvasItem, c: Vector2, pal: Dictionary) -> void:
	O.cast_shadow(ci, c + Vector2(0, 40), 230.0, 60.0, 0.35)
	var pts := PackedVector2Array([c + Vector2(-110, 30), c + Vector2(-96, -40), c + Vector2(-40, -78), c + Vector2(30, -70), c + Vector2(86, -30), c + Vector2(104, 34), c + Vector2(20, 54), c + Vector2(-60, 50)])
	var face := PackedVector2Array()
	for p in pts:
		face.append(p + Vector2(0, 18))
	O.poly(ci, face, pal["ombre"].darkened(0.3))
	O.part(ci, pts, pal, 1.8, 1.0, 0.5)
	# L'arcade et l'œil fermé, une fente de braise éteinte dessous ; des fissures.
	var brow := O.curve(c + Vector2(-58, -18), c + Vector2(-10, -44), c + Vector2(40, -20), 10)
	O.brush(ci, brow, 7.0, pal["ombre"].darkened(0.25), 0.3, 0.3)
	var lid := O.curve(c + Vector2(-44, -6), c + Vector2(-8, 6), c + Vector2(28, -6), 10)
	O.brush(ci, lid, 3.2, Ink.encre(), 0.2, 0.2)
	O.brush(ci, Transform2D(0.0, Vector2(0, 3)) * lid, 1.4, Color(Art.bc("braise"), 0.35), 0.4, 0.4)
	for f in [[Vector2(52, -36), Vector2(70, 10), Vector2(62, 40)], [Vector2(-80, -10), Vector2(-70, 24)], [Vector2(-20, 20), Vector2(4, 44)]]:
		var q := PackedVector2Array()
		for v in f:
			q.append(c + v)
		O.brush(ci, q, 2.0, Color(Ink.encre(), 0.8), 0.0, 1.0)


# --- Couche 5 : le menu ---

## Cendre, galets, os, touffes sèches, un peu partout ; plus près des lèvres, plus serré.
static func _scatter(ar: Dictionary, wl: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4480
	var stone := {"clair": fc("roche"), "ombre": fc("roche").darkened(0.45), "reflet": fc("roche_clair")}
	var bone := Art.bc("os")
	var t1 := fc("mousse")
	var t2 := fc("racine_clair")
	for i in 260:
		var rm: Dictionary = ar if i % 3 else wl
		var c := _place(rng, rm, rng.randf_range(-180.0, 180.0), 0.0, 10.0, 1250.0 * pow(rng.randf(), 0.8), 6.0)
		if c == Vector2.INF:
			continue
		var k := kp(c)
		var roll := rng.randf()
		if roll < 0.5:
			var r := rng.randf_range(2.5, 7.5)
			var pal := dpal(stone, k + 0.1)
			var seed := float(i)
			_add(Rect2(c - Vector2.ONE * (r * 2.0), Vector2.ONE * (r * 4.0)), func(ci): O.pebble(ci, c, r, pal, seed))
		elif roll < 0.72:
			var h := rng.randf_range(8.0, 15.0)
			var c1 := dim(t1, k)
			var c2 := dim(t2, k)
			var seed := i
			_add(Rect2(c - Vector2(h, h * 1.5), Vector2(h * 2.0, h * 2.0)), func(ci): O.tuft(ci, c, h, c1, c2, seed, true))
		elif roll < 0.84:
			var a := rng.randf() * TAU
			var l := rng.randf_range(14.0, 30.0)
			var col := dim(bone, k + 0.4)
			_add(Rect2(c - Vector2.ONE * (l + 6), Vector2.ONE * (l * 2 + 12)), func(ci): Finale._bone(ci, c, a, l, col))
		else:
			# Une pincée de cendre : des flocons pâles.
			var col := Color(dim(D.c(4, "cendre"), k), 0.35)
			var seed := i
			_add(Rect2(c - Vector2(30, 20), Vector2(60, 40)), func(ci):
				var r := RandomNumberGenerator.new()
				r.seed = seed
				for j in 7:
					ci.draw_circle(c + Vector2(r.randf_range(-24, 24), r.randf_range(-12, 12)), r.randf_range(1.0, 2.4), col))
