## Loi de l'étage III « La nappe » (jalon 15, tâche T) : la marée, qui monte et descend sur la musique.
##
## L'eau monte pendant une phrase de 16 temps et redescend pendant la suivante (data/etages.json ›
## "3" › maree : temps_montee, palier, basse, haute, ralenti), calée sur l'horloge de la musique
## (music.gd › clock). À marée haute, il reste des îlots et des racines qui affleurent ; dans l'eau, tout
## le monde est ralenti (sans dégâts ni noyade) ; l'esquive garde sa vitesse et saute d'un îlot à l'autre.
##
## Le relief : une hauteur de 0 à 1 en tout point de l'étage (ground), le plus haut du lit de la nappe
## (un bruit doux, qui laisse des flaques à marée basse) et des formes posées sur la carte (îlots :
## disques dont la berge descend en pente douce ; racines : segments épais). L'eau est à la hauteur
## water_h() = basse → haute selon level() ; un point est sous l'eau quand son relief est plus bas.
##
## API (la loi s'applique à tout le monde : ennemis, épreuves, vraies formes) ; sans étage III monté,
## tout répond « pas d'eau » (comportement normal) :
##   Maree.level() -> float          0 (marée basse) → 1 (marée haute)
##   Maree.flooded(pos) -> bool      sous l'eau
##   Maree.depth(pos) -> float       hauteur d'eau au-dessus du relief (≤ 0 : à sec)
##   Maree.slow_at(pos) -> float     part de la vitesse gardée à cet endroit (1 au sec)
##   Maree.islands() -> Array        îlots et racines : {kind: "ilot", pos, r} | {kind: "racine", a, b, w}
##   Maree.ripple(pos, force)        une ride sur l'eau (coups, chutes, plongeons)
##   Maree.law()                     la loi montée (ou null) ; signaux law().rising / law().falling
##   Maree.hold(level) / release()   une vraie forme prend la main sur la marée (fixed), puis la rend
##   Maree.raise(id, pos, r, top)    relief posé par un boss (épaules du Socle), sans cuisson ; drop(id)
##   Maree.cycle() -> float          marées écoulées depuis le montage (temps / période ; basses aux entiers)
##   Maree.great_low() -> bool       la marée basse en cours (ou qui vient) est une « grande » (maree › grande)
##   Maree.under_layer() -> Node2D   couche du décor sous l'eau (dessins que l'eau recouvre)
##   Maree.keeps_clear(pos, r) -> bool  place prise par une cuvette des données (le décor l'évite)
##
## Grande marée basse (maree › grande : {toutes, basse}) : une marée sur « toutes » descend jusqu'à
## « basse » au lieu de la basse ordinaire ; la bascule se fait à marée haute (rien ne saute). Relief
## posé par les données : une trouvaille d'étage avec « creux » ({r, fond, ilot, haut}) creuse une
## cuvette (fond plat jusqu'à 60 % du rayon) et y cache un haut-fond (îlot bas, hors de islands()).
##
## Dessin : une seule passe (shaders/nappe_eau.gdshader) sur les salles et couloirs, qui lit le relief
## cuit une fois dans une petite texture (calculée dans un fil à part au montage de l'étage).
class_name Maree
extends Node2D

const EtageNappe = preload("res://scripts/etage_nappe.gd")
const MusicSynth = preload("res://scripts/music_synth.gd")
const WATER_SHADER = preload("res://shaders/nappe_eau.gdshader")

## L'eau commence à monter (début d'une phrase) / à descendre.
signal rising
signal falling

## Durée d'un temps de la musique du code (couches de 24 s, music_synth.gd).
const BEAT := MusicSynth.CHORD_TIME / 4.0
## Berge d'un îlot (px) : le relief y descend de 1 à 0 ; d'une racine : de RACINE_TOP à 0.
const BANK := 70.0
const ROOT_BANK := 26.0
const ILOT_TOP := 1.0
const RACINE_TOP := 0.9
## Lit de la nappe : hauteur de base, amplitude et échelle du bruit doux (trois octaves).
const FLOOR_BASE := 0.03
const FLOOR_AMP := 0.27
const FLOOR_SCALE := 230.0
const FLOOR_FINE := 0.14
const FLOOR_FINE_SCALE := 83.0
const FLOOR_GRAIN := 0.07
const FLOOR_GRAIN_SCALE := 37.0
## Saut le plus long entre deux îlots à marée haute (l'esquive porte à DASH_SPEED × DASH_TIME ≈ 150 px,
## moins le corps du héros) : la génération ne laisse pas de trou plus grand.
const HOP := 110.0
## Cases de la grille des formes (requêtes rapides).
const CELL := 220.0
## Texture du relief : px du monde par texel.
const TEXEL := 8.0
## Rides en même temps (uniformes du shader).
const RIPPLES := 10

