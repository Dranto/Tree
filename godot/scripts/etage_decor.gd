## Décor commun des chambres d'un étage (jalon 15, tâche N ; enfant d'etage_map.gd) : la terre, les parois
## en strates, les sols et leur matière (world_art/etage_paint.gd), cuits une fois par carreaux autour de
## la caméra ; le décor de la région de chaque chambre (decor_<sorte>.gd et objets de world_art/decor.gd,
## mêmes atlas cuits que la surface : decor_bake.gd), triés en profondeur avec les acteurs ; et ce qui vit :
## lueurs des champignons phosphorescents (sources de la nuit, etage_nuit.gd), spores en suspension.
##
## G (galeries) et T (nappe) ajoutent leurs détails d'étage par-dessus (crochet : extra_paint).
## Sans écran (--headless) : rien n'est cuit ni dessiné, seuls les éléments du décor et les sources de
## lumière sont posés (tests).
extends Node2D

const Paint = preload("res://scripts/world_art/etage_paint.gd")
const Vie = preload("res://scripts/etage_vie.gd")
const GroundLayers = preload("res://scripts/world_bake/ground_layers.gd")
const DecorCompose = preload("res://scripts/world_bake/decor_compose.gd")
const LieuxBake = preload("res://scripts/world_bake/lieux_bake.gd")
const DecorBake = preload("res://scripts/world_bake/decor_bake.gd")
const Abords = preload("res://scripts/world_art/fond_abords.gd")

## Carreaux cuits : côté (px du monde), suréchantillonnage, par image. Tous les carreaux qui touchent un
## creux sont cuits à l'arrivée dans l'étage (les plus proches du héros d'abord) et gardés jusqu'à la
## sortie (~30 Mo pour l'humus) : rien n'est recuit en marchant. Ceux de la terre seule ne sont pas cuits
## (la terre unie d'etage_map.gd).
const TILE := 512
const SS := 2
const TILES_PER_FRAME := 2
## Décor de région par chambre (sortes de DecorCompose.LISIERES) : objets au bord, en grappes, grands.
const PER_ROOM := {"bord": 30, "grappe": 20, "grand": 4}
## Densité du décor de région par palette d'étage (multiplie PER_ROOM ; l'humus : finitions D1).
const DENSITY := {"humus": 1.45}
## Part des places de couloir laissées vides, par palette (défaut 0.35).
const CORRIDOR_SKIP := {"humus": 0.15}
## Couloirs : un élément « bord » de la région voisine tous les CORRIDOR_STEP px, de chaque côté.
const CORRIDOR_STEP := 70.0
## Spores en suspension autour de la caméra.
const MOTES := 46

var map
var g := {}
## Étage monté.
var built := 0
## Carreaux cuits : Vector2i -> ImageTexture ; carreaux en cours.
var tiles := {}
## Carreaux à cuire (ceux qui touchent un creux), du plus proche de l'arrivée au plus loin.
var todo_keys: Array = []
var _busy := false
var _off := false
## Éléments du décor posés dans flora (retirés en quittant l'étage).
var decor: Array = []
## Grappes de champignons phosphorescents (Paint.glow_spots) : sources de lumière.
var glows: Array = []
## Plaques de mousse qui luit (Paint.moss_spots, humus) : sources de lumière plus douces.
var mosses: Array = []
## Braises des veines de la Flétrissure dans les abords du fond (Abords.glows), animées en direct.
var embers: Array = []
## Carreaux des abords loin des creux, cuits à demi-résolution (assombris : rien ne s'y perd).
var half_keys := {}
var t := 0.0
var _motes: Array = []
var _glow_node: Node2D
## Ce qui bouge dans le décor (etage_vie.gd : fils, gouttes, bestioles…).
var vie: Node2D
## Mesures (banc, tests).
var tile_bytes := 0
var bake_usec := 0


func _ready() -> void:
	z_index = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow_node = Glow.new()
	_glow_node.decor = self
	add_child(_glow_node)
	vie = Vie.new()
	vie.decor = self
	add_child(vie)
	_off = DisplayServer.get_name() == "headless"


func _exit_tree() -> void:
	clear()


