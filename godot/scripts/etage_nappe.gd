## Décor de l'étage III « La nappe » (jalon 15, tâche T), autour de l'eau de la marée (etage_maree.gd) :
## deux couches, sous l'eau (under) et au-dessus (le reste).
##
## - Sous l'eau : le lit de la nappe (galets, coquilles de moules d'eau douce, branches noyées, algues),
##   les îlots (butte de roche et de vase, mousse, petits champignons pâles, chevelu de racines) et les
##   racines qui affleurent (écorce, radicelles qui plongent). L'eau les recouvre à marée haute, sauf ce
##   qui reste au sec ; à marée basse, tout se découvre.
## - Au-dessus : ce qui sort de l'eau : roseaux blanchis par le noir, champignons phosphorescents, colonnes
##   de roche, et sur la grande île de chaque chambre l'objet de sa région noyé par la nappe (ronces en
##   arceaux, vieille souche, amanites noyées, massettes et nénuphars, pierres levées, cristaux d'aube) ;
##   un peu de vie : poissons aveugles sous l'eau, ombres de grands poissons dans l'eau profonde (elles
##   fuient le héros et plongent), lueurs qui flottent au-dessus, et à marée haute le reflet du gardien
##   de surface de chaque chambre (etage_nappe_reflets.gd).
##
## Perf : le décor fixe est dessiné une fois, en morceaux de CHUNK px (le rendu écarte ceux hors de
## l'écran) ; la vie (quelques poissons, lueurs) est redessinée à chaque image près du héros seulement.
extends Node2D

const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const LieuxBake = preload("res://scripts/world_bake/lieux_bake.gd")
const Paint = preload("res://scripts/world_art/etage_paint.gd")

const CHUNK := 640.0
const FISH := 6
const SHADOWS := 3
const Reflets = preload("res://scripts/etage_nappe_reflets.gd")
const MOTES := 14
## Vie ajoutée (finitions D3) : patineurs sur l'eau, bulles du lit, gouttes des stalactites, poussière
## dans les rais, papillons de nuit pâles autour des lueurs. Tout près du héros, à chaque image.
const STRIDERS := 5
const BUBBLES := 6
const SPECKS := 14
const MOTHS := 3

var law
var under := true
var _chunks := {}
var _count := 0
## Morceaux cuits : alpha prémultiplié (rendu d'un SubViewport transparent).
var _premul := CanvasItemMaterial.new()
var _life: Node2D
var _fish: Array = []
var _shadows: Array = []
var _motes: Array = []
var _striders: Array = []
var _bubbles: Array = []
var _drips: Array = []
var _specks: Array = []
var _moths: Array = []
## Rais de chaque chambre ({top, foot, wt, wb, k}) et leurs nœuds (ils respirent : modulate seul).
var _ray_data: Array = []
var _ray_nodes: Array = []
## Suintements des parois : [chambre, angle] (dessinés au-dessous, gouttes animées au-dessus).
var _seeps: Array = []
## Lueurs (champignons phosphorescents) : où volent les papillons de nuit.
var _glows: Array = []
var _drip_wait := 0.0
var t := 0.0
## Hasard de la vie (reproductible : les captures restent les mêmes).
var _rng := RandomNumberGenerator.new()
## Hasard des ombres de poissons (à part : la vie d'avant garde son hasard).
var _rng_shadow := RandomNumberGenerator.new()


func _ready() -> void:
	if law == null:
		return
	_rng.seed = 11 if under else 23
	_rng_shadow.seed = 31
	_premul.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	if not under:
		# Sur l'eau, avant le reste du décor du dessus : les reflets des gardiens de surface.
		var refl = Reflets.new()
		refl.law = law
		add_child(refl)
	_build()
	if not under and law.map != null:
		# Un nœud par chambre : le rendu écarte ceux hors de l'écran.
		for rm in law.map.rooms:
			if str(rm["kind"]) == "chambre":
				var rays := _rays_of(rm)
				var rn := Node2D.new()
				rn.draw.connect(_draw_rays.bind(rn, rays))
				rn.set_meta("ph", float(_ray_nodes.size()) * 1.7)
				add_child(rn)
				_ray_nodes.append(rn)
				_ray_data.append_array(rays)
	if DisplayServer.get_name() == "headless":
		for n in _chunks.values():
			n.material = null
	elif under and _tiles_ready():
		# Le lit est cuit dans les carreaux du décor commun (etage_decor.gd, crochet extra_paint) : une
		# couche plein écran de moins à chaque image.
		_in_tiles = true
		for n in _chunks.values():
			n.visible = false
	else:
		_baking = true
		_bake_all.call_deferred()
	_life = Node2D.new()
	_life.draw.connect(_draw_life)
	add_child(_life)


func _pal(k: String) -> Color:
	var p := str(law.map.palette) if law.map != null else "nappe"
	return Art.etc(p, k)


func _stone() -> Dictionary:
	return {"ombre": _pal("roche"), "clair": _pal("roche_clair"), "reflet": _pal("pale")}


## Étendue d'un objet au-delà de son point (px) : il est dessiné dans chaque morceau qu'il touche.
func _extent(item: Dictionary) -> float:
	match str(item["f"]):
		"ilot":
			return item["s"]["r"] + 70.0
		"racine":
			return item["s"]["a"].distance_to(item["s"]["b"]) * 0.5 + item["s"]["w"] + 45.0
		"region":
			return item["s"]["r"] + 140.0
		"arbre_noye":
			return item["h"] + 50.0
		"colonne":
			return item["r"] * 4.0
		"paroi", "laisse":
			return item["half"] + 110.0
		"suintement":
			return 230.0
		"paroi_couloir", "laisse_couloir":
			return item["half"] + 70.0
		"orgue":
			return item["r"] * 3.0 + 50.0
		"dalles":
			return item["r"] * 2.5
	return 45.0


func _add(pos: Vector2, item: Dictionary) -> void:
	# Rien ne sort de l'eau dans une cuvette des données (grande marée basse) : on la voit dégagée.
	if not under and item["f"] in ["roseaux", "lueurs", "colonne", "arbre_noye"] and Maree.keeps_clear(pos, 10.0):
		return
	item["at"] = pos
	if item["f"] == "lueurs":
		_glows.append(pos)
	item["id"] = _count
	_count += 1
	var e := _extent(item)
	var lo := Vector2i(((pos - Vector2.ONE * e) / CHUNK).floor())
	var hi := Vector2i(((pos + Vector2.ONE * e) / CHUNK).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var key := Vector2i(x, y)
			if not _chunks.has(key):
				var n := Node2D.new()
				n.set_meta("items", [])
				n.set_meta("origin", Vector2(key) * CHUNK)
				n.draw.connect(_draw_chunk.bind(n))
				n.material = _premul
				add_child(n)
				_chunks[key] = n
			(_chunks[key].get_meta("items") as Array).append(item)


# --- Cuisson : chaque morceau rendu une fois dans une texture (le rendu logiciel ne tient pas des
# milliers de petites formes à chaque image) ---

## Morceaux restant à cuire ; vrai quand tout est cuit (ou sans rendu : dessin direct).
var _to_bake: Array = []
var _baking := false


func baked() -> bool:
	if _in_tiles:
		return law.map.decor.all_baked()
	return not _baking and _to_bake.is_empty()


## Le lit va dans les carreaux cuits du décor commun ; false : il garde ses propres morceaux.
var _in_tiles := false


func _tiles_ready() -> bool:
	var m = law.map
	if m == null or m.get("decor") == null or not m.has_method("extra_paint"):
		return false
	LieuxBake.configure()
	return LieuxBake.enabled


## Dessine le lit dans le carreau rect du décor commun (ci : dessin en coordonnées du monde).
func paint_into(ci: CanvasItem, rect: Rect2) -> void:
	if not _in_tiles:
		return
	var seen := {}
	var items: Array = []
	var lo := Vector2i((rect.position / CHUNK).floor())
	var hi := Vector2i((rect.end / CHUNK).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var n = _chunks.get(Vector2i(x, y))
			if n == null:
				continue
			for it in n.get_meta("items"):
				if seen.has(it["id"]):
					continue
				seen[it["id"]] = true
				var e := _extent(it)
				if Rect2(it["at"] - Vector2.ONE * e, Vector2.ONE * e * 2.0).intersects(rect):
					items.append(it)
	_draw_items(ci, items)


func _bake_all() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_to_bake = _chunks.keys()
	while not _to_bake.is_empty():
		var batch: Array = []
		for i in mini(6, _to_bake.size()):
			var key: Vector2i = _to_bake.pop_back()
			var n: Node2D = _chunks[key]
			# Seulement la partie du morceau où quelque chose est dessiné : le dessus est clairsemé, et
			# chaque pixel transparent d'une texture coûte encore en rendu logiciel.
			var area := _used_rect(n)
			n.set_meta("origin", area.position)
			var vp := SubViewport.new()
			vp.size = Vector2i(area.size.ceil())
			vp.transparent_bg = true
			vp.disable_3d = true
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			var d := Node2D.new()
			d.position = -area.position
			d.draw.connect(_draw_items.bind(d, n.get_meta("items")))
			vp.add_child(d)
			add_child(vp)
			batch.append([n, vp])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		for b in batch:
			var img: Image = b[1].get_texture().get_image()
			b[0].set_meta("tex", ImageTexture.create_from_image(img))
			b[0].set_meta("strips", _strips(img))
			b[0].set_meta("items", [])
			b[0].queue_redraw()
			b[1].queue_free()
	_baking = false


## Cases de STRIP px non vides d'une image cuite, réunies en bandes horizontales (Rect2 en pixels de
## l'image) : le reste, transparent, n'est pas dessiné.
const STRIP := 32


static func _strips(img: Image) -> Array:
	var out: Array = []
	var w := img.get_width()
	var h := img.get_height()
	for y in range(0, h, STRIP):
		var run := -1
		var hh := mini(STRIP, h - y)
		for x in range(0, w + STRIP, STRIP):
			var full := false
			if x < w:
				full = not img.get_region(Rect2i(x, y, mini(STRIP, w - x), hh)).is_invisible()
			if full and run < 0:
				run = x
			elif not full and run >= 0:
				out.append(Rect2(run, y, mini(x, w) - run, hh))
				run = -1
	return out


## Partie du morceau n couverte par ses objets (pixels entiers).
func _used_rect(n: Node2D) -> Rect2:
	var chunk := Rect2(n.get_meta("origin"), Vector2.ONE * CHUNK)
	var r := Rect2()
	var first := true
	for it in n.get_meta("items"):
		var e := _extent(it)
		var b := Rect2(it["at"] - Vector2.ONE * e, Vector2.ONE * e * 2.0)
		r = b if first else r.merge(b)
		first = false
	r = r.intersection(chunk)
	var p := r.position.floor()
	return Rect2(p, (r.end - p).ceil().max(Vector2.ONE))


# --- Placement (reproductible) ---

func _build() -> void:
	var map = law.map
	if map == null:
		return
	_seeps = _seep_list(map)
	if under:
		_scatter_bed(map)
		_scatter_banks(map)
		var roots: Array = law.shapes.filter(func(x): return x["kind"] == "racine")
		for s in law.shapes:
			if s["kind"] == "ilot":
				_add(s["pos"], {"f": "ilot", "s": s})
			else:
				# Bouts libres effilés ; bouts joints (chaussée) pleins, pour une racine d'un seul tenant.
				var ja := false
				var jb := false
				for o in roots:
					if o != s:
						ja = ja or o["b"].distance_to(s["a"]) < 2.0 or o["a"].distance_to(s["a"]) < 2.0
						jb = jb or o["a"].distance_to(s["b"]) < 2.0 or o["b"].distance_to(s["b"]) < 2.0
				_add((s["a"] + s["b"]) * 0.5, {"f": "racine", "s": s, "ta": 0.0 if ja else 0.25, "tb": 0.0 if jb else 0.35})
	else:
		for s in law.shapes:
			if s["kind"] != "ilot":
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(["nappe_dessus", int(s["pos"].x), int(s["pos"].y)])
			if s.get("main", false) and s["room"] != "puits":
				var reg := ""
				var rm: Dictionary = map.room(str(s["room"]))
				if not rm.is_empty():
					reg = str(rm["region"])
				_add(s["pos"], {"f": "region", "region": reg, "s": s, "seed": rng.randi()})
			if s["room"] == "puits":
				continue
			var clumps := 1 + int(s["r"] > 60.0) + rng.randi_range(0, 1)
			for i in clumps:
				var a := rng.randf_range(-PI, PI)
				var p: Vector2 = s["pos"] + Vector2.from_angle(a) * (s["r"] + 6.0) * Vector2(1.0, 0.8)
				_add(p, {"f": "roseaux", "seed": rng.randi(), "h": rng.randf_range(20.0, 34.0)})
			if rng.randf() < 0.55:
				var a2 := rng.randf_range(-PI, PI)
				_add(s["pos"] + Vector2.from_angle(a2) * s["r"] * 0.45, {"f": "lueurs", "seed": rng.randi(), "n": rng.randi_range(2, 5)})
		# Colonnes de roche dans l'eau des chambres, et les pierres du puits.
		for rm in map.rooms:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(["nappe_colonnes", str(rm["id"])])
			if rm["kind"] == "puits":
				for i in 9:
					var a := TAU * i / 9.0 + rng.randf_range(-0.12, 0.12)
					_add(rm["pos"] + Vector2.from_angle(a) * Vector2(1.0, 0.85) * rng.randf_range(168.0, 186.0), {"f": "pierre", "r": rng.randf_range(10.0, 17.0), "seed": rng.randf() * 10.0})
				continue
			for i in 2:
				var p := _free_spot(map, rm["pos"], rm["r"] - 50.0, rng)
				if p != Vector2.INF:
					_add(p, {"f": "colonne", "r": rng.randf_range(14.0, 22.0), "seed": rng.randf() * 10.0})
			# Orgues de basalte (planche D) : des prismes à six pans qui sortent de l'eau près des berges.
			var ro := RandomNumberGenerator.new()
			ro.seed = hash(["nappe_orgues", str(rm["id"])])
			for i in 2:
				var a := ro.randf_range(-PI, PI)
				var p: Vector2 = rm["pos"] + Vector2.from_angle(a) * (rm["r"] - ro.randf_range(55.0, 90.0))
				if map.keep_inside(p, 30.0) == p and law.ground(p) < 0.55:
					_add(p, {"f": "orgue", "r": ro.randf_range(11.0, 15.0), "n": ro.randi_range(3, 6), "seed": ro.randi()})
			# Arbres noyés : troncs pâles morts dans l'eau, branches nues (les grands arbres de la surface,
			# descendus avec la terre).
			for i in 2:
				var p := _free_spot(map, rm["pos"], rm["r"] - 70.0, rng)
				if p != Vector2.INF:
					_add(p, {"f": "arbre_noye", "h": rng.randf_range(70.0, 110.0), "seed": rng.randi()})


## Point du sol marchable, hors des îlots et racines (ou Vector2.INF après quelques essais).
func _free_spot(map, c: Vector2, r: float, rng: RandomNumberGenerator) -> Vector2:
	for _i in 8:
		var p := c + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r
		if map.keep_inside(p, 16.0) == p and law.ground(p) < 0.55:
			return p
	return Vector2.INF


func _scatter_bed(map) -> void:
	for rm in map.rooms:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["nappe_lit", str(rm["id"])])
		var n := 120 if rm["kind"] == "chambre" else 60
		for i in n:
			var p: Vector2 = rm["pos"] + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (rm["r"] - 10.0)
			_bed_item(p, rng)
	for co in map.corridors:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["nappe_lit_couloir", int(co["a"].x), int(co["b"].y)])
		var len: float = co["a"].distance_to(co["b"])
		var side: Vector2 = (co["b"] - co["a"]).normalized().orthogonal()
		for i in int(len / 22.0):
			var p: Vector2 = co["a"].lerp(co["b"], rng.randf()) + side * rng.randf_range(-0.45, 0.45) * co["w"]
			_bed_item(p, rng)