## La loi montée (une seule à la fois : l'étage en cours).
static var _on: Maree = null

var map
## Réglages (etages.json › maree).
var cfg := {}
## Formes : {kind, pos, r, top} ou {kind: "racine", a, b, w, top} ; chambre d'origine dans « room ».
var shapes: Array = []
## Grille : Vector2i → indices de shapes dont la berge touche la case.
var _grid := {}
## Rectangle couvert par la texture du relief (monde).
var bounds := Rect2()
## Morceaux de sol marchable (polygones sans recouvrement) : la surface de l'eau.
var water_polys: Array = []

## Temps de la musique écoulés (déroulés), et marée en cours.
var beats := 0.0
var _last_clock := -1.0
var _level := 0.0
var _rising := true
## Tests et captures : marée imposée (0..1), -1 pour suivre la musique.
var fixed := -1.0
## Rendue par un boss, la marée rejoint celle de la musique en BLEND s (pas de saut).
const BLEND := 2.0
var _blend := 0.0
var _blend_from := 0.0
## Reliefs posés par les boss (raise / drop), id → forme d'îlot.
var extras := {}
## Relief des données (trouvailles à « creux ») : cuvettes, puis hauts-fonds cachés (cuits avec le reste).
var hollows: Array = []
var shoals: Array = []
## Grande marée basse : réglage (maree › grande) et part de la basse ordinaire déjà remplacée (0 → 1).
var great := {}
var _great := 0.0
const GREAT_BLEND := 1.5
## Rides : {pos, age, force}.
var ripples: Array = []
var _hero_ring := 0.0
var _drop_beat := -1

var _water: Node2D
var _mat: ShaderMaterial
var _decor
var _tex: ImageTexture
var _task := -1
var _bytes := PackedFloat32Array()
var _tex_size := Vector2i.ZERO


# --- API statique ---

static func law() -> Maree:
	return _on if _on != null and is_instance_valid(_on) else null


static func level() -> float:
	var m := law()
	return m._level if m != null else 0.0


static func depth(pos: Vector2) -> float:
	var m := law()
	if m == null or not m.covers(pos):
		return -1.0
	return m.water_h() - m.ground(pos)


static func flooded(pos: Vector2) -> bool:
	return depth(pos) > 0.0


static func slow_at(pos: Vector2) -> float:
	var m := law()
	if m == null:
		return 1.0
	var d := depth(pos)
	if d <= 0.0:
		return 1.0
	return lerpf(1.0, float(m.cfg.get("ralenti", 0.55)), smoothstep(0.0, 0.12, d))


static func islands() -> Array:
	var m := law()
	if m == null:
		return []
	var out: Array = []
	for s in m.shapes:
		if s["kind"] == "ilot":
			out.append({"kind": "ilot", "pos": s["pos"], "r": dry_radius(s)})
		elif s["kind"] == "racine":
			out.append({"kind": "racine", "a": s["a"], "b": s["b"], "w": dry_radius(s)})
	return out


static func ripple(pos: Vector2, force := 1.0) -> void:
	var m := law()
	if m != null and m.covers(pos):
		m.add_ripple(pos, force)


## Une vraie forme tient la marée à « lv » (0 → 1) : la musique ne la mène plus jusqu'à release().
static func hold(lv: float) -> void:
	var m := law()
	if m != null:
		m.fixed = clampf(lv, 0.0, 1.0)


static func release() -> void:
	var m := law()
	if m != null and m.fixed >= 0.0:
		m.fixed = -1.0
		m._blend_from = m._level
		m._blend = 1.0