## Monte le décor de l'étage n (etage_map.build).
func build(n: int) -> void:
	clear()
	built = n
	g = Paint.context(n, map.palette, map.rooms, map.corridors)
	glows = Paint.glow_spots(g) if map.palette == "humus" else []
	mosses = Paint.moss_spots(g) if map.palette == "humus" else []
	vie.build(g, map.palette)
	# Le fond : ses abords cuits dans les mêmes carreaux (world_art/fond_abords.gd), braises des veines.
	embers = []
	if Abords.is_fond(g):
		var full := g.duplicate()
		g["abords"] = func(ci, rect): Abords.paint_tile(ci, rect, full)
		embers = Abords.glows(full)
	_place_decor()
	_plan_tiles()
	var r := RandomNumberGenerator.new()
	r.seed = 77 + n
	_motes.clear()
	for i in MOTES:
		_motes.append([Vector2(r.randf(), r.randf()), r.randf_range(0.6, 1.6), r.randf() * TAU, r.randf_range(0.6, 1.4)])
	queue_redraw()
	_glow_node.queue_redraw()


## Retire tout (quitter l'étage, changer d'étage).
func clear() -> void:
	tiles.clear()
	todo_keys.clear()
	tile_bytes = 0
	var flora = map.main.flora if map != null and map.main != null else null
	for d in decor:
		if is_instance_valid(d):
			if flora != null:
				flora.remove_tree(d)
			else:
				d.queue_free()
	decor.clear()
	if flora != null:
		flora.extra_regions = {}
	glows = []
	mosses = []
	if vie != null:
		vie.clear()
	embers = []
	half_keys.clear()
	built = 0
	queue_redraw()


# --- Décor de région (y trié, atlas de la surface) ---

func _place_decor() -> void:
	var flora = map.main.flora
	if flora == null:
		return
	var regs := {}
	# Un étage qui a son propre décor de chambre (galeries : etage_galeries_chambres.gd) en demande moins
	# à la surface (etages.json › decor_chambres, decor_couloirs).
	var per: Dictionary = Etages.value("decor_chambres", PER_ROOM, built)
	var corridor_k := float(Etages.value("decor_couloirs", 1.0, built))
	for rm in map.rooms:
		var reg := str(rm["region"])
		if reg == "" or not DecorCompose.LISIERES.has(reg):
			continue
		regs[reg] = true
		var lis: Dictionary = DecorCompose.LISIERES[reg]
		var r := RandomNumberGenerator.new()
		r.seed = hash([built, rm["id"], "decor"])
		var placed := []
		for kind in ["grand", "grappe", "bord"]:
			var tries := 0
			var want: int = int(float(per.get(kind, 0)) * float(DENSITY.get(map.palette, 1.0)) * clampf(float(rm["r"]) / 340.0, 0.6, 1.6))
			var got := 0
			while got < want and tries < want * 8:
				tries += 1
				var pick := _pick(lis[kind], r)
				var t = _put(flora, reg, rm, pick, kind, r, placed)
				if t != null:
					got += 1
	# Les couloirs : des objets du bord, des deux côtés, de la région de la chambre la plus proche.
	for co in g["corridors"]:
		var cl: Array = Paint.clipped(co)
		var a: Vector2 = cl[0]
		var b: Vector2 = cl[1]
		var len := a.distance_to(b)
		var n := (b - a).orthogonal().normalized()
		var r := RandomNumberGenerator.new()
		r.seed = hash([built, a, b, "decor"])
		var placed := []
		for i in int(len / CORRIDOR_STEP):
			for side in [-1.0, 1.0]:
				if r.randf() < float(CORRIDOR_SKIP.get(map.palette, 1.0 - 0.65 * corridor_k)):
					continue
				var q := a.lerp(b, (i + r.randf()) * CORRIDOR_STEP / len)
				var reg := Paint.region_near(g, q)
				if not DecorCompose.LISIERES.has(reg):
					continue
				var pick := _pick(DecorCompose.LISIERES[reg]["bord"], r)
				var size := r.randf_range(pick[1], pick[2])
				var foot := DecorCompose.foot_of(pick[0], size)
				var p: Vector2 = q + n * side * (float(co["w"]) * 0.5 - foot * 0.5 - r.randf_range(4.0, 16.0))
				if map.keep_inside(p, 0.0).distance_to(p) > 0.5:
					continue
				_spawn(flora, reg, pick[0], size, p, r, placed, foot)
	flora.extra_regions = regs
	# Les atlas des régions des chambres : demandés tout de suite (pendant le fondu du passage).
	for reg in regs:
		DecorBake.request(reg)