func _bed_item(p: Vector2, rng: RandomNumberGenerator) -> void:
	if law.ground(p) > 0.6:
		return
	var roll := rng.randf()
	if roll < 0.12:
		_add(p, {"f": "fente", "l": rng.randf_range(16.0, 36.0), "a": rng.randf() * TAU, "seed": rng.randf() * 10.0})
		return
	if roll < 0.2:
		_add(p, {"f": "feuille", "a": rng.randf() * TAU, "s": rng.randf_range(3.5, 6.0), "k": rng.randf()})
		return
	if roll < 0.235 and law.ground(p) > 0.25:
		# Dalles de basalte sur les hauts-fonds : têtes de prismes à fleur de lit.
		_add(p, {"f": "dalles", "r": rng.randf_range(9.0, 14.0), "n": rng.randi_range(2, 4), "seed": rng.randi()})
		return
	roll = rng.randf()
	if roll < 0.42:
		_add(p, {"f": "galet", "r": rng.randf_range(3.0, 8.0), "seed": rng.randf() * 10.0})
	elif roll < 0.6:
		_add(p, {"f": "coquille", "r": rng.randf_range(4.0, 6.5), "a": rng.randf() * TAU})
	elif roll < 0.82:
		_add(p, {"f": "algue", "h": rng.randf_range(14.0, 30.0), "a": rng.randf() * TAU, "seed": rng.randf() * 10.0})
	else:
		_add(p, {"f": "branche", "l": rng.randf_range(26.0, 52.0), "a": rng.randf() * TAU, "seed": rng.randf() * 10.0})


# --- Dessin fixe ---

func _draw_chunk(n: Node2D) -> void:
	if n.has_meta("tex"):
		# Seulement les bandes où il y a quelque chose : même texture, un seul appel de rendu.
		var tex: Texture2D = n.get_meta("tex")
		var o: Vector2 = n.get_meta("origin")
		for r: Rect2 in n.get_meta("strips"):
			n.draw_texture_rect_region(tex, Rect2(o + r.position, r.size), r)
	elif not _baking:
		_draw_items(n, n.get_meta("items"))


## Dessin direct des objets (dans la cuisson, ou sans rendu).
func _draw_items(n: CanvasItem, items: Array) -> void:
	for it in items:
		match str(it["f"]):
			"fente":
				var d3 := Vector2.from_angle(it["a"])
				var q1: Vector2 = it["at"]
				var pts3 := PackedVector2Array([q1 - d3 * it["l"] * 0.5, q1 + d3.rotated(0.5) * it["l"] * 0.1, q1 + d3 * it["l"] * 0.5])
				O.brush(n, pts3, 1.3, Color(_pal("trait"), 0.4), 0.6, 0.6)
				O.brush(n, PackedVector2Array([pts3[1], pts3[1] + d3.rotated(1.2) * it["l"] * 0.3]), 1.0, Color(_pal("trait"), 0.3), 0.2, 1.0)
			"feuille":
				var col: Color = _pal("racine_clair").lerp(_pal("mousse"), it["k"]).darkened(0.25)
				var d4 := Vector2.from_angle(it["a"])
				var q2: Vector2 = it["at"]
				O.poly(n, PackedVector2Array([q2 - d4 * it["s"], q2 + d4.orthogonal() * it["s"] * 0.45, q2 + d4 * it["s"], q2 - d4.orthogonal() * it["s"] * 0.45]), col)
				n.draw_line(q2 - d4 * it["s"], q2 + d4 * it["s"], Color(_pal("trait"), 0.4), 0.8, true)
			"galet":
				O.pebble(n, it["at"], it["r"], _stone(), it["seed"])
			"coquille":
				_shell(n, it["at"], it["r"], it["a"])
			"algue":
				_weed(n, it["at"], it["h"], it["a"], it["seed"])
			"branche":
				_twig(n, it["at"], it["l"], it["a"], it["seed"])
			"ilot":
				_island(n, it["s"])
			"racine":
				_root(n, it["s"], it["ta"], it["tb"])
			"roseaux":
				_reeds(n, it["at"], it["h"], it["seed"])
			"lueurs":
				_glow_caps(n, it["at"], it["n"], it["seed"])
			"pierre":
				O.cast_shadow(n, it["at"], it["r"] * 2.0, it["r"] * 0.8, 0.28)
				O.part(n, O.blob(it["at"], it["r"], it["r"] * 0.7, it["seed"], 0.2, 16), _stone(), 1.2)
			"arbre_noye":
				_drowned_tree(n, it["at"], it["h"], it["seed"])
			"colonne":
				_column(n, it["at"], it["r"], it["seed"])
			"region":
				_region_object(n, it["region"], it["s"], it["seed"])
			"paroi":
				_bank_wall(n, it["rm"], it["a0"], it["a1"], it["seed"])
			"suintement":
				_seep(n, it["rm"], it["a"])
			"laisse":
				_bank_foot(n, it["rm"], it["a0"], it["a1"], it["seed"])
			"paroi_couloir":
				_corridor_wall(n, it["w"], it["u0"], it["u1"], it["seed"])
			"laisse_couloir":
				_corridor_foot(n, it["p0"], it["p1"], it["s"], it["seed"])
			"orgue":
				_organ(n, it["at"], it["r"], it["n"], it["seed"], true)
			"dalles":
				_organ(n, it["at"], it["r"], it["n"], it["seed"], false)


func _shell(ci: CanvasItem, p: Vector2, r: float, a: float) -> void:
	var pts := Ink.oval(p, r, r * 0.55, 14, a)
	O.part(ci, pts, {"ombre": _pal("roche").darkened(0.3), "clair": _pal("pale").darkened(0.25), "reflet": _pal("pale")}, 0.9)
	for k in 3:
		var u := (k + 1) / 4.0
		ci.draw_arc(p - Vector2.from_angle(a) * r * 0.6, r * (0.5 + u), a - 0.5, a + 0.5, 6, Color(_pal("trait"), 0.5), 0.8, true)


func _weed(ci: CanvasItem, p: Vector2, h: float, a: float, seed: float) -> void:
	for k in 3:
		var d := Vector2.from_angle(a + (k - 1) * 0.4)
		var pts := PackedVector2Array()
		for i in 6:
			var u := i / 5.0
			pts.append(p + d * h * u + d.orthogonal() * sin(u * 5.0 + seed + k) * 4.0 * u)
		O.brush(ci, pts, 2.6, _pal("algue").lerp(_pal("mousse"), 0.3 * k), 0.2, 1.0)


func _twig(ci: CanvasItem, p: Vector2, l: float, a: float, seed: float) -> void:
	var d := Vector2.from_angle(a)
	var b := p + d * l
	O.brush(ci, O.curve(p, p.lerp(b, 0.5) + d.orthogonal() * 5.0 * sin(seed), b, 6), 3.2, _pal("racine").darkened(0.35), 0.0, 1.0)
	for k in 2:
		var q := p.lerp(b, 0.35 + 0.3 * k)
		var e := q + d.rotated(0.7 * (1 - 2 * k)) * l * 0.3
		O.brush(ci, PackedVector2Array([q, e]), 1.8, _pal("racine").darkened(0.35), 0.0, 1.0)