## Relief ajouté par un boss (îlot de rayon r, haut de « top ») : pris par ground(), flooded(),
## slow_at() ; la surface de l'eau ne le connaît pas (le boss le dessine par-dessus).
static func raise(id: String, pos: Vector2, r: float, top := 1.0) -> void:
	var m := law()
	if m != null:
		m.extras[id] = {"kind": "ilot", "pos": pos, "r": r, "top": top}


static func drop(id: String) -> void:
	var m := law()
	if m != null:
		m.extras.erase(id)


## Marées écoulées depuis le montage de l'étage : temps de musique / période (basses aux entiers).
static func cycle() -> float:
	var m := law()
	if m == null:
		return 0.0
	return m.beats / maxf(1.0, float(m.cfg.get("temps_montee", 16.0)) * 2.0)


## La marée basse la plus proche (en cours, ou à venir si l'eau monte encore) est une grande marée basse.
static func great_low() -> bool:
	var m := law()
	return m != null and m._is_great(cycle())


## Place réservée par le relief des données (une cuvette et sa berge) : le décor n'y pose rien.
static func keeps_clear(pos: Vector2, r := 0.0) -> bool:
	var m := law()
	if m == null:
		return false
	for h in m.hollows:
		if pos.distance_to(h["pos"]) < h["r"] * 1.12 + r + 12.0:
			return true
	return false


## Couche du décor sous l'eau : un nœud qu'on y ajoute est recouvert par l'eau à marée haute.
static func under_layer() -> Node2D:
	var m := law()
	return m._decor if m != null else null


# --- Montage ---

func _init(etage_map = null) -> void:
	map = etage_map


func _ready() -> void:
	z_index = 0
	cfg = Etages.value("maree", {}, map.built if map != null else 3)
	great = cfg.get("grande", {})
	_on = self
	if map != null:
		build_from(map.rooms, map.corridors, map.ORIGIN, map.extent)
		_data_relief(map.built)
	_decor = EtageNappe.new()
	_decor.law = self
	_decor.under = true
	add_child(_decor)
	_water = Node2D.new()
	_water.name = "eau"
	_mat = ShaderMaterial.new()
	_mat.shader = WATER_SHADER
	_water.material = _mat
	_water.draw.connect(_draw_water)
	add_child(_water)
	var over = EtageNappe.new()
	over.law = self
	over.under = false
	add_child(over)
	_set_colors()
	_bake_start()
	_step(0.0)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _on == self:
		_on = null