func _pick(list: Array, r: RandomNumberGenerator) -> Array:
	var total := 0.0
	for it in list:
		total += float(it[3])
	var x := r.randf() * total
	for it in list:
		x -= float(it[3])
		if x <= 0.0:
			return it
	return list[-1]


## Pose un élément dans la bande du bord de la chambre (le milieu reste dégagé pour le combat) ; les grands
## au nord, devant la paroi.
func _put(flora, reg: String, rm: Dictionary, pick: Array, kind: String, r: RandomNumberGenerator, placed: Array):
	var sort: String = pick[0]
	var size := r.randf_range(pick[1], pick[2])
	var rr := float(rm["r"])
	var foot := DecorCompose.foot_of(sort, size)
	var a := r.randf_range(-PI + 0.25, -0.25) if kind == "grand" else r.randf() * TAU
	var d := rr - foot * 0.6 - r.randf_range(8.0, 40.0 if kind == "bord" else 90.0)
	if d < rr * 0.58:
		return null
	var p: Vector2 = rm["pos"] + Vector2.from_angle(a) * d * Vector2(1.0, 0.92)
	# Pas devant la bouche d'un couloir (on ne bouche pas les passages).
	for co in map.corridors:
		var q := Geometry2D.get_closest_point_to_segment(p, co["a"], co["b"])
		if p.distance_to(q) < float(co["w"]) * 0.5 + foot * 0.5 + 10.0 and q.distance_to(rm["pos"]) > rr * 0.5:
			return null
	for gl in glows:
		if p.distance_to(gl["pos"]) < foot * 0.5 + 26.0:
			return null
	for m in mosses:
		if p.distance_to(m["pos"]) < foot * 0.5 + float(m["size"]) + 8.0:
			return null
	return _spawn(flora, reg, sort, size, p, r, placed, foot)


func _spawn(flora, reg: String, sort: String, size: float, p: Vector2, r: RandomNumberGenerator, placed: Array, foot: float):
	# Une cuvette de la nappe (relief des données, etage_maree.gd) reste dégagée.
	if Maree.keeps_clear(p, foot * 0.5):
		return null
	for o in placed:
		if p.distance_to(o.position) < (foot + o.get_meta("foot")) * 0.45:
			return null
	var h := DecorCompose.height_of(sort, size)
	var t = DecorCompose._make(sort, reg)
	if t == null:
		return null
	t.position = p
	t.size = size
	t.tree_seed = r.randi()
	if t is DecorCompose.Objet:
		t.flip = r.randf() < 0.5 if sort in ["arbre", "haie"] else false
	t.bake_region = reg
	t.alive = false
	t.sway = float(DecorCompose.SWAY.get(sort.get_slice(":", 1) if ":" in sort else sort, 0.0)) * 0.3
	DecorCompose._tall(t, h)
	# Sous terre : la palette de l'étage (sans redessin : modulate).
	t.modulate = under_tint()
	t.set_meta("foot", foot)
	flora.add_decor(t)
	placed.append(t)
	decor.append(t)
	return t


## Teinte du décor de région sous terre.
func under_tint() -> Color:
	# Une palette d'étage peut donner sa teinte (galeries : le décor prend l'argile rousse).
	if Art.ETAGES.get(map.palette, {}).has("teinte_decor"):
		return Art.etc(map.palette, "teinte_decor")
	var s := Art.etc(map.palette, "lueur")
	return Color(0.72, 0.68, 0.66).lerp(s, 0.18)


# --- Carreaux cuits ---

func tile_rect(key: Vector2i) -> Rect2:
	return Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)


func _process(delta: float) -> void:
	t += delta
	if built <= 0 or map == null or map.main == null or map.main.player == null:
		return
	if not map.holds(map.main.player.position):
		return
	if not _off:
		_request_tiles()
	queue_redraw()