## Îlot : butte de roche et de vase (trois sortes : moussu, rocheux, vaseux), galets au pied, chevelu
## de racines qui plonge, champignons pâles.
func _island(ci: CanvasItem, s: Dictionary) -> void:
	var c: Vector2 = s["pos"]
	var r: float = s["r"]
	var seed := c.x * 0.013 + c.y * 0.007
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["ilot", int(c.x), int(c.y)])
	if s["room"] == "puits":
		_well_foot(ci, c, r, rng)
		return
	var sort := rng.randi_range(0, 2) if not s.get("main", false) else 0
	var mound := O.blob(c, r + 8.0, (r + 8.0) * 0.86, seed, 0.16, 44)
	O.poly(ci, O.blob(c + O.SHADOW_DIR * r * 0.22, r + 12.0, (r + 12.0) * 0.8, seed + 1.0, 0.12, 32), Color(0.02, 0.03, 0.04, 0.35))
	# Berge de l'île : la bande que la marée mouille, et la laisse (sel, écume sèche) à sa limite haute.
	O.poly(ci, O.blob(c, r + 20.0, (r + 20.0) * 0.86, seed, 0.16, 44), Color(_pal("mouille"), 0.5))
	_dashes(ci, O.blob(c, r + 17.0, (r + 17.0) * 0.86, seed + 0.5, 0.16, 56), Color(_pal("laisse"), 0.42), 1.2, rng)
	var body := {"ombre": _pal("vase").lerp(_pal("roche"), 0.5), "clair": _pal("roche"), "reflet": _pal("roche_clair")}
	if sort == 2:
		body = {"ombre": _pal("vase"), "clair": _pal("vase").lerp(_pal("racine"), 0.35), "reflet": _pal("racine_clair")}
	O.part(ci, mound, body, 1.6, 1.0, 0.3)
	# Sol gravé : strates de roche (rocheux) ou craquelures de vase (vaseux), quelques traits partout.
	for i in int(3 + r / 16.0):
		var a := rng.randf() * TAU
		var q := c + Vector2.from_angle(a) * r * rng.randf_range(0.1, 0.75) * Vector2(1.0, 0.85)
		var d := Vector2.from_angle(rng.randf_range(-0.4, 0.4) if sort != 2 else rng.randf() * TAU)
		var l := rng.randf_range(8.0, 18.0)
		O.brush(ci, PackedVector2Array([q - d * l, q + d.rotated(0.3) * l * 0.2, q + d * l]), 1.1, Color(_pal("trait"), 0.45), 0.6, 0.6)
	if sort == 0:
		# Mousse en coussins, deux tons et grain clair.
		for k in int(2 + r / 35.0):
			var a := rng.randf_range(-2.6, 0.4)
			var q := c + Vector2.from_angle(a) * r * rng.randf_range(0.05, 0.5) * Vector2(1.0, 0.85)
			var mr := r * rng.randf_range(0.22, 0.42)
			O.part(ci, O.blob(q, mr, mr * 0.75, seed + k, 0.3, 20), {"ombre": _pal("mousse"), "clair": _pal("mousse_clair"), "reflet": _pal("pale")}, 0.7, 0.9, 0.15)
			for j in int(mr / 4.0):
				var g := q + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.5, 0.5)) * mr
				ci.draw_line(g, g + Vector2(rng.randf_range(-1.5, 1.5), -2.5), Color(_pal("mousse_clair").lightened(0.15), 0.8), 1.0, true)
		# Escargots d'eau sur la mousse.
		for k in rng.randi_range(0, 2):
			var q := c + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.2, 0.6) * Vector2(1.0, 0.85)
			_snail(ci, q, rng.randf_range(2.6, 3.6), rng.randf() < 0.5)
	elif sort == 1:
		# Rocheux : têtes d'orgues de basalte (planche D) et lichens clairs.
		_organ(ci, c + Vector2(rng.randf_range(-0.25, 0.15), rng.randf_range(-0.25, 0.1)) * r, clampf(r * 0.2, 8.0, 15.0), 3 + int(r > 50.0) * 2, rng.randi(), false)
		for k in int(3 + r / 12.0):
			var q := c + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.1, 0.7)
			ci.draw_circle(q, rng.randf_range(1.2, 2.8), Color(_pal("pale").lerp(_pal("mousse_clair"), 0.5), 0.55))
	else:
		# Vaseux : flaques de vase luisante, traces.
		for k in 2:
			var q := c + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3)) * r
			O.poly(ci, O.blob(q, r * 0.25, r * 0.13, seed + k, 0.2, 14), Color(_pal("eau_fond"), 0.6))
			ci.draw_line(q + Vector2(-r * 0.12, -r * 0.04), q + Vector2(r * 0.02, -r * 0.07), Color(_pal("eau_reflet"), 0.35), 1.2, true)
	if s.get("main", false):
		_litter(ci, c, r, str(s["room"]), rng)
		# Un pan de basalte au bord de la grande île, du côté de l'ombre.
		var ab := rng.randf_range(0.2, 1.4)
		_organ(ci, c + Vector2.from_angle(ab) * r * 0.78 * Vector2(1.0, 0.86), 12.0, 4, rng.randi(), false)
	# Galets au pied, du côté de l'ombre surtout.
	for i in int(4 + r / 12.0):
		var a := rng.randf_range(-0.6, 2.6)
		O.pebble(ci, c + Vector2.from_angle(a) * (r + rng.randf_range(0.0, 10.0)) * Vector2(1.0, 0.86), rng.randf_range(3.0, 7.0), _stone(), rng.randf() * 9.0)
	# Chevelu de racines qui sort de la butte et plonge.
	for i in int(2 + r / 24.0):
		var a := rng.randf() * TAU
		var from := c + Vector2.from_angle(a) * r * 0.8
		var to := c + Vector2.from_angle(a + rng.randf_range(-0.3, 0.3)) * (r + rng.randf_range(24.0, 46.0))
		O.brush(ci, O.curve(from, from.lerp(to, 0.5) + Vector2(0, 6), to, 6), 2.2, _pal("racine_clair").darkened(0.2), 0.0, 1.0)
		O.brush(ci, O.curve(to, to + Vector2.from_angle(a + 0.6) * 10.0, to + Vector2.from_angle(a + 0.2) * 18.0, 4), 1.2, _pal("racine_clair").darkened(0.3), 0.0, 1.0)
	# Petits champignons pâles en touffe.
	if r > 30.0 and sort != 1:
		var a := rng.randf() * TAU
		_pale_caps(ci, c + Vector2.from_angle(a) * r * 0.35, 3 + int(r > 80.0) * 2, rng)


## Sol de la grande île d'une chambre, selon sa région (la surface, sous terre) : feuilles de ronce et
## brindilles, copeaux d'écorce, fils de mycélium, tapis d'algues et pousses, lichens, éclats de verre.
func _litter(ci: CanvasItem, c: Vector2, r: float, room: String, rng: RandomNumberGenerator) -> void:
	var rm: Dictionary = law.map.room(room) if law.map != null else {}
	var region := str(rm.get("region", room))
	var n := int(r / 3.0)
	for i in n:
		var q := c + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r * 0.85 * Vector2(1.0, 0.86)
		var a := rng.randf() * TAU
		match region:
			"ronce":
				var col := Art.ec("saignement", "sombre").lerp(_pal("racine"), rng.randf_range(0.2, 0.6))
				if i % 3 == 0:
					O.brush(ci, PackedVector2Array([q, q + Vector2.from_angle(a) * 12.0]), 1.4, col.darkened(0.2), 0.0, 1.0)
				else:
					O.poly(ci, PackedVector2Array([q, q + Vector2.from_angle(a + 0.5) * 3.5, q + Vector2.from_angle(a) * 7.0, q + Vector2.from_angle(a - 0.5) * 3.5]), col)
			"racine":
				O.poly(ci, O.blob(q, rng.randf_range(2.5, 5.0), rng.randf_range(1.5, 2.5), q.x, 0.2, 8, a), _pal("racine_clair").darkened(rng.randf_range(0.0, 0.4)))
			"spore":
				if i % 2 == 0:
					var e := q + Vector2.from_angle(a) * rng.randf_range(10.0, 22.0)
					O.brush(ci, O.curve(q, q.lerp(e, 0.5) + Vector2.from_angle(a + 1.5) * 4.0, e, 5), 0.9, Color(_pal("pale"), 0.55), 0.3, 0.3)
				else:
					ci.draw_circle(q, rng.randf_range(0.8, 1.6), Color(Art.ec("poison", "clair"), 0.7))
			"seve":
				if i % 3 == 0:
					O.blade(ci, q, rng.randf_range(5.0, 9.0), rng.randf_range(-0.3, 0.3), 1.3, _pal("mousse_clair"))
				else:
					ci.draw_circle(q, rng.randf_range(1.5, 3.0), Color(_pal("algue").lerp(_pal("mousse_clair"), 0.4), 0.8))
			"vent":
				if i % 2 == 0:
					for k in 5:
						ci.draw_circle(q + Vector2.from_angle(TAU * k / 5.0) * 2.2, 1.3, Color(Art.ec("cendre", "clair").lerp(_pal("mousse_clair"), 0.5), 0.6))
				else:
					O.blade(ci, q, rng.randf_range(6.0, 10.0), 0.9, 1.0, _pal("pale").darkened(0.35))
			"aube":
				if i % 3 == 0:
					var s := rng.randf_range(2.0, 4.0)
					O.poly(ci, PackedVector2Array([q + Vector2(0, -s * 1.6), q + Vector2(s * 0.6, 0), q + Vector2(0, s * 0.5), q + Vector2(-s * 0.6, 0)]), Art.ec("lumiere", "clair").lerp(_pal("eau_reflet"), 0.6))
				else:
					ci.draw_circle(q, 0.9, Color(Art.ec("lumiere", "clair"), 0.6))


## Le pied du puits : une dalle de roche usée en couronne (sans couvrir la lumière, dessinée dessous),
## et les racines de la graine qui descendent le long du puits.
func _well_foot(ci: CanvasItem, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	ci.draw_arc(c, r + 4.0, 0.0, TAU, 72, Color(_pal("roche"), 0.55), 16.0, true)
	ci.draw_arc(c, r + 12.0, 0.0, TAU, 72, Color(_pal("trait"), 0.7), 1.6, true)
	for i in 24:
		var a := TAU * i / 24.0
		ci.draw_line(c + Vector2.from_angle(a) * (r - 4.0), c + Vector2.from_angle(a) * (r + 11.0), Color(_pal("trait"), 0.35), 1.0, true)
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
		var from := c + Vector2.from_angle(a) * (r + 6.0)
		var to := c + Vector2.from_angle(a + rng.randf_range(-0.25, 0.25)) * rng.randf_range(108.0, 130.0)
		var pts := O.curve(from, from.lerp(to, 0.5) + Vector2.from_angle(a + PI * 0.5) * rng.randf_range(-18.0, 18.0), to, 10)
		O.brush(ci, pts, 9.0, _pal("trait"), 0.0, 1.0)
		O.brush(ci, pts, 6.5, _pal("racine"), 0.0, 1.0)
		O.brush(ci, pts, 2.0, _pal("racine_clair"), 0.0, 1.0)
	for i in 14:
		var a := rng.randf() * TAU
		O.pebble(ci, c + Vector2.from_angle(a) * (r + rng.randf_range(-6.0, 14.0)), rng.randf_range(4.0, 8.0), _stone(), rng.randf() * 9.0)


func _pale_caps(ci: CanvasItem, p: Vector2, n: int, rng: RandomNumberGenerator) -> void:
	for i in n:
		var q := p + Vector2(rng.randf_range(-9.0, 9.0), rng.randf_range(-5.0, 5.0))
		var s := rng.randf_range(2.6, 4.6)
		O.brush(ci, PackedVector2Array([q, q + Vector2(0, -s * 1.4)]), s * 0.5, _pal("pale").darkened(0.2))
		var cap := Ink.oval(q + Vector2(0, -s * 1.5), s, s * 0.55, 12)
		O.part(ci, cap, {"ombre": _pal("pale").darkened(0.35), "clair": _pal("pale"), "reflet": Color.WHITE}, 0.8)


## Racine qui affleure : corps tordu à l'encre, plus épais à la base, écorce en petites entailles,
## bosses, radicelles qui plongent. ta / tb : pointe effilée à chaque bout (0 : bout joint).
func _root(ci: CanvasItem, s: Dictionary, ta := 0.25, tb := 0.35) -> void:
	var a: Vector2 = s["a"]
	var b: Vector2 = s["b"]
	var w: float = s["w"]
	var d := (b - a).normalized()
	var n := d.orthogonal()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["racine", int(a.x), int(a.y), int(b.x)])
	var len := a.distance_to(b)
	var spine := PackedVector2Array()
	var k := maxi(6, int(len / 14.0))
	var ph := rng.randf() * TAU
	for i in k + 1:
		var u := float(i) / k
		var env := sin(u * PI)
		spine.append(a.lerp(b, u) + n * (sin(u * 5.0 + ph) * 0.35 + sin(u * 11.0 + ph * 2.0) * 0.12) * w * env)
	O.brush(ci, spine, w * 2.0 + 5.0, _pal("trait"), ta, tb)
	O.brush(ci, spine, w * 2.0, _pal("racine"), ta, tb)
	var lit := PackedVector2Array()
	for q in spine:
		lit.append(q - n * w * 0.38 + Vector2(-0.8, -0.8))
	O.brush(ci, lit, w * 0.75, _pal("racine_clair"), maxf(ta, 0.2), maxf(tb, 0.2))
	# Entailles d'écorce, en biais.
	for i in int(len / 9.0):
		var u := rng.randf_range(0.08, 0.92)
		var q := a.lerp(b, u) + n * rng.randf_range(-0.5, 0.5) * w
		var t2 := d.rotated(rng.randf_range(0.5, 1.0)) * rng.randf_range(3.0, 6.0)
		ci.draw_line(q - t2, q + t2, Color(_pal("trait"), 0.45), 1.0, true)
	# Radicelles.
	for i in int(len / 22.0):
		var u := rng.randf()
		var q := a.lerp(b, u)
		var sd := 1.0 if rng.randf() < 0.5 else -1.0
		var tip := q + n * sd * (w + rng.randf_range(14.0, 34.0)) + d * rng.randf_range(-16.0, 16.0)
		var pts := O.curve(q + n * sd * w * 0.6, q.lerp(tip, 0.5) + d * rng.randf_range(-8.0, 8.0), tip, 6)
		O.brush(ci, pts, 2.0, _pal("racine").darkened(0.1), 0.0, 1.0)
		O.brush(ci, O.curve(tip, tip + n * sd * 6.0 + d * 5.0, tip + n * sd * 9.0 + d * 12.0, 3), 1.0, _pal("racine").darkened(0.15), 0.0, 1.0)
	# Bosses (nœuds sans œil).
	for i in int(len / 70.0) + 1:
		var q := a.lerp(b, rng.randf_range(0.2, 0.8)) + n * w * rng.randf_range(-0.3, 0.3)
		O.part(ci, O.blob(q, w * 0.5, w * 0.36, q.x, 0.3, 12), {"ombre": _pal("racine"), "clair": _pal("racine_clair"), "reflet": _pal("pale")}, 0.9, 1.0, 0.25)