## Formes de la nappe pour une carte (rooms, corridors d'etage_map.gd), reproductibles.
func build_from(rooms: Array, corridors: Array, origin: Vector2, extent: float) -> void:
	shapes = generate(rooms, corridors, origin)
	bounds = Rect2(origin - Vector2.ONE * extent, Vector2.ONE * extent * 2.0)
	_grid = {}
	for i in shapes.size():
		var s: Dictionary = shapes[i]
		var reach := _reach(s)
		var lo := Vector2i((reach.position / CELL).floor())
		var hi := Vector2i((reach.end / CELL).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				var k := Vector2i(x, y)
				if not _grid.has(k):
					_grid[k] = PackedInt32Array()
				_grid[k].append(i)
	water_polys = walk_polygons(rooms, corridors)


## Relief des trouvailles de l'étage n qui ont un « creux » : une cuvette et son haut-fond caché.
func _data_relief(n: int) -> void:
	hollows = []
	shoals = []
	for e in Etages.value("curiosites", [], n):
		if not e is Dictionary or not e.get("creux") is Dictionary:
			continue
		var pos = Curiosite.etage_position(e, map)
		if pos == null:
			continue
		add_hollow(pos, e["creux"])


## Une cuvette en pos (cr : r, fond, ilot, haut) et son haut-fond au milieu (avant la cuisson).
func add_hollow(pos: Vector2, cr: Dictionary) -> void:
	hollows.append({"kind": "creux", "pos": pos, "r": float(cr.get("r", 110.0)), "fond": float(cr.get("fond", 0.04))})
	if float(cr.get("ilot", 0.0)) > 0.0:
		shoals.append({"kind": "ilot", "pos": pos, "r": float(cr["ilot"]), "top": float(cr.get("haut", 0.12)), "cache": true})


## Les îlots et racines de la nappe : un îlot au pied du puits (arrivée, lumière, faille), un pas
## d'îlots ou une chaussée de racines le long de chaque couloir, et dans chaque chambre une grande île
## (l'objet de la région s'y dresse), des îlots autour et une racine qui y mène.
static func generate(rooms: Array, corridors: Array, origin: Vector2) -> Array:
	var out: Array = []
	var center := {}
	for rm in rooms:
		if rm["kind"] == "puits":
			center = rm
	if center.is_empty():
		return out
	out.append({"kind": "ilot", "pos": origin, "r": 180.0, "top": ILOT_TOP, "room": "puits", "main": true})
	var chambers := rooms.filter(func(r): return r["kind"] == "chambre")
	for ch in chambers:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["nappe", str(ch["id"])])
		var c: Vector2 = ch["pos"]
		var to_center: Vector2 = (origin - c).normalized()
		# Grande île, un peu à l'écart du centre de la chambre.
		var off := to_center.rotated(rng.randf_range(-2.4, 2.4)) * rng.randf_range(40.0, 80.0)
		var big := rng.randf_range(105.0, 130.0)
		out.append({"kind": "ilot", "pos": c + off, "r": big, "top": ILOT_TOP, "room": ch["id"], "main": true})
		# Îlots en couronne : vers chaque couloir qui entre, puis quelques autres.
		var entries: Array = []
		for co in corridors:
			if co["a"].distance_to(c) < 1.0:
				entries.append((co["b"] - c).angle())
			elif co["b"].distance_to(c) < 1.0:
				entries.append((co["a"] - c).angle())
		var ring_r: float = ch["r"] - 70.0
		for a in entries:
			out.append({"kind": "ilot", "pos": c + Vector2.from_angle(a) * ring_r, "r": rng.randf_range(34.0, 44.0), "top": ILOT_TOP, "room": ch["id"]})
		for i in 3:
			var a := rng.randf() * TAU
			var p := c + Vector2.from_angle(a) * rng.randf_range(170.0, ch["r"] - 80.0)
			out.append({"kind": "ilot", "pos": p, "r": rng.randf_range(26.0, 40.0), "top": ILOT_TOP, "room": ch["id"]})
		# Racine qui affleure : de la grande île vers l'entrée du puits, en deux tronçons.
		var end: Vector2 = c + to_center * ring_r
		var start: Vector2 = c + off + (end - c - off).normalized() * big * 0.85
		var bend := (end - start).orthogonal().normalized() * rng.randf_range(-40.0, 40.0)
		var pts := [start, start.lerp(end, 0.5) + bend, end]
		for i in 2:
			out.append({"kind": "racine", "a": pts[i], "b": pts[i + 1], "w": rng.randf_range(15.0, 19.0), "top": RACINE_TOP, "room": ch["id"]})
	# Couloirs : un rayon sur deux en chaussée de racines, les autres et l'anneau en pas d'îlots.
	var k := 0
	for co in corridors:
		var a: Vector2 = co["a"]
		var b: Vector2 = co["b"]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["nappe_couloir", int(a.x), int(a.y), int(b.x), int(b.y)])
		var ra := _room_at(rooms, a)
		var rb := _room_at(rooms, b)
		var t0: float = (ra["r"] - 70.0) if ra["kind"] == "chambre" else 210.0
		var t1: float = rb["r"] - 70.0
		var dir := (b - a).normalized()
		var side := dir.orthogonal()
		var half: float = co["w"] * 0.5
		var length := a.distance_to(b) - t0 - t1
		var radial: bool = ra["kind"] == "puits" or rb["kind"] == "puits"
		if radial and k % 2 == 0:
			# Chaussée : racines bout à bout, en zigzag, coupée une fois (un petit saut).
			var n := maxi(2, int(ceil(length / 150.0)))
			var prev := a + dir * (t0 - 30.0)
			for i in n:
				var u := float(i + 1) / n
				var lat := 0.0 if i == n - 1 else rng.randf_range(-1.0, 1.0) * (half - 34.0)
				var nxt := a + dir * (t0 - 30.0 + (length + 60.0) * u) + side * lat
				var gap := 0.0 if i != n / 2 else 46.0
				out.append({"kind": "racine", "a": prev, "b": nxt - (nxt - prev).normalized() * gap, "w": rng.randf_range(15.0, 18.0), "top": RACINE_TOP, "room": "couloir"})
				prev = nxt
		else:
			var spacing := 150.0 if radial else 175.0
			var n := maxi(1, int(ceil(length / spacing)) - 1)
			for i in n:
				var u := float(i + 1) / (n + 1)
				var r := rng.randf_range(30.0, 42.0)
				var lat := rng.randf_range(-1.0, 1.0) * maxf(0.0, half - r - 18.0)
				out.append({"kind": "ilot", "pos": a + dir * (t0 + length * u) + side * lat, "r": r, "top": ILOT_TOP, "room": "couloir"})
		if radial:
			k += 1
	_link(out)
	return out