## Tous les carreaux qui touchent un creux, du plus proche de l'arrivée au plus loin.
func _plan_tiles() -> void:
	todo_keys.clear()
	half_keys.clear()
	var half: float = map.extent + 200.0 + (Abords.PORTEE if Abords.is_fond(g) else 0.0)
	var o: Vector2 = map.ORIGIN
	var k0 := Vector2i(floori((o.x - half) / TILE), floori((o.y - half) / TILE))
	var k1 := Vector2i(floori((o.x + half) / TILE), floori((o.y + half) / TILE))
	for y in range(k0.y, k1.y + 1):
		for x in range(k0.x, k1.x + 1):
			var k := Vector2i(x, y)
			if Paint.rect_busy(g, tile_rect(k)):
				todo_keys.append(k)
			elif Abords.wants(g, tile_rect(k)):
				todo_keys.append(k)
				if Abords.is_far(g, tile_rect(k)):
					half_keys[k] = true
	var land: Vector2 = map.landing()
	todo_keys.sort_custom(func(a, b): return tile_rect(a).get_center().distance_squared_to(land) < tile_rect(b).get_center().distance_squared_to(land))


## Carreaux de l'écran (et un peu au-delà) qui restent à cuire.
func wanted() -> Array:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	var c: Vector2 = cam.get_screen_center_position() if cam != null else map.main.player.position
	var half := get_viewport().get_visible_rect().size * 0.5 / (cam.zoom if cam != null else Vector2.ONE) + Vector2(64, 64)
	var view := Rect2(c - half, half * 2.0)
	var out := []
	for k in todo_keys:
		if tile_rect(k).intersects(view):
			out.append(k)
	return out


func tiles_ready() -> bool:
	if _off or built <= 0:
		return true
	for k in wanted():
		if not tiles.has(k):
			return false
	return true


## Tout l'étage est cuit.
func all_baked() -> bool:
	return _off or built <= 0 or tiles.size() >= todo_keys.size()


func _request_tiles() -> void:
	if _busy or all_baked():
		return
	LieuxBake.configure()
	if not LieuxBake.enabled:
		_off = true
		return
	# D'abord ce que l'écran montre, puis le reste par distance à l'arrivée.
	var todo := []
	for k in wanted() + todo_keys:
		if not tiles.has(k) and not k in todo:
			todo.append(k)
			if todo.size() >= TILES_PER_FRAME:
				break
	if not todo.is_empty():
		_bake(todo)


class Painter extends Node2D:
	var paint: Callable
	var xf := Transform2D.IDENTITY

	func _draw() -> void:
		draw_set_transform_matrix(xf)
		paint.call(self)


func _bake(keys: Array) -> void:
	_busy = true
	var t0 := Time.get_ticks_usec()
	var tree := get_tree()
	var vps := []
	var n := built
	for key in keys:
		var rect := tile_rect(key).grow(1.0)
		var vp := SubViewport.new()
		vp.size = Vector2i((rect.size * SS).ceil())
		vp.transparent_bg = false
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		var xf := Transform2D(0.0, Vector2(SS, SS), 0.0, -rect.position * SS)
		var gg := g.duplicate()
		gg["xf"] = xf
		var base := Painter.new()
		base.xf = xf
		base.paint = func(ci): Paint.paint_base(ci, rect, gg)
		vp.add_child(base)
		if Paint.rect_busy(gg, rect):
			var fl := EtageFloor.new()
			fl.g = gg
			fl.area = rect
			fl.transform = xf
			vp.add_child(fl)
			var over := Painter.new()
			over.xf = xf
			over.paint = func(ci): _paint_over(ci, rect, gg)
			vp.add_child(over)
		tree.root.add_child(vp)
		vps.append(vp)
	await tree.process_frame
	await RenderingServer.frame_post_draw
	for i in keys.size():
		var vt: ViewportTexture = vps[i].get_texture()
		var img: Image = vt.get_image() if vt != null else null
		vps[i].queue_free()
		if img == null or img.is_empty() or not is_inside_tree() or built != n:
			continue
		img.convert(Image.FORMAT_RGB8)
		var div := SS * (2 if half_keys.has(keys[i]) else 1)
		img.resize(img.get_width() / div, img.get_height() / div, Image.INTERPOLATE_BILINEAR)
		var tex := ImageTexture.create_from_image(img)
		tex.set_meta("bytes", img.get_data_size())
		tiles[keys[i]] = tex
		tile_bytes += img.get_data_size()
	bake_usec += Time.get_ticks_usec() - t0
	_busy = false
	queue_redraw()


## Dessus des carreaux, et crochet des étages suivants (G, T : leurs détails d'étage).
func _paint_over(ci: CanvasItem, rect: Rect2, gg: Dictionary) -> void:
	Paint.paint_over(ci, rect, gg)
	if map != null and map.has_method("extra_paint"):
		map.extra_paint(ci, rect, gg)