## Roseaux blanchis : brins pâles, quelques pointes plus sombres.
func _reeds(ci: CanvasItem, p: Vector2, h: float, seed: int) -> void:
	O.poly(ci, O.blob(p + Vector2(4, 2), h * 0.4, h * 0.14, float(seed % 97), 0.1, 14), Color(0.02, 0.03, 0.04, 0.3))
	O.tuft(ci, p, h, _pal("pale").darkened(0.15), _pal("mousse_clair").lerp(_pal("pale"), 0.5), seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in 2:
		var b := p + Vector2(rng.randf_range(-5.0, 5.0), 0.0)
		var tip := b + Vector2(rng.randf_range(-6.0, 6.0), -h * rng.randf_range(1.05, 1.3))
		O.brush(ci, PackedVector2Array([b, b.lerp(tip, 0.6), tip]), 1.6, _pal("pale").darkened(0.3), 1.0, 0.0)
		O.part(ci, Ink.oval(tip + Vector2(0, 4), 1.8, 5.0, 10), {"ombre": _pal("racine"), "clair": _pal("racine_clair"), "reflet": _pal("pale")}, 0.6)


## Champignons phosphorescents : halo de lueur et chapeaux clairs.
func _glow_caps(ci: CanvasItem, p: Vector2, n: int, seed: int) -> void:
	var glow := _pal("lueur")
	ci.draw_circle(p, 34.0, Color(glow, 0.05))
	ci.draw_circle(p, 20.0, Color(glow, 0.08))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in n:
		var q := p + Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-7.0, 7.0))
		var s := rng.randf_range(3.0, 6.0)
		O.brush(ci, PackedVector2Array([q, q + Vector2(rng.randf_range(-2.0, 2.0), -s * 1.6)]), s * 0.45, _pal("pale").darkened(0.15))
		var cap := Ink.oval(q + Vector2(0, -s * 1.7), s * 1.1, s * 0.6, 14)
		O.part(ci, cap, {"ombre": glow.darkened(0.25), "clair": glow, "reflet": Color.WHITE}, 0.9)
		ci.draw_circle(q + Vector2(0, -s * 1.7), s * 0.35, Color(Color.WHITE, 0.6))