## Distance entre les parties sèches de deux formes à marée haute.
static func gap(a: Dictionary, b: Dictionary) -> float:
	var ra: float = dry_radius(a)
	var rb: float = dry_radius(b)
	if a["kind"] == "ilot" and b["kind"] == "ilot":
		return a["pos"].distance_to(b["pos"]) - ra - rb
	if a["kind"] == "ilot":
		return a["pos"].distance_to(Geometry2D.get_closest_point_to_segment(a["pos"], b["a"], b["b"])) - ra - rb
	if b["kind"] == "ilot":
		return gap(b, a)
	var pts := Geometry2D.get_closest_points_between_segments(a["a"], a["b"], b["a"], b["b"])
	return pts[0].distance_to(pts[1]) - ra - rb


## Point de la partie sèche de s le plus proche de p.
static func _near_point(s: Dictionary, p: Vector2) -> Vector2:
	if s["kind"] == "ilot":
		return s["pos"]
	return Geometry2D.get_closest_point_to_segment(p, s["a"], s["b"])


## Toute forme reste atteignable depuis le puits par sauts ≤ HOP (les grandes chambres des gardiens,
## vague 2 V3, laissent des îlots isolés) : des pas d'îlots relient chaque forme isolée à la plus proche
## de celles qu'on atteint. Sans effet quand tout est déjà relié.
static func _link(out: Array) -> void:
	if out.is_empty():
		return
	for guard in 40:
		var seen := {0: true}
		var todo := [0]
		while not todo.is_empty():
			var i: int = todo.pop_back()
			for j in out.size():
				if not seen.has(j) and gap(out[i], out[j]) <= HOP:
					seen[j] = true
					todo.append(j)
		if seen.size() == out.size():
			return
		# La forme isolée la plus proche de la partie atteinte, reliée par une ligne de pas.
		var best := INF
		var bi := -1
		var bj := -1
		for j in out.size():
			if seen.has(j):
				continue
			for i in seen:
				var g := gap(out[i], out[j])
				if g < best:
					best = g
					bi = i
					bj = j
		var from := _near_point(out[bi], _near_point(out[bj], Vector2.ZERO) if out[bj]["kind"] == "ilot" else out[bj]["a"])
		var to := _near_point(out[bj], from)
		from = _near_point(out[bi], to)
		var step_r := 30.0
		var step_dry := dry_radius({"kind": "ilot", "r": step_r, "top": ILOT_TOP})
		var n := maxi(1, int(ceil(from.distance_to(to) / (HOP * 0.8 + step_dry))) - 1)
		for k in n:
			var u := float(k + 1) / (n + 1)
			out.append({"kind": "ilot", "pos": from.lerp(to, u), "r": step_r, "top": ILOT_TOP, "room": out[bj].get("room", ""), "pas": true})


static func _room_at(rooms: Array, p: Vector2) -> Dictionary:
	for rm in rooms:
		if rm["pos"].distance_to(p) < 1.0:
			return rm
	return {"r": 0.0, "kind": ""}


## Rayon (ou demi-largeur) d'une forme encore à sec à marée haute.
static func dry_radius(s: Dictionary, high := 0.8) -> float:
	if s["kind"] == "ilot":
		return s["r"] + (1.0 - high / float(s["top"])) * BANK
	return s["w"] + (1.0 - high / float(s["top"])) * ROOT_BANK