func _draw() -> void:
	if built <= 0 or map == null or map.main == null or map.main.player == null or not map.holds(map.main.player.position):
		return
	# Seulement les carreaux de l'écran (le nœud se redessine à chaque image : rien n'est envoyé pour le
	# reste de l'étage).
	var cam := get_viewport().get_camera_2d()
	var c: Vector2 = cam.get_screen_center_position() if cam != null else map.main.player.position
	var half := get_viewport().get_visible_rect().size * 0.5 / (cam.zoom if cam != null else Vector2.ONE) + Vector2(8, 8)
	var view := Rect2(c - half, half * 2.0)
	for k in tiles:
		var tr := tile_rect(k)
		if tr.intersects(view):
			if half_keys.has(k):
				draw_texture_rect_region(tiles[k], tr, Rect2(0.5, 0.5, TILE * 0.5, TILE * 0.5))
			else:
				draw_texture_rect_region(tiles[k], tr, Rect2(1, 1, TILE, TILE))
	_draw_motes()


## Spores en suspension autour de la caméra : elles dérivent et luisent faiblement (la vie de l'humus).
func _draw_motes() -> void:
	if _motes.is_empty():
		return
	var cam := get_viewport().get_camera_2d()
	var c: Vector2 = cam.get_screen_center_position() if cam != null else map.main.player.position
	var span := get_viewport().get_visible_rect().size / (cam.zoom if cam != null else Vector2.ONE) + Vector2(200, 200)
	var col := Art.etc(map.palette, "fil")
	var n := _motes.size() / 3 if Settings.reduce_effects else _motes.size()
	for i in n:
		var m: Array = _motes[i]
		var drift := Vector2(sin(t * 0.21 * m[3] + m[2]) * 40.0, -t * 9.0 * m[3])
		var base: Vector2 = m[0] * span + drift
		var p := c - span * 0.5 + Vector2(fposmod(base.x - c.x, span.x), fposmod(base.y - c.y, span.y))
		if Paint.walk_dist(g, p) > 30.0:
			continue
		var a := 0.25 + 0.25 * sin(t * 1.3 * m[3] + m[2])
		draw_circle(p, m[1], Color(col, a))


## Sources de lumière des champignons (etage_nuit.gd) : [pos, rayon, intensité] près de c.
func lights_near(c: Vector2, reach: float) -> Array:
	var out := []
	for gl in glows:
		var p: Vector2 = gl["pos"]
		if p.distance_squared_to(c) > reach * reach:
			continue
		var k: float = gl["power"] * (0.85 + 0.15 * sin(t * 1.1 + p.x * 0.01))
		out.append([p + Vector2(0, -16), 150.0 * gl["power"], k])
	for m in mosses:
		var p: Vector2 = m["pos"]
		if p.distance_squared_to(c) > reach * reach:
			continue
		var k: float = m["power"] * (0.8 + 0.2 * sin(t * 0.7 + p.y * 0.013))
		out.append([p + Vector2(0, -4), 110.0 * m["power"] + 30.0, k])
	return out