## Arbre noyé : un tronc mort blanchi, penché, branches nues qui se tordent vers le haut du puits.
func _drowned_tree(ci: CanvasItem, p: Vector2, h: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var bark := {"ombre": _pal("pale").darkened(0.55), "clair": _pal("pale").darkened(0.3), "reflet": _pal("pale")}
	var lean := rng.randf_range(-0.25, 0.25)
	var top := p + Vector2(lean * h, -h)
	var w := h * 0.09
	O.cast_shadow(ci, p, w * 3.0, h, 0.32)
	var trunk := PackedVector2Array([p + Vector2(-w * 1.4, 0), p.lerp(top, 0.5) + Vector2(-w * 0.8, 0), top + Vector2(-w * 0.4, 0),
		top + Vector2(w * 0.4, 0), p.lerp(top, 0.5) + Vector2(w * 0.9, 0), p + Vector2(w * 1.5, 0), p + Vector2(0, w * 0.5)])
	O.part(ci, trunk, bark, 1.6, 1.0, 0.3)
	for k in 3:
		ci.draw_line(p.lerp(top, 0.15 + 0.25 * k) + Vector2(-w * 0.4, 0), p.lerp(top, 0.25 + 0.25 * k) + Vector2(-w * 0.2, 0), Color(_pal("trait"), 0.5), 1.0, true)
	for k in 5:
		var at := p.lerp(top, rng.randf_range(0.45, 1.0))
		var dir := Vector2.from_angle(-PI * 0.5 + rng.randf_range(-1.2, 1.2))
		var len := h * rng.randf_range(0.25, 0.5)
		var tip := at + dir * len
		var pts := O.curve(at, at.lerp(tip, 0.5) + dir.orthogonal() * len * 0.2 * (1 if k % 2 == 0 else -1), tip, 6)
		O.brush(ci, pts, w * 0.9 + 2.0, _pal("trait"), 0.0, 1.0)
		O.brush(ci, pts, w * 0.9, _pal("pale").darkened(0.35), 0.0, 1.0)
		var tw := tip + dir.rotated(0.7) * len * 0.35
		O.brush(ci, PackedVector2Array([tip.lerp(at, 0.3), tw]), 1.4, _pal("pale").darkened(0.4), 0.0, 1.0)
	# Rides figées au pied.
	for k in 2:
		ci.draw_arc(p + Vector2(0, 2), w * (2.2 + 1.2 * k), PI * 0.05, PI * 0.95, 14, Color(_pal("eau_reflet"), 0.3 - 0.1 * k), 1.2, true)
	# Lichen pâle et un champignon lumineux sur le tronc.
	ci.draw_circle(p.lerp(top, 0.35) + Vector2(w * 0.5, 0), w * 0.35, Color(_pal("mousse_clair"), 0.55))
	ci.draw_circle(p.lerp(top, 0.6) + Vector2(-w * 0.6, 0), 2.2, Color(_pal("lueur"), 0.8))


## Colonne de roche (stalagmite) qui sort de l'eau : cône à facettes, cernes au pied.
func _column(ci: CanvasItem, p: Vector2, r: float, seed: float) -> void:
	var h := r * 3.2
	O.cast_shadow(ci, p, r * 2.0, h, 0.3)
	var body := PackedVector2Array([p + Vector2(-r, 0), p + Vector2(-r * 0.55, -h * 0.55), p + Vector2(-r * 0.12, -h),
		p + Vector2(r * 0.2, -h * 0.92), p + Vector2(r * 0.6, -h * 0.5), p + Vector2(r, 0), p + Vector2(0, r * 0.35)])
	O.part(ci, body, _stone(), 1.6)
	O.brush(ci, PackedVector2Array([p + Vector2(-r * 0.3, -h * 0.2), p + Vector2(-r * 0.15, -h * 0.75)]), 1.6, Color(_pal("pale"), 0.5))
	for k in 2:
		ci.draw_arc(p + Vector2(0, 2), r * (1.25 + 0.4 * k), PI * 0.05, PI * 0.95, 14, Color(_pal("eau_reflet"), 0.35 - 0.12 * k), 1.2, true)
	ci.draw_circle(p + Vector2(-r * 0.4, -h * 0.4), 1.6, Color(_pal("lueur"), 0.6 + 0.2 * sin(seed)))


# --- Berges de la nappe : la marée laisse sa trace sur les parois et au pied des parois ---

## Berges : la paroi nord des chambres et des couloirs (marques de marée, suintements, algues qui
## pendent) et le pied de toutes les parois (laisse : sel, écume sèche, bois flotté, coquilles).
func _scatter_banks(map) -> void:
	var g: Dictionary = Paint.context(3, str(map.palette), map.rooms, map.corridors)
	for rm in g["rooms"]:
		var rr := float(rm["r"])
		var n := maxi(8, int(TAU * rr / 170.0))
		for i in n:
			var a0 := -PI + TAU * i / n
			var a1 := -PI + TAU * (i + 1) / n
			var mid := (a0 + a1) * 0.5
			var half := rr * (a1 - a0) * 0.5
			var sd := hash(["berge", str(rm["id"]), i])
			if Paint.hk(mid) > 0.04:
				_add(Paint.wall_pt(rm, mid, 0.2), {"f": "paroi", "rm": rm, "a0": a0, "a1": a1, "half": half, "seed": sd})
			_add(Paint.wall_pt(rm, mid, 0.0, -12.0), {"f": "laisse", "rm": rm, "a0": a0, "a1": a1, "half": half, "seed": sd + 1})
	for sp in _seeps:
		_add(Paint.wall_pt(sp[0], sp[1], 0.5), {"f": "suintement", "rm": sp[0], "a": sp[1], "half": 20.0})
	for co in g["corridors"]:
		var cl: Array = Paint.clipped(co)
		var len: float = cl[0].distance_to(cl[1])
		var n := maxi(1, int(len / 200.0))
		for w in Paint.corridor_walls(co):
			for i in n:
				var u0 := float(i) / n
				var u1 := float(i + 1) / n
				var p: Vector2 = w[0].lerp(w[1], (u0 + u1) * 0.5)
				_add(p, {"f": "paroi_couloir", "w": w, "u0": u0, "u1": u1, "half": len / n * 0.5, "seed": hash(["berge_c", int(p.x), int(p.y)])})
		var side: Vector2 = (cl[1] - cl[0]).normalized().orthogonal()
		var hw := float(co["w"]) * 0.5 - 10.0
		for sg: float in [1.0, -1.0]:
			for i in n:
				var p0: Vector2 = cl[0].lerp(cl[1], float(i) / n) + side * hw * sg
				var p1: Vector2 = cl[0].lerp(cl[1], float(i + 1) / n) + side * hw * sg
				_add((p0 + p1) * 0.5, {"f": "laisse_couloir", "p0": p0, "p1": p1, "s": -side * sg, "half": len / n * 0.5, "seed": hash(["laisse_c", int(p0.x), int(p0.y)])})


## Ligne en tirets irréguliers (laisse, sel) le long de pts (fermée).
func _dashes(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float, rng: RandomNumberGenerator) -> void:
	var i := 0
	var n := pts.size()
	while i < n:
		var l := rng.randi_range(2, 5)
		var seg := PackedVector2Array()
		for k in l + 1:
			seg.append(pts[(i + k) % n])
		ci.draw_polyline(seg, col, w, true)
		i += l + rng.randi_range(1, 2)


## Paroi nord d'une chambre, de a0 à a1 : bande mouillée sous la marée haute, trois marques de marée
## (sel pâle), suintements qui descendent de la lèvre, algues qui pendent de la marque haute.
func _bank_wall(ci: CanvasItem, rm: Dictionary, a0: float, a1: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var steps := 14
	var marks := [0.1, 0.19, 0.3]
	var foot := PackedVector2Array()
	var top := PackedVector2Array()
	for j in steps + 1:
		var a := lerpf(a0, a1, float(j) / steps)
		foot.append(Paint.wall_pt(rm, a, 0.0, -2.0))
		top.append(Paint.wall_pt(rm, a, marks[2], 3.0 * O.wave(a * 9.0, 4.0)))
	var band := foot.duplicate()
	top.reverse()
	band.append_array(top)
	O.poly(ci, band, Color(_pal("mouille"), 0.45))
	for m in 3:
		var f: float = marks[m]
		var pts := PackedVector2Array()
		for j in steps + 1:
			var a := lerpf(a0, a1, float(j) / steps)
			pts.append(Paint.wall_pt(rm, a, f, 3.0 * O.wave(a * 9.0 + m, 4.0 + m)))
		_dashes(ci, pts, Color(_pal("laisse"), 0.55 - 0.13 * m), 1.6 - 0.3 * m, rng)
	# Algues pendues à la marque haute (au nord seulement, où la paroi se voit).
	for j in steps:
		var a := lerpf(a0, a1, (j + rng.randf()) / steps)
		if Paint.hk(a) < 0.3 or rng.randf() < 0.45:
			continue
		var q := Paint.wall_pt(rm, a, marks[2], 3.0 * O.wave(a * 9.0, 4.0))
		var l := rng.randf_range(8.0, 22.0) * Paint.hk(a)
		O.brush(ci, O.curve(q, q + Vector2(rng.randf_range(-3, 3), l * 0.5), q + Vector2(rng.randf_range(-4, 4), l), 5), 2.0, _pal("algue").lerp(_pal("mousse"), rng.randf() * 0.4), 0.0, 1.0)
	# Moules accrochées au pied, en grappes.
	for j in 2:
		var a := lerpf(a0, a1, rng.randf())
		var q := Paint.wall_pt(rm, a, rng.randf_range(0.02, 0.07))
		for k in rng.randi_range(2, 4):
			var qq := q + Vector2(rng.randf_range(-6, 6), rng.randf_range(-2, 2))
			O.part(ci, Ink.oval(qq, 2.8, 1.6, 10, rng.randf_range(-0.6, 0.6)), {"ombre": _pal("trait"), "clair": _pal("eau_fond").lerp(_pal("roche"), 0.3), "reflet": _pal("eau_reflet")}, 0.6)
	# Stalactites qui pendent de la lèvre (au nord), une perle d'eau au bout.
	for j in 3:
		var a := lerpf(a0, a1, rng.randf())
		if Paint.hk(a) < 0.45 or rng.randf() < 0.35:
			continue
		var q := Paint.wall_pt(rm, a, 0.97)
		var l := rng.randf_range(10.0, 26.0) * Paint.hk(a)
		var w := rng.randf_range(3.0, 5.5)
		O.part(ci, PackedVector2Array([q + Vector2(-w, 0), q + Vector2(w, 0), q + Vector2(w * 0.15, l), q + Vector2(-w * 0.1, l * 0.9)]), {"ombre": _pal("strate_bas"), "clair": _pal("strate_haut").lightened(0.15), "reflet": _pal("pale")}, 0.9)
		ci.draw_circle(q + Vector2(0.0, l + 1.5), 1.3, Color(_pal("eau_reflet"), 0.7))
	# Vers luisants pris dans la paroi, en haut, là où la marée ne monte pas : points bleutés.
	for j in rng.randi_range(0, 5):
		var a := lerpf(a0, a1, rng.randf())
		if Paint.hk(a) < 0.4:
			continue
		var q := Paint.wall_pt(rm, a, rng.randf_range(0.45, 0.85))
		ci.draw_circle(q, 3.2, Color(_pal("champi_lueur"), 0.12))
		ci.draw_circle(q, 1.0, Color(_pal("champi_lueur"), 0.85))


## Suintements de la paroi nord : [chambre, angle], tirés de la graine de chaque chambre (les deux
## couches les retrouvent : le filet est cuit dessous, les gouttes tombent au-dessus).
func _seep_list(map) -> Array:
	var out: Array = []
	for rm in map.rooms:
		if str(rm["kind"]) != "chambre":
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["suintements", str(rm["id"])])
		for i in 3 + int(float(rm["r"]) > 450.0):
			var a := rng.randf_range(-PI + 0.5, -0.5)
			if Paint.hk(a) > 0.35:
				out.append([rm, a])
	return out


## Suintement : un filet d'eau qui descend de la lèvre, tache sombre autour, mousse au pied.
func _seep(ci: CanvasItem, rm: Dictionary, a: float) -> void:
	var pts := PackedVector2Array()
	for k in 9:
		var f := 0.97 - 0.95 * k / 8.0
		pts.append(Paint.wall_pt(rm, a + 0.006 * sin(k * 1.7 + a * 10.0), f))
	O.brush(ci, pts, 9.0, Color(_pal("mouille"), 0.55), 0.5, 0.2)
	O.brush(ci, pts, 2.0, Color(_pal("eau_reflet"), 0.35), 0.3, 0.0)
	var foot := pts[pts.size() - 1]
	O.poly(ci, O.blob(foot + Vector2(0, 2), 16.0, 6.0, a, 0.3, 14), Color(_pal("mousse"), 0.55))
	for k in 5:
		var q := foot + Vector2(-12.0 + 6.0 * k, 1.0 + (k % 2) * 2.0)
		ci.draw_line(q, q + Vector2(0.5, -3.5), Color(_pal("mousse_clair"), 0.8), 1.0, true)


## Pied d'une paroi de chambre (tout autour) : la laisse, deux lignes de sel et d'écume sèche, le bois
## flotté, les coquilles et les feuilles que la marée y a poussés.
func _bank_foot(ci: CanvasItem, rm: Dictionary, a0: float, a1: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var steps := 16
	for m in 2:
		var pts := PackedVector2Array()
		for j in steps + 1:
			var a := lerpf(a0, a1, float(j) / steps)
			pts.append(Paint.wall_pt(rm, a, 0.0, -10.0 - 16.0 * m + 4.0 * O.wave(a * 11.0, 2.0 + m)))
		_dashes(ci, pts, Color(_pal("laisse"), 0.4 - 0.15 * m), 1.4, rng)
	for k in rng.randi_range(2, 4):
		var a := lerpf(a0, a1, rng.randf())
		var q := Paint.wall_pt(rm, a, 0.0, -rng.randf_range(8.0, 26.0))
		if law.ground(q) > 0.6:
			continue
		var roll := rng.randf()
		if roll < 0.3:
			_twig(ci, q, rng.randf_range(18.0, 34.0), a + PI * 0.5 + rng.randf_range(-0.3, 0.3), rng.randf() * 9.0)
		elif roll < 0.65:
			_shell(ci, q, rng.randf_range(3.5, 5.0), rng.randf() * TAU)
		else:
			O.pebble(ci, q, rng.randf_range(3.0, 6.0), _stone(), rng.randf() * 9.0)


## Paroi nord d'un couloir, de u0 à u1 de sa longueur : bande mouillée, marques de marée.
func _corridor_wall(ci: CanvasItem, w: Array, u0: float, u1: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var p0: Vector2 = w[0].lerp(w[1], u0)
	var p1: Vector2 = w[0].lerp(w[1], u1)
	var sd: Vector2 = w[2]
	var h: float = w[3]
	var up := func(f: float) -> Vector2: return Vector2(0.0, -h * f) + sd * Paint.T * f
	O.poly(ci, PackedVector2Array([p0, p1, p1 + up.call(0.3), p0 + up.call(0.3)]), Color(_pal("mouille"), 0.45))
	for m in 3:
		var f: float = [0.1, 0.19, 0.3][m]
		var pts := PackedVector2Array()
		for j in 11:
			var u := float(j) / 10.0
			pts.append(p0.lerp(p1, u) + up.call(f) + Vector2(0, 2.0 * O.wave(u * 12.0 + m, 3.0)))
		_dashes(ci, pts, Color(_pal("laisse"), 0.5 - 0.13 * m), 1.5 - 0.3 * m, rng)
	for j in 6:
		if rng.randf() < 0.5:
			continue
		var q: Vector2 = p0.lerp(p1, rng.randf()) + up.call(0.3)
		var l := rng.randf_range(6.0, 16.0)
		O.brush(ci, O.curve(q, q + Vector2(2, l * 0.5), q + Vector2(-1, l), 4), 1.8, _pal("algue"), 0.0, 1.0)


## Pied d'un côté de couloir : laisse en tirets, quelques débris.
func _corridor_foot(ci: CanvasItem, p0: Vector2, p1: Vector2, inward: Vector2, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	for j in 13:
		var u := float(j) / 12.0
		pts.append(p0.lerp(p1, u) + inward * (4.0 * O.wave(u * 10.0, 1.0)))
	_dashes(ci, pts, Color(_pal("laisse"), 0.35), 1.3, rng)
	if rng.randf() < 0.6:
		var q := p0.lerp(p1, rng.randf()) + inward * rng.randf_range(4.0, 14.0)
		if law.ground(q) <= 0.6:
			if rng.randf() < 0.6:
				_shell(ci, q, rng.randf_range(3.5, 5.0), rng.randf() * TAU)
			else:
				_twig(ci, q, rng.randf_range(14.0, 26.0), (p1 - p0).angle(), rng.randf() * 9.0)


## Prisme de basalte à six pans vu de trois quarts : la tête claire (hexagone aplati), les pans de devant
## plus sombres sur une hauteur h. Les orgues (tall) sortent de l'eau ; les dalles sont à fleur de lit.
func _hex_prism(ci: CanvasItem, p: Vector2, r: float, h: float, rot: float) -> void:
	var tp := PackedVector2Array()
	for k in 6:
		tp.append(p + Vector2.from_angle(rot + TAU * k / 6.0) * r * Vector2(1.0, 0.62))
	if h > 0.5:
		# Pans visibles : ceux dont le bord est au sud.
		for k in 6:
			var a: Vector2 = tp[k]
			var b: Vector2 = tp[(k + 1) % 6]
			if (a.y + b.y) * 0.5 < p.y - 0.5:
				continue
			var face := PackedVector2Array([a, b, b + Vector2(0, h), a + Vector2(0, h)])
			var lit := 0.5 + 0.5 * Vector2(b - a).normalized().dot(Vector2(0.55, -0.83).orthogonal())
			O.poly(ci, face, _pal("basalte").darkened(0.45 - 0.3 * lit))
			ci.draw_polyline(PackedVector2Array([a, a + Vector2(0, h)]), Color(_pal("trait"), 0.7), 1.0, true)
	O.part(ci, tp, {"ombre": _pal("basalte"), "clair": _pal("basalte_clair"), "reflet": _pal("pale")}, 1.1, 1.0, 0.3)


## Grappe de prismes de basalte (planche D) : n prismes serrés, dessinés du nord au sud ; tall : orgue
## qui sort de l'eau (ombre portée, cernes), sinon dalles à fleur (mousse sur une tête).
func _organ(ci: CanvasItem, c: Vector2, r: float, n: int, seed: int, tall: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cells: Array = []
	var rot := rng.randf() * PI
	for i in n:
		var a := TAU * i / maxf(n - 1, 1) + rng.randf_range(-0.3, 0.3)
		var q := c if i == 0 else c + Vector2.from_angle(a) * r * 1.75 * Vector2(1.0, 0.62)
		var h := (rng.randf_range(1.2, 3.4) * r if tall else rng.randf_range(2.0, 5.0)) * (1.25 if i == 0 else 1.0)
		cells.append([q, h])
	cells.sort_custom(func(x, y): return x[0].y < y[0].y)
	if tall:
		O.cast_shadow(ci, c, r * 4.0, r * 3.0, 0.26)
		for k in 2:
			ci.draw_arc(c + Vector2(0, r * 0.9), r * (2.4 + 0.5 * k), PI * 0.05, PI * 0.95, 18, Color(_pal("eau_reflet"), 0.3 - 0.1 * k), 1.2, true)
	for cell in cells:
		var top: Vector2 = cell[0] - Vector2(0, cell[1])
		_hex_prism(ci, top, r * rng.randf_range(0.85, 1.05), cell[1], rot + rng.randf_range(-0.15, 0.15))
		if not tall and rng.randf() < 0.35:
			O.poly(ci, O.blob(top + Vector2(rng.randf_range(-2, 2), -1), r * 0.45, r * 0.25, rng.randf() * 9.0, 0.3, 10), Color(_pal("mousse_clair"), 0.8))
	if tall:
		var hi: Vector2 = cells[0][0] - Vector2(0, cells[0][1])
		ci.draw_circle(hi + Vector2(-r * 0.3, -r * 0.1), 1.5, Color(_pal("lueur"), 0.6))


## Escargot d'eau : coquille en spirale, corps pâle.
func _snail(ci: CanvasItem, p: Vector2, s: float, left: bool) -> void:
	var dir := -1.0 if left else 1.0
	O.brush(ci, PackedVector2Array([p + Vector2(-s * 1.2 * dir, s * 0.5), p + Vector2(s * 1.4 * dir, s * 0.6)]), s * 0.7, _pal("pale").darkened(0.3), 0.3, 0.6)
	O.part(ci, Ink.oval(p, s, s * 0.85, 12), {"ombre": _pal("racine"), "clair": _pal("racine_clair"), "reflet": _pal("pale")}, 0.7)
	ci.draw_arc(p + Vector2(s * 0.15 * dir, 0), s * 0.5, 0.0, TAU * 0.8, 10, Color(_pal("trait"), 0.6), 0.8, true)


# --- Objets des chambres (la région de surface, noyée) ---

func _region_object(ci: CanvasItem, region: String, s: Dictionary, seed: int) -> void:
	var c: Vector2 = s["pos"]
	var r: float = s["r"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	match region:
		"ronce":
			_ronce_arches(ci, c, r, rng)
		"racine":
			_stump(ci, c, r, rng)
		"spore":
			_drowned_caps(ci, c, r, rng)
		"seve":
			_cattails(ci, c, r, rng)
		"vent":
			_stones(ci, c, r, rng)
		"aube":
			_crystals(ci, c, r, rng)


## Ronce : grands arceaux de ronce noyés qui enjambent l'île, épines, feuilles sombres, mûres sèches.
func _ronce_arches(ci: CanvasItem, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var stem := Art.ec("saignement", "sombre").lerp(_pal("racine"), 0.35)
	var stem_lit := Art.ec("saignement", "couleur").lerp(_pal("racine_clair"), 0.5)
	var thorn := Art.ec("epine", "sombre")
	var leaf := _pal("mousse").darkened(0.35).lerp(Art.ec("saignement", "sombre"), 0.25)
	for i in 5:
		var a := rng.randf_range(-PI, PI)
		var base := c + Vector2.from_angle(a) * r * rng.randf_range(0.1, 0.8) * Vector2(1.0, 0.8)
		var span := rng.randf_range(70.0, 125.0)
		var d := Vector2.from_angle(rng.randf_range(-0.6, 0.6) + (PI if i % 2 == 1 else 0.0))
		var end := base + d * span
		var top := base.lerp(end, 0.5) + Vector2(0, -span * rng.randf_range(0.55, 0.85))
		var arc := O.curve(base, top, end, 16)
		O.cast_shadow(ci, base.lerp(end, 0.5), span, 4.0, 0.22)
		O.brush(ci, arc, 8.5, _pal("trait"), 0.08, 0.3)
		O.brush(ci, arc, 6.0, stem, 0.08, 0.3)
		var lit := PackedVector2Array()
		for q in arc:
			lit.append(q + Vector2(-1.2, -1.5))
		O.brush(ci, lit, 1.8, stem_lit, 0.3, 0.4)
		for k in range(1, arc.size() - 1):
			var tg := (arc[k + 1] - arc[k - 1]).normalized()
			var out := tg.orthogonal() * (1.0 if k % 2 == 1 else -1.0)
			ci.draw_colored_polygon(PackedVector2Array([arc[k] - tg * 2.4, arc[k] + out * 7.5 + tg * 2.5, arc[k] + tg * 2.4]), thorn)
			if k % 5 == 2:
				var lp := arc[k] + out * 4.0
				var lpts := PackedVector2Array([lp, lp + out.rotated(0.5) * 9.0 + tg * 4.0, lp + out * 15.0, lp + out.rotated(-0.5) * 9.0 - tg * 2.0])
				O.part(ci, lpts, {"ombre": leaf, "clair": leaf.lightened(0.18), "reflet": _pal("mousse_clair")}, 0.8)
				ci.draw_line(lp, lp + out * 13.0, Color(_pal("trait"), 0.5), 0.8, true)
		if rng.randf() < 0.7:
			var b := arc[rng.randi_range(4, arc.size() - 5)]
			for j in 3:
				Art.volume_circle(ci, b + Vector2(j * 3.5 - 3.5, 6.0 + (j % 2) * 3.0), 2.8, Art.ec("saignement", "couleur").darkened(0.35))


## Racine : vieille souche à cernes, racines qui rampent vers l'eau.
func _stump(ci: CanvasItem, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var p := c + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.1)) * r
	var sr := r * 0.42
	O.cast_shadow(ci, p, sr * 2.0, sr * 1.4, 0.35)
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.2, 0.2)
		var to := p + Vector2.from_angle(a) * (r * rng.randf_range(0.85, 1.1)) * Vector2(1.0, 0.8)
		var pts := O.curve(p + Vector2.from_angle(a) * sr * 0.7, p.lerp(to, 0.5) + Vector2(0, 8), to, 8)
		O.brush(ci, pts, 12.0, _pal("trait"), 0.0, 1.0)
		O.brush(ci, pts, 9.0, _pal("racine"), 0.0, 1.0)
	var side := PackedVector2Array()
	for i in 20:
		var a := PI * i / 19.0
		side.append(p + Vector2(cos(a) * sr, sin(a) * sr * 0.5 + 2.0))
	for i in 20:
		var a := PI - PI * i / 19.0
		side.append(p + Vector2(cos(a) * sr, sin(a) * sr * 0.5 - sr * 0.9))
	O.part(ci, side, {"ombre": _pal("racine"), "clair": _pal("racine_clair"), "reflet": _pal("pale")}, 1.6)
	var top := p + Vector2(0, -sr * 0.9)
	O.part(ci, Ink.oval(top, sr, sr * 0.5, 30), {"ombre": _pal("racine_clair").darkened(0.1), "clair": _pal("pale").darkened(0.3), "reflet": _pal("pale")}, 1.4)
	for k in 4:
		var u := (k + 1) / 5.0
		ci.draw_arc(top, sr * u, 0.0, TAU, 28, Color(_pal("racine"), 0.65), 1.0, true)
	# Mousse sur la souche.
	O.poly(ci, O.blob(top + Vector2(-sr * 0.4, -sr * 0.12), sr * 0.4, sr * 0.2, top.x, 0.3, 16), _pal("mousse"))


## Spore : amanites noyées, chapeaux pâles tachés, à demi couchées.
func _drowned_caps(ci: CanvasItem, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var tint := Art.ec("poison", "couleur").lerp(_pal("pale"), 0.55)
	for i in 5:
		var p := c + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.0, 0.7) * Vector2(1.0, 0.8)
		var s := rng.randf_range(10.0, 22.0) * (1.4 if i == 0 else 1.0)
		O.cast_shadow(ci, p, s * 1.6, s * 1.6, 0.3)
		var lean := rng.randf_range(-0.4, 0.4)
		var head := p + Vector2(lean * s, -s * 1.5)
		O.brush(ci, PackedVector2Array([p, p.lerp(head, 0.5), head]), s * 0.42, _pal("trait"), 0.0, 0.0)
		O.brush(ci, PackedVector2Array([p, p.lerp(head, 0.5), head]), s * 0.34, _pal("pale").darkened(0.15), 0.0, 0.0)
		var cap := PackedVector2Array()
		for k in 16:
			var a := PI + PI * k / 15.0
			cap.append(head + Vector2(cos(a) * s * 1.2, sin(a) * s * 0.75))
		cap.append(head + Vector2(s * 1.1, s * 0.12))
		cap.append(head + Vector2(-s * 1.1, s * 0.12))
		O.part(ci, cap, {"ombre": tint.darkened(0.35), "clair": tint, "reflet": Color.WHITE}, 1.5)
		for k in 4:
			ci.draw_circle(head + Vector2(rng.randf_range(-0.8, 0.8) * s, -rng.randf_range(0.15, 0.6) * s), s * rng.randf_range(0.08, 0.14), Color(_pal("pale"), 0.9))
		# Lames sous le chapeau.
		for k in 5:
			var x := (k - 2) / 2.5 * s * 0.9
			ci.draw_line(head + Vector2(x, s * 0.08), head + Vector2(x * 0.4, s * 0.3), Color(_pal("trait"), 0.5), 1.0, true)


## Sève : massettes et nénuphars pâles, comme l'étang du Saule, sous terre.
func _cattails(ci: CanvasItem, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	for i in 5:
		var p := c + Vector2.from_angle(rng.randf() * TAU) * (r + rng.randf_range(10.0, 50.0)) * Vector2(1.0, 0.8)
		var s := rng.randf_range(9.0, 15.0)
		O.part(ci, O.blob(p, s, s * 0.6, p.x, 0.08, 18), {"ombre": _pal("algue"), "clair": _pal("mousse"), "reflet": _pal("mousse_clair")}, 1.0)
		ci.draw_line(p, p + Vector2(s, -s * 0.2), _pal("trait"), 1.2, true)
		if rng.randf() < 0.5:
			O.flower(ci, p + Vector2(-s * 0.2, -s * 0.2), s * 0.45, _pal("pale"), Art.ec("seve", "clair"), rng.randf() * TAU)
	for i in 3:
		var b := c + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.2, 0.7) * Vector2(1.0, 0.8)
		for k in 4:
			var bb := b + Vector2(k * 5.0 - 8.0, rng.randf_range(-2.0, 2.0))
			var h := rng.randf_range(34.0, 52.0)
			var tip := bb + Vector2(rng.randf_range(-6.0, 6.0), -h)
			O.brush(ci, PackedVector2Array([bb, bb.lerp(tip, 0.5), tip]), 2.0, _pal("mousse").lerp(_pal("pale"), 0.3), 1.0, 0.2)
			if k % 2 == 0:
				var head := bb.lerp(tip, 0.78)
				O.part(ci, Ink.oval(head, 3.2, 8.0, 12), {"ombre": _pal("racine").darkened(0.2), "clair": _pal("racine_clair"), "reflet": _pal("pale")}, 1.0)


## Vent : deux pierres levées à demi noyées, lichen, une plume pâle.
func _stones(ci: CanvasItem, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	for i in 2:
		var p := c + Vector2((i * 2 - 1) * r * 0.35, rng.randf_range(-0.2, 0.2) * r)
		var w := rng.randf_range(16.0, 22.0)
		var h := rng.randf_range(48.0, 66.0) * (1.0 - 0.25 * i)
		var lean := rng.randf_range(-0.25, 0.25)
		O.cast_shadow(ci, p, w * 2.0, h, 0.35)
		var body := PackedVector2Array([p + Vector2(-w, 0), p + Vector2(-w * 0.9 + lean * h * 0.5, -h * 0.6), p + Vector2(-w * 0.4 + lean * h, -h),
			p + Vector2(w * 0.5 + lean * h, -h * 0.95), p + Vector2(w * 0.95 + lean * h * 0.5, -h * 0.5), p + Vector2(w, 0), p + Vector2(0, w * 0.3)])
		O.part(ci, body, _stone(), 1.8)
		for k in 3:
			var q := p + Vector2(rng.randf_range(-0.6, 0.5) * w + lean * h * 0.5, -h * rng.randf_range(0.25, 0.8))
			O.poly(ci, O.blob(q, rng.randf_range(3.0, 6.0), rng.randf_range(2.0, 3.5), q.x, 0.3, 10), Color(Art.ec("cendre", "clair").lerp(_pal("mousse_clair"), 0.5), 0.8))
	var f := c + Vector2(rng.randf_range(-0.3, 0.3), 0.35) * r
	var fd := Vector2.from_angle(rng.randf_range(-0.6, 0.6))
	O.part(ci, PackedVector2Array([f, f + fd * 10.0 + fd.orthogonal() * 4.0, f + fd * 22.0, f + fd * 10.0 - fd.orthogonal() * 3.0]), {"ombre": _pal("pale").darkened(0.3), "clair": _pal("pale"), "reflet": Color.WHITE}, 0.8)


## Aube : cristaux de verre qui renvoient la lumière du puits.
func _crystals(ci: CanvasItem, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var glass := Art.ec("lumiere", "clair").lerp(_pal("eau_reflet"), 0.6)
	for i in 6:
		var p := c + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.0, 0.6) * Vector2(1.0, 0.8)
		var w := rng.randf_range(6.0, 11.0)
		var h := rng.randf_range(24.0, 46.0) * (1.5 if i == 0 else 1.0)
		var d := Vector2(rng.randf_range(-0.4, 0.4), -1.0).normalized()
		var n := d.orthogonal()
		var tip := p + d * h
		O.cast_shadow(ci, p, w * 2.0, h * 0.6, 0.25)
		var body := PackedVector2Array([p - n * w, p - n * w + d * h * 0.75, tip, p + n * w + d * h * 0.75, p + n * w])
		O.part(ci, body, {"ombre": glass.darkened(0.45), "clair": glass, "reflet": Color.WHITE}, 1.2)
		ci.draw_line(p + d * h * 0.1, tip, Color(Color.WHITE, 0.5), 1.0, true)
		ci.draw_circle(tip, 2.0, Color(Color.WHITE, 0.8))
	ci.draw_circle(c, r * 0.6, Color(Art.ec("lumiere", "clair"), 0.05))


## Rais de lumière (planche D) : dans chaque chambre, un ou deux rais tombent d'une fente du plafond, en
## biais comme la lumière commune (d'en haut à gauche), sur la grande île ou sur l'eau ; fondus en haut,
## une tache claire là où ils touchent. Fixes : un seul dessin, quelques polygones transparents.
func _rays_of(rm: Dictionary) -> Array:
	var dir := -Art.LUMIERE_DIR.normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["nappe_rais", str(rm["id"])])
	var targets: Array = []
	for sh in law.shapes:
		if sh["kind"] == "ilot" and sh.get("main", false) and str(sh["room"]) == str(rm["id"]):
			targets.append(sh["pos"] + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.2, 0.2)) * sh["r"])
	var extra := Vector2.from_angle(rng.randf() * TAU) * float(rm["r"]) * rng.randf_range(0.35, 0.6)
	targets.append(rm["pos"] + extra)
	var out: Array = []
	for i in targets.size():
		var foot: Vector2 = targets[i]
		var wb := rng.randf_range(70.0, 110.0) * (1.0 if i == 0 else 0.7)
		var len := rng.randf_range(520.0, 680.0)
		out.append({"top": foot - dir * len, "foot": foot, "wt": wb * 0.3, "wb": wb, "k": 1.0 if i == 0 else 0.7})
	return out


func _draw_rays(rn: Node2D, rays: Array) -> void:
	var glow := _pal("lueur")
	for ry in rays:
		var top: Vector2 = ry["top"]
		var foot: Vector2 = ry["foot"]
		var wt: float = ry["wt"]
		var wb: float = ry["wb"]
		var k: float = ry["k"]
		var side := (foot - top).normalized().orthogonal()
		for layer in 2:
			var f := 1.0 - 0.4 * layer
			var a := 0.09 * k
			var pts := PackedVector2Array([top - side * wt * f, top + side * wt * f, foot + side * wb * f, foot - side * wb * f])
			var cols := PackedColorArray([Color(glow, 0.0), Color(glow, 0.0), Color(glow, a), Color(glow, a)])
			rn.draw_polygon(pts, cols)
		# La tache où le rai touche, et deux bords plus nets (traits du rai, comme sur la planche).
		O.poly(rn, O.blob(foot, wb * 1.05, wb * 0.5, foot.x * 0.01, 0.1, 24), Color(glow, 0.09 * k))
		for sg: float in [-1.0, 1.0]:
			var e0 := top + side * wt * 0.9 * sg
			var e1 := foot + side * wb * 0.9 * sg
			rn.draw_polyline_colors(PackedVector2Array([e0, e0.lerp(e1, 0.6), e1]), PackedColorArray([Color(glow, 0.0), Color(glow, 0.08 * k), Color(glow, 0.12 * k)]), 1.4, true)


# --- Vie (redessinée près du héros) ---

func _process(delta: float) -> void:
	t += delta
	if law == null or law.map == null or law.map.main == null or law.map.main.player == null:
		return
	var p: Vector2 = law.map.main.player.position
	if not law.map.holds(p):
		return
	if under:
		_step_fish(delta, p)
		_step_shadows(delta, p)
		_step_bubbles(delta, p)
	else:
		_step_motes(delta, p)
		_step_striders(delta, p)
		_step_drips(delta, p)
		_step_specks(delta, p)
		_step_moths(delta, p)
		# Les rais respirent (modulate seul : rien n'est redessiné).
		for rn in _ray_nodes:
			rn.modulate.a = 0.8 + 0.2 * sin(t * 0.45 + float(rn.get_meta("ph")))
	_life.queue_redraw()


func _step_fish(delta: float, p: Vector2) -> void:
	var rng := _rng
	while _fish.size() < FISH:
		_fish.append({"pos": p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(200.0, 600.0), "dir": Vector2.RIGHT, "goal": Vector2.ZERO, "s": rng.randf_range(0.8, 1.3), "ph": rng.randf() * TAU, "k": 0.0})
	for f in _fish:
		if f["pos"].distance_to(p) > 900.0:
			f["pos"] = p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(300.0, 600.0)
			f["k"] = 0.0
		var wet: bool = law.depth(f["pos"]) > 0.05
		f["k"] = move_toward(f["k"], 1.0 if wet else 0.0, delta * 1.5)
		if f["goal"] == Vector2.ZERO or f["pos"].distance_to(f["goal"]) < 20.0 or not wet:
			f["goal"] = f["pos"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, 220.0)
			if law.depth(f["goal"]) <= 0.05:
				f["goal"] = f["pos"] - f["dir"] * 120.0
		# Fuit le héros qui s'approche.
		var away: Vector2 = f["pos"] - p
		var want: Vector2 = (f["goal"] - f["pos"]).normalized()
		if away.length() < 110.0:
			want = away.normalized()
		f["dir"] = f["dir"].slerp(want, clampf(delta * 2.5, 0.0, 1.0)).normalized()
		var sp := 55.0 if away.length() > 110.0 else 160.0
		f["pos"] += f["dir"] * sp * f["s"] * delta
		f["ph"] += delta * (6.0 if away.length() > 110.0 else 14.0)


## Ombres de grands poissons sous la surface, dans l'eau profonde seulement : elles dérivent lentement ;
## le héros qui approche (ou s'élance) les fait fuir d'un coup de queue, et elles plongent hors de vue.
func _step_shadows(delta: float, p: Vector2) -> void:
	var rng := _rng_shadow
	var dashing: bool = law.map.main.player.get("dash_time") != null and law.map.main.player.dash_time > 0.0
	while _shadows.size() < SHADOWS:
		_shadows.append({"pos": Vector2.INF, "dir": Vector2.RIGHT, "goal": Vector2.ZERO, "s": rng.randf_range(0.9, 1.4), "ph": rng.randf() * TAU, "k": 0.0, "flee": 0.0})
	for f in _shadows:
		if f["pos"] == Vector2.INF or f["pos"].distance_to(p) > 1000.0 or (f["flee"] > 0.0 and f["k"] <= 0.01):
			# Réapparaît loin du héros, dans l'eau profonde (sinon attend).
			var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(380.0, 760.0)
			f["pos"] = q if law.depth(q) > 0.3 else Vector2.INF
			f["k"] = 0.0
			f["flee"] = 0.0
			f["goal"] = Vector2.ZERO
			if f["pos"] == Vector2.INF:
				continue
		var deep: bool = law.depth(f["pos"]) > 0.25
		var away: Vector2 = f["pos"] - p
		if f["flee"] <= 0.0 and (away.length() < 230.0 or (dashing and away.length() < 340.0)):
			f["flee"] = 1.0
			law.add_ripple(f["pos"], 0.5)
		if f["flee"] > 0.0:
			f["dir"] = f["dir"].slerp(away.normalized(), clampf(delta * 6.0, 0.0, 1.0)).normalized()
			f["pos"] += f["dir"] * 230.0 * delta
			f["k"] = move_toward(f["k"], 0.0, delta * 1.4)
			f["ph"] += delta * 16.0
			continue
		f["k"] = move_toward(f["k"], 1.0 if deep else 0.0, delta * 0.6)
		if f["goal"] == Vector2.ZERO or f["pos"].distance_to(f["goal"]) < 30.0 or law.depth(f["goal"]) <= 0.25:
			f["goal"] = f["pos"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(120.0, 300.0)
		f["dir"] = f["dir"].slerp((f["goal"] - f["pos"]).normalized(), clampf(delta * 0.8, 0.0, 1.0)).normalized()
		f["pos"] += f["dir"] * 26.0 * f["s"] * delta
		f["ph"] += delta * 2.5


func _step_motes(delta: float, p: Vector2) -> void:
	var rng := _rng
	while _motes.size() < MOTES:
		_motes.append({"pos": p + Vector2(rng.randf_range(-700.0, 700.0), rng.randf_range(-420.0, 420.0)), "v": Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-14.0, -4.0)), "ph": rng.randf() * TAU})
	for m in _motes:
		m["pos"] += (m["v"] + Vector2(sin(t * 0.7 + m["ph"]) * 8.0, 0.0)) * delta
		var off: Vector2 = m["pos"] - p
		if absf(off.x) > 760.0 or absf(off.y) > 460.0:
			m["pos"] = p + Vector2(rng.randf_range(-700.0, 700.0), rng.randf_range(-420.0, 420.0))


func _draw_life() -> void:
	if under:
		for f in _shadows:
			if f["pos"] != Vector2.INF and f["k"] > 0.02:
				_draw_shadow(_life, f)
		for f in _fish:
			if f["k"] > 0.02:
				_draw_fish(_life, f)
		_draw_bubbles(_life)
	else:
		var glow := _pal("lueur")
		for m in _motes:
			var a := 0.35 + 0.35 * sin(t * 1.3 + m["ph"])
			_life.draw_circle(m["pos"], 5.0, Color(glow, 0.06 * a))
			_life.draw_circle(m["pos"], 1.6, Color(glow, 0.8 * a))
		for sp in _specks:
			var a2: float = sp["k"] * (0.5 + 0.5 * sin(t * 2.1 + sp["ph"]))
			_life.draw_circle(sp["pos"], 1.1, Color(glow, 0.7 * a2))
		_draw_striders(_life)
		_draw_drips(_life)
		_draw_moths(_life)


# --- Vie ajoutée (finitions D3) ---

## Point d'eau libre (assez profonde) au hasard près de p, ou Vector2.INF.
func _water_near(p: Vector2, rx: float, ry: float, rng: RandomNumberGenerator, min_depth := 0.04) -> Vector2:
	for _i in 6:
		var q := p + Vector2(rng.randf_range(-rx, rx), rng.randf_range(-ry, ry))
		if Maree.depth(q) > min_depth:
			return q
	return Vector2.INF


## Patineurs : petites punaises d'eau qui glissent par à-coups sur la surface, s'écartent du héros, et
## laissent deux petits cercles à chaque poussée. Ils quittent l'eau qui se retire.
func _step_striders(delta: float, p: Vector2) -> void:
	var rng := _rng
	while _striders.size() < STRIDERS:
		var q := _water_near(p, 650.0, 380.0, rng)
		_striders.append({"pos": q, "v": Vector2.ZERO, "wait": rng.randf_range(0.0, 1.2), "rings": [], "a": rng.randf() * TAU})
	for st in _striders:
		if st["pos"] == Vector2.INF or (st["pos"] - p).length() > 820.0 or (st["wait"] < 0.05 and Maree.depth(st["pos"]) < 0.01):
			st["pos"] = _water_near(p, 650.0, 380.0, rng)
			st["v"] = Vector2.ZERO
			continue
		st["wait"] -= delta
		var off: Vector2 = st["pos"] - p
		if st["wait"] <= 0.0:
			var dir := Vector2.from_angle(rng.randf() * TAU)
			if off.length() < 120.0:
				dir = off.normalized().rotated(rng.randf_range(-0.6, 0.6))
			st["v"] = dir * rng.randf_range(70.0, 150.0)
			st["a"] = dir.angle()
			st["wait"] = rng.randf_range(0.5, 1.6)
			(st["rings"] as Array).append({"pos": st["pos"], "age": 0.0})
		var nxt: Vector2 = st["pos"] + st["v"] * delta
		if st["v"].length_squared() < 4.0 or Maree.depth(nxt + st["v"].normalized() * 6.0) > 0.01:
			st["pos"] = nxt
		else:
			st["v"] = -st["v"] * 0.5
		st["v"] *= pow(0.04, delta)
		for r in st["rings"]:
			r["age"] += delta
		st["rings"] = (st["rings"] as Array).filter(func(r): return r["age"] < 1.0)


func _draw_striders(ci: CanvasItem) -> void:
	var ink := _pal("trait")
	var glint := _pal("eau_reflet")
	for st in _striders:
		if st["pos"] == Vector2.INF:
			continue
		for r in st["rings"]:
			var k: float = r["age"]
			ci.draw_arc(r["pos"], 3.0 + k * 16.0, 0.0, TAU, 10, Color(glint, 0.35 * (1.0 - k)), 1.0)
		var q: Vector2 = st["pos"]
		var d := Vector2.from_angle(st["a"])
		var n := d.orthogonal()
		# Six pattes fines en étoile, et leurs fossettes sur l'eau.
		var legs := PackedVector2Array()
		for sg: float in [-1.0, 1.0]:
			for leg in 3:
				legs.append(q + d * (1.5 - 1.5 * leg))
				legs.append(q + d * (5.0 - 5.0 * leg) + n * sg * (8.0 if leg == 1 else 6.0))
		ci.draw_multiline(legs, Color(ink, 0.75), 0.8)
		ci.draw_line(q - d * 2.5, q + d * 2.5, Color(ink, 0.95), 2.0)


## Bulles : la vase du lit souffle des chapelets de bulles qui montent, puis crèvent en un cercle.
func _step_bubbles(delta: float, p: Vector2) -> void:
	var rng := _rng
	while _bubbles.size() < BUBBLES:
		var q := _water_near(p, 650.0, 380.0, rng, 0.08)
		_bubbles.append({"pos": q, "age": -rng.randf_range(0.0, 3.0), "n": rng.randi_range(2, 4), "ph": rng.randf() * TAU})
	for b in _bubbles:
		b["age"] += delta
		if b["pos"] == Vector2.INF or b["age"] > 2.4 or (b["pos"] - p).length() > 820.0:
			b["pos"] = _water_near(p, 650.0, 380.0, rng, 0.08)
			b["age"] = -rng.randf_range(0.5, 3.0)


func _draw_bubbles(ci: CanvasItem) -> void:
	var glint := _pal("eau_reflet")
	for b in _bubbles:
		if b["pos"] == Vector2.INF or b["age"] < 0.0:
			continue
		var age: float = b["age"]
		for i in b["n"]:
			var u: float = age - i * 0.35
			if u < 0.0 or u > 1.6:
				continue
			var q: Vector2 = b["pos"] + Vector2(sin(u * 6.0 + b["ph"] + i) * 2.5, -u * 9.0)
			if u < 1.4:
				ci.draw_arc(q, 1.6 + u, 0.0, TAU, 8, Color(glint, 0.6), 0.9)
			else:
				var k: float = (u - 1.4) / 0.2
				ci.draw_arc(q, 3.0 + k * 7.0, 0.0, TAU, 10, Color(glint, 0.4 * (1.0 - k)), 0.9)


## Gouttes : de temps en temps, un suintement proche lâche une goutte qui tombe de la lèvre jusqu'à
## l'eau, avec une ride sur la nappe (Maree.ripple) et une petite couronne.
func _step_drips(delta: float, p: Vector2) -> void:
	_drip_wait -= delta
	if _drip_wait <= 0.0:
		_drip_wait = _rng.randf_range(0.6, 1.6)
		var near: Array = _seeps.filter(func(sp): return (Paint.wall_pt(sp[0], sp[1], 0.0) - p).length() < 760.0)
		if not near.is_empty():
			var sp: Array = near[_rng.randi() % near.size()]
			_drips.append({"from": Paint.wall_pt(sp[0], sp[1], 0.97), "to": Paint.wall_pt(sp[0], sp[1], 0.0, -10.0), "age": 0.0, "hit": false})
	for d in _drips:
		d["age"] += delta
		var fall: float = maxf(0.25, d["from"].distance_to(d["to"]) / 520.0)
		if not d["hit"] and d["age"] > fall:
			d["hit"] = true
			if Maree.depth(d["to"]) > 0.0:
				Maree.ripple(d["to"], 0.45)
	_drips = _drips.filter(func(d): return d["age"] < 1.6)


func _draw_drips(ci: CanvasItem) -> void:
	var glint := _pal("eau_reflet")
	for d in _drips:
		var from: Vector2 = d["from"]
		var to: Vector2 = d["to"]
		var fall: float = maxf(0.25, from.distance_to(to) / 520.0)
		var u: float = d["age"] / fall
		if u < 1.0:
			var q := from.lerp(to, u * u)
			ci.draw_line(q - Vector2(0, 4.0 + 6.0 * u), q, Color(glint, 0.5), 1.4)
			ci.draw_circle(q, 1.6, Color(glint, 0.9))
		else:
			var k: float = clampf((d["age"] - fall) / 0.5, 0.0, 1.0)
			for i in 3:
				var a := -PI * 0.5 + (i - 1) * 0.7
				ci.draw_circle(to + Vector2.from_angle(a) * 8.0 * k + Vector2(0, 10.0 * k * k), 1.2, Color(glint, 0.8 * (1.0 - k)))


## Poussière dans les rais : des grains qui descendent lentement dans la lumière, près du héros.
func _step_specks(delta: float, p: Vector2) -> void:
	var rng := _rng
	if _specks.is_empty():
		for i in SPECKS:
			_specks.append({"pos": Vector2.INF, "ray": null, "u": 0.0, "s": 0.0, "k": 0.0, "ph": rng.randf() * TAU})
	for sp in _specks:
		if sp["ray"] == null or sp["u"] > 1.0:
			sp["ray"] = null
			var near: Array = _ray_data.filter(func(ry): return (ry["foot"] - p).length() < 900.0)
			if near.is_empty():
				sp["pos"] = Vector2.INF
				continue
			sp["ray"] = near[rng.randi() % near.size()]
			sp["u"] = rng.randf_range(0.2, 0.9)
			sp["s"] = rng.randf_range(-0.8, 0.8)
		var ry: Dictionary = sp["ray"]
		sp["u"] += delta * 0.035
		var top: Vector2 = ry["top"]
		var foot: Vector2 = ry["foot"]
		var w: float = lerpf(ry["wt"], ry["wb"], sp["u"])
		var side := (foot - top).normalized().orthogonal()
		sp["pos"] = top.lerp(foot, sp["u"]) + side * w * (sp["s"] + 0.15 * sin(t * 0.6 + sp["ph"]))
		sp["k"] = clampf(minf(sp["u"] - 0.2, 1.0 - sp["u"]) * 6.0, 0.0, 1.0) * ry["k"]


## Papillons de nuit pâles : ils tournent autour des lueurs proches, d'un vol hésitant.
func _step_moths(delta: float, p: Vector2) -> void:
	var rng := _rng
	while _moths.size() < MOTHS:
		_moths.append({"c": Vector2.INF, "pos": Vector2.INF, "ph": rng.randf() * TAU, "r": rng.randf_range(16.0, 30.0)})
	for m in _moths:
		if m["c"] == Vector2.INF or (m["c"] - p).length() > 800.0:
			var near: Array = _glows.filter(func(g): return (g - p).length() < 700.0)
			m["c"] = Vector2.INF if near.is_empty() else near[rng.randi() % near.size()]
			continue
		m["ph"] += delta * (2.2 + 0.8 * sin(t * 0.7 + m["r"]))
		var a: float = m["ph"]
		m["pos"] = m["c"] + Vector2(cos(a) * m["r"], sin(a * 1.3) * m["r"] * 0.5 - 18.0 + 4.0 * sin(a * 3.1))


func _draw_moths(ci: CanvasItem) -> void:
	var pale := _pal("pale")
	for m in _moths:
		if m["pos"] == Vector2.INF:
			continue
		var q: Vector2 = m["pos"]
		var flap := absf(sin(t * 22.0 + m["r"]))
		for sg: float in [-1.0, 1.0]:
			var w := PackedVector2Array([q, q + Vector2(sg * 5.0, -2.5 - 2.0 * flap), q + Vector2(sg * (3.0 + 2.0 * flap), 2.5)])
			ci.draw_colored_polygon(w, Color(pale, 0.85))
		ci.draw_line(q + Vector2(0, -2), q + Vector2(0, 2.5), Color(_pal("trait"), 0.8), 1.2)


## Poisson aveugle des eaux souterraines : corps pâle effilé, queue qui bat, pas d'yeux.
func _draw_fish(ci: CanvasItem, f: Dictionary) -> void:
	var p: Vector2 = f["pos"]
	var d: Vector2 = f["dir"]
	var n := d.orthogonal()
	var s: float = 9.0 * f["s"]
	var sway: float = sin(f["ph"]) * 0.35
	var al: float = f["k"]
	var tail := p - d * s * 1.6 + n * sway * s
	var body := PackedVector2Array([p + d * s * 1.2, p + d * s * 0.4 + n * s * 0.45, tail + n * s * 0.12, tail - n * s * 0.12, p + d * s * 0.4 - n * s * 0.45])
	ci.draw_colored_polygon(body, Color(_pal("pale").darkened(0.1), 0.75 * al))
	var tn := (tail - p).normalized().orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([tail, tail - d * s * 0.7 + tn * s * 0.5, tail - d * s * 0.5, tail - d * s * 0.7 - tn * s * 0.5]), Color(_pal("pale").darkened(0.25), 0.65 * al))
	ci.draw_line(p + d * s * 0.9, tail, Color(_pal("eau_reflet"), 0.4 * al), 1.0, true)


## Ombre d'un grand poisson, sous l'eau : une forme sombre et floue (deux lavis), la queue qui ondule.
func _draw_shadow(ci: CanvasItem, f: Dictionary) -> void:
	var p: Vector2 = f["pos"]
	var d: Vector2 = f["dir"]
	var n := d.orthogonal()
	var s: float = 24.0 * f["s"]
	var sway: float = sin(f["ph"]) * 0.3
	var col := _pal("trait").lerp(_pal("eau_fond"), 0.35)
	for layer in 2:
		var g := 1.0 + 0.25 * (1 - layer)
		var tail := p - d * s * 1.7 + n * sway * s
		var body := PackedVector2Array([p + d * s * 1.1 * g, p + d * s * 0.3 + n * s * 0.42 * g, tail + n * s * 0.1, tail - d * s * 0.55 + n * s * 0.4 * g, tail - d * s * 0.4, tail - d * s * 0.55 - n * s * 0.4 * g, tail - n * s * 0.1, p + d * s * 0.3 - n * s * 0.42 * g])
		ci.draw_colored_polygon(body, Color(col, (0.16 if layer == 0 else 0.3) * f["k"]))