static func _reach(s: Dictionary) -> Rect2:
	if s["kind"] == "ilot":
		var e: float = s["r"] + BANK
		return Rect2(s["pos"] - Vector2.ONE * e, Vector2.ONE * e * 2.0)
	var e2: float = s["w"] + ROOT_BANK
	var r := Rect2(s["a"], Vector2.ZERO).expand(s["b"])
	return r.grow(e2)


## Le sol marchable en morceaux sans recouvrement (salles puis couloirs), pour que la surface de
## l'eau se dessine une seule fois partout (pas de double transparence aux jonctions).
static func walk_polygons(rooms: Array, corridors: Array) -> Array:
	var shapes_p: Array = []
	for rm in rooms:
		var pts := PackedVector2Array()
		var n := 64
		for i in n:
			pts.append(rm["pos"] + Vector2.from_angle(TAU * i / n) * rm["r"])
		shapes_p.append(pts)
	for co in corridors:
		var d: Vector2 = (co["b"] - co["a"]).normalized().orthogonal() * co["w"] * 0.5
		shapes_p.append(PackedVector2Array([co["a"] + d, co["b"] + d, co["b"] - d, co["a"] - d]))
	var placed: Array = []
	for s in shapes_p:
		var parts: Array = [s]
		for p in placed:
			var nxt: Array = []
			for part in parts:
				nxt.append_array(Geometry2D.clip_polygons(part, p))
			parts = nxt
		placed.append_array(parts)
	return placed


# --- Relief ---

## Le point est sur le sol de l'étage (salles et couloirs) : ailleurs, ni eau ni relief.
func covers(pos: Vector2) -> bool:
	return map == null or (map.holds(pos) and map._inside(pos, 0.0))


## Hauteur de l'eau (même échelle que le relief).
func water_h() -> float:
	var low := float(cfg.get("basse", 0.18))
	if _great > 0.0:
		low = lerpf(low, float(great.get("basse", low)), _great)
	return lerpf(low, float(cfg.get("haute", 0.8)), _level)


## La marée basse centrée sur le cycle round(x) est-elle une grande ? (une sur « toutes », la dernière
## de chaque série : la première tombe après toutes - 1 marées ordinaires.)
func _is_great(x: float) -> bool:
	var every := int(great.get("toutes", 0))
	return every > 0 and posmod(int(round(x)), every) == every - 1


## Relief en pos : le lit de la nappe, ou la forme la plus haute.
func ground(pos: Vector2) -> float:
	var h := floor_h(pos)
	var cell := Vector2i((pos / CELL).floor())
	if _grid.has(cell):
		for i in _grid[cell]:
			h = maxf(h, shape_h(shapes[i], pos))
	for id in extras:
		h = maxf(h, shape_h(extras[id], pos))
	if not hollows.is_empty():
		h = _hollow_h(h, pos)
	return h


## Le relief des données : les cuvettes creusent, puis les hauts-fonds se posent au fond.
func _hollow_h(h: float, pos: Vector2) -> float:
	for s in hollows:
		var off: Vector2 = pos - s["pos"]
		var d := off.length()
		if d < s["r"] * 1.12:
			# Bord un peu irrégulier (pas un cercle tiré au compas).
			var a := off.angle()
			var rr: float = s["r"] * (1.0 + 0.07 * sin(3.0 * a + 1.3) + 0.04 * sin(5.0 * a + 0.4))
			h = minf(h, lerpf(s["fond"], 1.0, smoothstep(rr * 0.6, rr, d)))
	for s in shoals:
		h = maxf(h, shape_h(s, pos))
	return h


static func shape_h(s: Dictionary, pos: Vector2) -> float:
	if s["kind"] == "ilot":
		var d: float = pos.distance_to(s["pos"]) - s["r"]
		return s["top"] * (1.0 - clampf(d / BANK, 0.0, 1.0))
	var q := Geometry2D.get_closest_point_to_segment(pos, s["a"], s["b"])
	var d2: float = pos.distance_to(q) - s["w"]
	return s["top"] * (1.0 - clampf(d2 / ROOT_BANK, 0.0, 1.0))