## Lueur des champignons phosphorescents (sous les acteurs, au-dessus du sol cuit) : halos et taches qui
## pulsent doucement ; redessinée seulement à l'écran.
class Glow extends Node2D:
	var decor

	func _process(_delta: float) -> void:
		if decor != null and decor.built > 0 and decor.map != null and decor.map.holds(decor.map.main.player.position):
			queue_redraw()

	func _draw() -> void:
		if decor == null or decor.built <= 0 or (decor.glows.is_empty() and decor.mosses.is_empty() and decor.embers.is_empty()):
			return
		var cam := get_viewport().get_camera_2d()
		var c: Vector2 = cam.get_screen_center_position() if cam != null else Vector2.ZERO
		var half := get_viewport().get_visible_rect().size * 0.5 / (cam.zoom if cam != null else Vector2.ONE) + Vector2(160, 160)
		if not decor.embers.is_empty():
			Abords.draw_live(self, decor.embers, decor.t, Rect2(c - half, half * 2.0), Settings.reduce_effects)
		var lum := Art.etc(decor.map.palette, "champi_lueur")
		for gl in decor.glows:
			var p: Vector2 = gl["pos"]
			if absf(p.x - c.x) > half.x or absf(p.y - c.y) > half.y:
				continue
			var k: float = gl["power"] * (0.75 + 0.25 * sin(decor.t * 1.1 + p.x * 0.01))
			for i in 4:
				var rr: float = (70.0 - 15.0 * i) * float(gl["power"])
				draw_colored_polygon(Art.ellipse(p + Vector2(0, -6), rr, rr * 0.62, 24), Color(lum, 0.05 * k))
			for cap in gl["caps"]:
				var top: Vector2 = p + cap[0] + Vector2(cap[2] * cap[1] * 1.5, -cap[1] * 2.8)
				draw_circle(top, cap[1] * 1.5, Color(lum, 0.12 * k))
				draw_circle(top + Vector2(0, cap[1] * 0.16), cap[1] * 0.5, Color(lum.lightened(0.4), 0.35 * k))
		# Mousse qui luit : un halo bas et large, des points qui s'allument à tour de rôle.
		var moss := Art.etc(decor.map.palette, "mousse_lueur")
		for m in decor.mosses:
			var p: Vector2 = m["pos"]
			if absf(p.x - c.x) > half.x or absf(p.y - c.y) > half.y:
				continue
			var s: float = m["size"]
			var k: float = m["power"] * (0.7 + 0.3 * sin(decor.t * 0.7 + p.y * 0.013))
			for i in 3:
				var rr: float = s * (3.6 - 0.9 * i)
				draw_colored_polygon(Art.ellipse(p, rr, rr * 0.55, 20), Color(moss, 0.05 * k))
			for i in 3:
				var u: float = fposmod(decor.t * 0.35 + float(m["seed"]) + i * 0.33, 1.0)
				var q: Vector2 = p + Vector2(cos(m["seed"] * 3.0 + i * 2.1) * s * 0.6, sin(m["seed"] * 5.0 + i) * s * 0.25 - 2.0)
				draw_circle(q, 1.6 + s * 0.08, Color(moss.lightened(0.3), 0.8 * k * sin(u * PI)))


## Matière du sol d'un étage : celle de la région de la chambre la plus proche (world_bake/sol/<id>.gd,
## sa terre morte), dans la palette ramenée sous terre ; seulement sur le sol marchable.
class EtageFloor extends GroundLayers.TileLayer:
	var g := {}
	static var _floor_cache := {}

	func _draw() -> void:
		if _floor_cache.size() > 6000:
			_floor_cache.clear()
		var out_p := PackedVector2Array()
		var out_c := PackedColorArray()
		var out_u := PackedVector2Array()
		var c0 := Vector2i(floori((area.position.x - REACH) / CELL), floori((area.position.y - REACH) / CELL))
		var c1 := Vector2i(floori((area.end.x + REACH) / CELL), floori((area.end.y + REACH) / CELL))
		for cy in range(c0.y, c1.y + 1):
			for cx in range(c0.x, c1.x + 1):
				var key := Vector3i(cx, cy, int(g["n"]))
				var gg = _floor_cache.get(key)
				if gg == null:
					gg = _gen_floor(Vector2i(cx, cy))
					_floor_cache[key] = gg
				out_p.append_array(gg[0])
				out_c.append_array(gg[1])
				out_u.append_array(gg[2])
		if not out_p.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array(), out_p, out_c, out_u)

	func _gen_floor(cell: Vector2i) -> Array:
		var o := Vector2(cell) * CELL
		var mid := o + Vector2(CELL, CELL) * 0.5
		if Paint.walk_dist(g, mid) > -CELL * 0.25:
			return [PackedVector2Array(), PackedColorArray(), PackedVector2Array()]
		var reg := Paint.region_near(g, mid)
		_reg = reg if SOL_REGION.has(reg) else ""
		_p = g["reg_pal"].get(reg, g["reg_pal"].values()[0] if not g["reg_pal"].is_empty() else GroundLayers.world_palette(""))
		_band = false
		dens = 1.0
		_r.seed = hash(cell) ^ (0x5ca1ab1e + int(g["n"]) * 31)
		_cell(o, 0, 0)
		var tp := PackedVector2Array()
		var tc := PackedColorArray()
		var tu := PackedVector2Array()
		var n := _idx.size()
		tp.resize(n)
		tc.resize(n)
		tu.resize(n)
		for k in n:
			var v := _idx[k]
			tp[k] = _pts[v]
			tc[k] = _cols[v]
			tu[k] = _uvs[v]
		_pts.clear()
		_cols.clear()
		_uvs.clear()
		_idx.clear()
		return [tp, tc, tu]