## Lit de la nappe : bruit de valeur (même hachage que shaders/herbier.gdshaderinc), trois octaves
## tournées l'une par rapport à l'autre et un peu tordues, pour qu'aucun bord de flaque ne suive la
## grille du bruit (des rives droites).
static func floor_h(pos: Vector2) -> float:
	var warp := Vector2(vnoise(pos / 410.0), vnoise(pos / 410.0 + Vector2(31.0, 7.0))) - Vector2(0.5, 0.5)
	var p1 := pos.rotated(0.61) / FLOOR_SCALE + warp * 0.8
	var p2 := pos.rotated(-1.13) / FLOOR_FINE_SCALE + Vector2(17.0, 5.0) + warp * 1.3
	var p3 := pos.rotated(2.3) / FLOOR_GRAIN_SCALE + Vector2(3.0, 41.0)
	return FLOOR_BASE + FLOOR_AMP * vnoise(p1) + FLOOR_FINE * vnoise(p2) + FLOOR_GRAIN * vnoise(p3)


static func hash2(x: int, y: int) -> float:
	const M := 0xffffffff
	var qx := (x + (1 << 20)) & M
	var qy := (y + (1 << 20)) & M
	var h := ((qx * 1597334677) & M) ^ ((qy * 3812015801) & M)
	h = ((h ^ (h >> 16)) * 2246822519) & M
	h ^= h >> 13
	return float(h & 1023) / 1023.0


static func vnoise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var ix := int(i.x)
	var iy := int(i.y)
	var a := hash2(ix, iy)
	var b := hash2(ix + 1, iy)
	var c := hash2(ix, iy + 1)
	var d := hash2(ix + 1, iy + 1)
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


# --- Cuisson du relief (fil à part) ---

func _bake_start() -> void:
	if bounds.size == Vector2.ZERO:
		return
	_tex_size = Vector2i((bounds.size / TEXEL).ceil())
	_bytes = PackedFloat32Array()
	_bytes.resize(_tex_size.x * _tex_size.y)
	if OS.get_thread_caller_id() == OS.get_main_thread_id() and not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		_task = WorkerThreadPool.add_task(_bake_rows)
	else:
		_bake_rows()
		_bake_finish()


func _bake_rows() -> void:
	for y in _tex_size.y:
		var wy := bounds.position.y + (y + 0.5) * TEXEL
		var row := y * _tex_size.x
		for x in _tex_size.x:
			var p := Vector2(bounds.position.x + (x + 0.5) * TEXEL, wy)
			_bytes[row + x] = ground(p)


func _bake_finish() -> void:
	var img := Image.create_from_data(_tex_size.x, _tex_size.y, false, Image.FORMAT_RF, _bytes.to_byte_array())
	# Demi-flottants : filtrés en linéaire par le rendu de compatibilité (pas les flottants 32 bits), et
	# assez fins pour des lignes d'eau sans marches (8 bits en feraient).
	img.convert(Image.FORMAT_RH)
	_tex = ImageTexture.create_from_image(img)
	_bytes = PackedFloat32Array()
	if _mat != null:
		_mat.set_shader_parameter("relief", _tex)
		_mat.set_shader_parameter("relief_rect", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	if _water != null:
		_water.queue_redraw()


func baked() -> bool:
	return _tex != null


## Crochet du décor commun (etage_map.extra_paint) : le lit de la nappe cuit dans ses carreaux.
func paint_extra(ci: CanvasItem, rect: Rect2) -> void:
	if _decor != null:
		_decor.paint_into(ci, rect)


# --- Pas de jeu ---

func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_bake_finish()
	_step(delta)


func _step(delta: float) -> void:
	var climb := float(cfg.get("temps_montee", 16.0))
	var period := climb * 2.0
	# Calé sur l'horloge de la musique (24 s = 32 temps) ; déroulé pour les cycles plus longs.
	var clock: float = Music.clock if Music != null else 0.0
	if _last_clock < 0.0:
		beats = clock / BEAT
	else:
		var d := fposmod(clock - _last_clock, Music.LOOP)
		if d > 2.0:
			d = delta
		beats += d / BEAT
	_last_clock = clock
	var u := fposmod(beats, period) / period
	var lv := tide_curve(u, float(cfg.get("palier", 0.12)))
	if fixed >= 0.0:
		lv = fixed
	elif _blend > 0.0:
		_blend = maxf(0.0, _blend - delta / BLEND)
		lv = lerpf(lv, _blend_from, Anim.ease_in_out(_blend))
	# Grande marée basse : la basse visée change à marée haute (où elle ne compte pas) ; une vraie forme
	# qui tient la marée la ramène à l'ordinaire, en douceur.
	var want := 1.0 if fixed < 0.0 and _is_great(beats / period) else 0.0
	_great = move_toward(_great, want, delta / GREAT_BLEND) if delta > 0.0 else want
	var up := u < 0.5 if fixed < 0.0 else lv >= _level
	if fixed < 0.0 and up != _rising:
		_rising = up
		if up:
			rising.emit()
		else:
			falling.emit()
	_level = lv
	_life(delta)
	_push_uniforms()


## Forme de la marée sur un cycle (u : 0 → 1) : basse, montée pendant la première moitié, haute,
## descente ; « palier » : part de chaque extrême où l'eau reste étale.
static func tide_curve(u: float, palier := 0.12) -> float:
	var s := 0.5 - 0.5 * cos(TAU * u)
	var k := clampf((s - palier) / maxf(0.01, 1.0 - 2.0 * palier), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func is_rising() -> bool:
	return _rising


func add_ripple(pos: Vector2, force := 1.0) -> void:
	if ripples.size() >= RIPPLES:
		ripples.pop_front()
	ripples.append({"pos": pos, "age": 0.0, "force": force})


## Gouttes qui tombent des racines du plafond (une sur certains temps), rides autour du héros.
func _life(delta: float) -> void:
	for r in ripples:
		r["age"] += delta
	ripples = ripples.filter(func(r): return r["age"] < 2.2)
	if map == null or map.main == null or map.main.player == null:
		return
	var p: Vector2 = map.main.player.position
	var b := int(floor(beats))
	if b != _drop_beat:
		_drop_beat = b
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["goutte", b])
		for i in 2:
			var at := p + Vector2(rng.randf_range(-700.0, 700.0), rng.randf_range(-420.0, 420.0))
			if rng.randf() < 0.7 and flooded(at):
				add_ripple(at, rng.randf_range(0.35, 0.7))
	if flooded(p):
		var moving: float = map.main.player.get("move_time") if map.main.player.get("move_time") != null else 0.0
		_hero_ring -= delta
		if _hero_ring <= 0.0:
			_hero_ring = 0.32 if moving > 0.0 else 1.1
			add_ripple(p, 0.55 if moving > 0.0 else 0.3)


func _push_uniforms() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("water_h", water_h())
	_mat.set_shader_parameter("high_h", float(cfg.get("haute", 0.8)))
	_mat.set_shader_parameter("tide", _level)
	var arr := PackedVector4Array()
	arr.resize(RIPPLES)
	for i in ripples.size():
		var r: Dictionary = ripples[i]
		arr[i] = Vector4(r["pos"].x, r["pos"].y, r["age"], r["force"])
	for i in range(ripples.size(), RIPPLES):
		arr[i] = Vector4(0.0, 0.0, 99.0, 0.0)
	_mat.set_shader_parameter("ripples", arr)
	_mat.set_shader_parameter("ripple_count", ripples.size())
	if map != null and map.main != null and map.main.player != null:
		var p: Vector2 = map.main.player.position
		_mat.set_shader_parameter("hero", Vector3(p.x, p.y, 1.0 if flooded(p) else 0.0))
	if map != null:
		_mat.set_shader_parameter("shaft", map.shaft_point())


func _set_colors() -> void:
	var pal := str(map.palette) if map != null else "nappe"
	_mat.set_shader_parameter("c_deep", Art.etc(pal, "eau_fond"))
	_mat.set_shader_parameter("c_shallow", Art.etc(pal, "eau"))
	_mat.set_shader_parameter("c_glint", Art.etc(pal, "eau_reflet"))
	_mat.set_shader_parameter("c_ink", Art.etc(pal, "trait"))
	_mat.set_shader_parameter("c_wet", Art.etc(pal, "vase"))
	_mat.set_shader_parameter("c_glow", Art.etc(pal, "lueur"))
	_mat.set_shader_parameter("reduced", 1.0 if Settings.reduce_effects else 0.0)


func _draw_water() -> void:
	if _tex == null:
		return
	for poly in water_polys:
		if poly.size() >= 3:
			_water.draw_colored_polygon(poly, Color.WHITE)
