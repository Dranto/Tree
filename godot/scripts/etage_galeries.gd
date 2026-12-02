## Décor propre à l'étage II « Les galeries » (posé par etage_murs.gd sur la carte d'étage) : argile vue de trois quarts, parois à strates d'où pendent des racines, vers luisants, sol creusé de terriers, et les portes et haies de racines qui bougent en mesure.
##
## Trois couches, de la plus basse à la plus haute :
##   - le dessus de la masse d'argile autour des galeries (dégradé vers le noir loin des salles), une
##     seule fois ;
##   - le sol et la paroi nord de chaque salle et couloir (un nœud par pièce, dessiné une fois : la
##     découpe par pièce laisse le moteur écarter ce qui est hors de l'écran) ;
##   - les portes et les haies de racines (Murs), redessinées à chaque image quand le héros est là.
## Couleurs : la palette d'étage (Art.ETAGES › galeries, palette d'attente que la planche D remplacera)
## et le bois des racines du bestiaire (Art.bc("racine", …)). Hasard reproductible (graine par pièce).
extends Node2D

const W = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const LieuxBake = preload("res://scripts/world_bake/lieux_bake.gd")

## Hauteur de la paroi nord vue de trois quarts (px).
const FACE := 52.0
## Largeur du dégradé de l'argile autour des galeries.
const BAND := 320.0

var murs
var map
var t := 0.0
## Formes des pièces : {poly, kind ("salle" | "couloir"), center, r ou a/b/w}.
var pieces: Array = []
var _gates: Node2D
var _barriers: Array = []
## Images cuites des barrières fermées (indice → texture).
var _barrier_tex := {}


func setup(m, law) -> void:
	map = m
	murs = law
	z_index = 0
	_shapes()
	# Dessin direct (avant la cuisson, ou sans rendu) : le dessus, puis le sol et la paroi de chaque pièce.
	_direct = Node2D.new()
	_direct.name = "Direct" # i18n: non (nom de nœud)
	add_child(_direct)
	var top := Node2D.new()
	top.name = "Dessus" # i18n: non (nom de nœud)
	top.draw.connect(_draw_top.bind(top))
	_direct.add_child(top)
	for i in pieces.size():
		var n := Node2D.new()
		n.name = "Piece%d" % i # i18n: non (nom de nœud)
		n.draw.connect(_draw_piece.bind(n, i))
		_direct.add_child(n)
	for i in pieces.size():
		var n := Node2D.new()
		n.name = "Paroi%d" % i # i18n: non (nom de nœud)
		n.draw.connect(_draw_wall.bind(n, i))
		_direct.add_child(n)
	# Les portes passent au-dessus de la carte (lumière, faille) : un frère, pas un enfant ; un nœud par
	# barrière (le moteur écarte celles hors de l'écran).
	_gates = Node2D.new()
	_gates.name = "PortesDeRacines" # i18n: non (nom de nœud)
	map.add_child(_gates)
	_barriers = []
	for i in murs.gates.size() + murs.hedges.size():
		var b := Node2D.new()
		var seg := barrier_seg(i)
		b.set_meta("at", (seg[0] + seg[1]) * 0.5)
		b.draw.connect(_draw_barrier.bind(b, i))
		_gates.add_child(b)
		_barriers.append(b)
	_bake_all.call_deferred()


# --- Cuisson ---

## Le décor fixe (des milliers de formes : ~80 ms par image en rendu logiciel, en direct) est cuit en
## carreaux opaques de TILE px (RGB, à l'échelle 1, suréchantillonnés SS fois), comme les abords du
## creux de la finale (world_art/finale_creux.gd) ; les carreaux sans galerie restent un aplat de terre.
## Pendant la cuisson (le fondu du passage), le dessin direct tient la place.
const TILE := 512
const SS := 2
const TILES_PER_FRAME := 4
var _direct: Node2D
var tiles := {}
var tile_bytes := 0
var bake_usec := 0
var baked := false


## Carreaux (coins, px du monde) qui touchent une galerie ou son dégradé.
func tile_keys() -> Array:
	var out: Array = []
	var half: float = map.extent + BAND
	var o: Vector2 = map.ORIGIN
	var i0 := floori((o.x - half) / TILE)
	var i1 := floori((o.x + half) / TILE)
	var j0 := floori((o.y - half) / TILE)
	var j1 := floori((o.y + half) / TILE)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var r := Rect2(i * TILE, j * TILE, TILE, TILE)
			if r.get_center().distance_to(o) < half + TILE * 0.71:
				out.append(Vector2i(i, j))
	return out


func _bake_all() -> void:
	LieuxBake.configure()
	if not LieuxBake.enabled or not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var t0 := Time.get_ticks_usec()
	var keys := tile_keys()
	var tree := get_tree()
	var at := 0
	while at < keys.size():
		var vps: Array = []
		var batch: Array = keys.slice(at, at + TILES_PER_FRAME)
		at += batch.size()
		for key in batch:
			var rect := Rect2(key.x * TILE, key.y * TILE, TILE, TILE).grow(1.0)
			var vp := SubViewport.new()
			vp.size = Vector2i((rect.size * SS).ceil())
			vp.transparent_bg = false
			vp.disable_3d = true
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
			var p := Painter.new()
			p.xf = Transform2D(0.0, Vector2(SS, SS), 0.0, -rect.position * SS)
			p.paint = _paint_tile.bind(rect)
			vp.add_child(p)
			tree.root.add_child(vp)
			vps.append(vp)
		await tree.process_frame
		await RenderingServer.frame_post_draw
		for k in batch.size():
			var vt: ViewportTexture = vps[k].get_texture()
			var img: Image = vt.get_image() if vt != null else null
			vps[k].queue_free()
			if not is_inside_tree():
				return
			if img == null or img.is_empty():
				continue
			img.convert(Image.FORMAT_RGB8)
			img.resize(img.get_width() / SS, img.get_height() / SS, Image.INTERPOLATE_BILINEAR)
			tiles[batch[k]] = ImageTexture.create_from_image(img)
			tile_bytes += img.get_data_size()
	if tiles.size() == keys.size():
		baked = true
		_direct.visible = false
		queue_redraw()
	await _bake_barriers()
	bake_usec = Time.get_ticks_usec() - t0


## Cuit chaque barrière fermée (moignons et palissade, sans annonce) : une image transparente.
func _bake_barriers() -> void:
	var tree := get_tree()
	var P := _pal()
	var count: int = murs.gates.size() + murs.hedges.size()
	var vps: Array = []
	for i in count:
		var rect := _barrier_rect(i)
		var seg := barrier_seg(i)
		var gate: bool = i < murs.gates.size()
		var salt: int = i if gate else 50 + i - murs.gates.size()
		var vp := SubViewport.new()
		vp.size = Vector2i((rect.size * SS).ceil())
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		var p := Painter.new()
		p.xf = Transform2D(0.0, Vector2(SS, SS), 0.0, -rect.position * SS)
		p.paint = func(ci): _hedge(ci, seg[0], seg[1], 1.0, 0.0, salt, P, gate, 6)
		vp.add_child(p)
		tree.root.add_child(vp)
		vps.append(vp)
	await tree.process_frame
	await RenderingServer.frame_post_draw
	for i in count:
		var vt: ViewportTexture = vps[i].get_texture()
		var img: Image = vt.get_image() if vt != null else null
		vps[i].queue_free()
		if not is_inside_tree() or murs == null or not murs.active():
			return
		if img == null or img.is_empty():
			continue
		img.resize(img.get_width() / SS, img.get_height() / SS, Image.INTERPOLATE_BILINEAR)
		_barrier_tex[i] = ImageTexture.create_from_image(img)
		tile_bytes += img.get_data_size()
	for b in _barriers:
		b.set_meta("sig", Vector2(-1, -1))


func _paint_tile(ci: CanvasItem, rect: Rect2) -> void:
	_draw_top(ci, rect)
	var keep := rect.grow(90.0)
	for i in pieces.size():
		if keep.intersects(pieces[i]["box"]):
			_draw_piece(ci, i)
	for i in pieces.size():
		if keep.intersects(pieces[i]["box"].grow(FACE)):
			_draw_wall(ci, i)


func _draw() -> void:
	if not baked:
		return
	var P := _pal()
	var half: float = map.extent + 2400.0
	draw_rect(Rect2(map.ORIGIN - Vector2.ONE * half, Vector2.ONE * half * 2.0), P["terre"])
	for key in tiles:
		draw_texture_rect_region(tiles[key], Rect2(key.x * TILE, key.y * TILE, TILE, TILE), Rect2(1, 1, TILE, TILE))


class Painter extends Node2D:
	var paint: Callable
	var xf := Transform2D.IDENTITY

	func _draw() -> void:
		draw_set_transform_matrix(xf)
		paint.call(self)


## Retire le décor et les portes (changement d'étage).
func free_all() -> void:
	if _gates != null and is_instance_valid(_gates):
		_gates.queue_free()
	tiles.clear()
	_barrier_tex.clear()
	queue_free()


func _shapes() -> void:
	pieces = []
	for i in map.rooms.size():
		var rm: Dictionary = map.rooms[i]
		pieces.append({"kind": "salle", "center": rm["pos"], "r": rm["r"], "region": rm["region"],
			"poly": _disc(rm["pos"], rm["r"]), "seed": i, "box": Rect2(rm["pos"] - Vector2.ONE * rm["r"], Vector2.ONE * rm["r"] * 2.0)})
	for j in map.corridors.size():
		var co: Dictionary = map.corridors[j]
		var a: Vector2 = co["a"]
		var b: Vector2 = co["b"]
		var n: Vector2 = (b - a).normalized().orthogonal() * co["w"] * 0.5
		pieces.append({"kind": "couloir", "center": (a + b) * 0.5, "a": a, "b": b, "w": co["w"],
			"poly": PackedVector2Array([a + n, b + n, b - n, a - n]), "seed": 100 + j, "box": Rect2(a, Vector2.ZERO).expand(b).grow(co["w"] * 0.5)})


static func _disc(c: Vector2, r: float, n := 72) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(c + Vector2.from_angle(TAU * i / n) * r)
	return pts


## Le point est-il marchable (dans une pièce, bord exclu de « inset ») ?
func _walk(p: Vector2, inset := 0.0) -> bool:
	for pc in pieces:
		if pc["kind"] == "salle":
			if p.distance_to(pc["center"]) <= pc["r"] - inset:
				return true
		else:
			var q := Geometry2D.get_closest_point_to_segment(p, pc["a"], pc["b"])
			if p.distance_to(q) <= pc["w"] * 0.5 - inset:
				return true
	return false


func _pal() -> Dictionary:
	var pal: String = map.palette
	var sol := Art.etc(pal, "sol")
	var terre := Art.etc(pal, "terre")
	var lueur := Art.etc(pal, "lueur")
	# Argile chaude (dessus clair, paroi rousse, sol brun sombre) tirée de la palette d'étage.
	var top := sol.lerp(lueur, 0.12).lerp(Color("9c6440"), 0.42)
	var floor_col := sol.lerp(Color("4a3324"), 0.55)
	return {
		"terre": terre, "trait": Art.etc(pal, "trait"), "lueur": lueur,
		"dessus": top, "dessus_ombre": top.darkened(0.22), "dessus_clair": top.lightened(0.12),
		"paroi": top.darkened(0.38).lerp(Color("5a2e1c"), 0.25), "paroi_ombre": top.darkened(0.62),
		"sol": floor_col, "sol_ombre": floor_col.darkened(0.3), "sol_clair": floor_col.lightened(0.12),
		"bois": Art.bc("racine", "bois"), "bois_ombre": Art.bc("racine", "bois_ombre"),
		"chair": Art.bc("racine", "chair"), "braise": Art.bc("braise"), "braise_coeur": Art.bc("braise_coeur"),
	}


func _process(delta: float) -> void:
	t += delta
	if map == null or map.main == null or map.main.player == null or murs == null or not murs.active():
		return
	# Une barrière ne se redessine que quand elle bouge (pousse, se retire, frémit) : au repos, son
	# dessin reste tel quel.
	var here: Vector2 = map.main.player.position
	for i in _barriers.size():
		var b: Node2D = _barriers[i]
		# Loin du héros (hors de l'écran le plus large), on ne redessine pas : ce sera fait en approchant.
		if b.get_meta("at", here).distance_squared_to(here) > 1700.0 * 1700.0:
			continue
		var k: float = murs.k_gate[i] if i < murs.gates.size() else murs.k_hedge[i - murs.gates.size()]
		var w: float = murs.warning(i) if i < murs.gates.size() else murs.hedge_warning(i - murs.gates.size())
		var sig := Vector2(k, w)
		if w > 0.0 or sig != b.get_meta("sig", Vector2(-1, -1)):
			b.set_meta("sig", sig)
			b.queue_redraw()


# --- Dessus de la masse d'argile ---

## clip : rectangle à dessiner (carreau de la cuisson) ; vide : tout.
func _draw_top(ci: CanvasItem, clip := Rect2()) -> void:
	var P := _pal()
	var half: float = map.extent + 2400.0
	ci.draw_rect(Rect2(map.ORIGIN - Vector2.ONE * half, Vector2.ONE * half * 2.0) if not clip.has_area() else clip, P["terre"])
	var keep := clip.grow(BAND + 80.0)
	# Dégradé en marches ondulées : du noir de la terre au dessus d'argile près des galeries.
	var steps := [[BAND, 0.22], [BAND * 0.8, 0.40], [BAND * 0.6, 0.58], [BAND * 0.42, 0.76], [BAND * 0.24, 0.9], [BAND * 0.1, 1.0]]
	for st in steps:
		var col: Color = P["terre"].lerp(P["dessus"], st[1])
		for pc in pieces:
			if clip.has_area() and not keep.intersects(pc["box"]):
				continue
			if pc["kind"] == "salle":
				W.poly(ci, W.blob(pc["center"], pc["r"] + st[0], pc["r"] + st[0], float(pc["seed"]) + st[0], 0.04, 64), col)
			else:
				ci.draw_line(pc["a"], pc["b"], col, pc["w"] + st[0] * 2.0)
	# Entre l'anneau et le puits, la masse est d'un seul tenant : dessus d'argile uni (pas de marches).
	var ring := 0.0
	for pc in pieces:
		if pc["kind"] == "salle" and pc["center"] != map.ORIGIN:
			ring = maxf(ring, pc["center"].distance_to(map.ORIGIN))
	if ring > 0.0:
		W.poly(ci, W.blob(map.ORIGIN, ring, ring, 3.0, 0.02, 96), P["dessus"])
	# Grain de l'argile : taches, fentes, cailloux, radicelles, autour des galeries seulement.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var placed := 0
	var tries := 0
	while placed < 1800 and tries < 12000:
		tries += 1
		var pc: Dictionary = pieces[rng.randi() % pieces.size()]
		var p: Vector2 = _around(pc, rng, BAND * 0.75) if rng.randf() < 0.6 else map.ORIGIN + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (map.extent - 200.0)
		if _walk(p, -12.0):
			continue
		placed += 1
		if clip.has_area() and not clip.grow(70.0).has_point(p):
			continue
		# Le détail tire son hasard de son numéro : un carreau ou l'autre le dessinent pareil.
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = hash([2207, placed])
		var roll := rng2.randf()
		var near := _near_k(p)
		if roll < 0.55:
			W.poly(ci, W.blob(p, rng2.randf_range(5, 15), rng2.randf_range(2, 4), p.x, 0.2, 10), Color(P["dessus_ombre"], 0.5 * near))
		elif roll < 0.72:
			W.poly(ci, W.blob(p, rng2.randf_range(3, 7), rng2.randf_range(1.5, 3), p.y, 0.2, 8), Color(P["dessus_clair"], 0.45 * near))
		elif roll < 0.84:
			var d := Vector2.from_angle(rng2.randf() * TAU) * rng2.randf_range(14, 34)
			W.brush(ci, PackedVector2Array([p, p + d * 0.5 + d.orthogonal() * 0.2, p + d]), 1.6, Color(P["dessus_ombre"].darkened(0.3), 0.7 * near))
		elif roll < 0.94:
			W.pebble(ci, p, rng2.randf_range(3, 6), {"clair": P["dessus_clair"], "ombre": P["dessus_ombre"], "reflet": P["lueur"]}, p.x)
		else:
			# Radicelles qui affleurent sur l'argile.
			var d2 := Vector2.from_angle(rng2.randf() * TAU) * rng2.randf_range(30, 60)
			W.brush(ci, W.curve(p, p + d2 * 0.5 + d2.orthogonal() * 0.3, p + d2, 6), 2.2, Color(P["bois_ombre"], 0.8 * near))


## Point tiré autour d'une pièce, à moins de « reach » de son bord.
func _around(pc: Dictionary, rng: RandomNumberGenerator, reach: float) -> Vector2:
	if pc["kind"] == "salle":
		return pc["center"] + Vector2.from_angle(rng.randf() * TAU) * (pc["r"] + rng.randf() * reach)
	var u := rng.randf()
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var n: Vector2 = (pc["b"] - pc["a"]).normalized().orthogonal()
	return pc["a"].lerp(pc["b"], u) + n * side * (pc["w"] * 0.5 + rng.randf() * reach)


## 1 au bord des galeries, 0 à BAND (les détails s'éteignent avec la lumière).
func _near_k(p: Vector2) -> float:
	var best := INF
	for pc in pieces:
		var d: float
		if pc["kind"] == "salle":
			d = p.distance_to(pc["center"]) - pc["r"]
		else:
			d = p.distance_to(Geometry2D.get_closest_point_to_segment(p, pc["a"], pc["b"])) - pc["w"] * 0.5
		best = minf(best, d)
	return clampf(1.0 - best / (BAND * 0.8), 0.0, 1.0)


# --- Sol de chaque pièce ---

func _draw_piece(ci: CanvasItem, i: int) -> void:
	var P := _pal()
	var pc: Dictionary = pieces[i]
	W.poly(ci, pc["poly"], P["sol"])
	if pc["kind"] == "couloir":
		# Le sol du couloir mord sur les salles (pas de couture) ; ornières du passage.
		var a: Vector2 = pc["a"]
		var b: Vector2 = pc["b"]
		var n: Vector2 = (b - a).normalized().orthogonal()
		for s in [-0.22, 0.22]:
			var pts := PackedVector2Array()
			for k in 13:
				var u := k / 12.0
				pts.append(a.lerp(b, u) + n * pc["w"] * (s + 0.03 * sin(u * 17.0 + s * 9.0)))
			W.brush(ci, pts, 10.0, Color(P["sol_ombre"], 0.35))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (i + 1)
	var area: float = PI * pc["r"] * pc["r"] if pc["kind"] == "salle" else pc["a"].distance_to(pc["b"]) * pc["w"]
	var k := area / (PI * 340.0 * 340.0)
	# Lavis : taches d'argile plus sombres et plus claires.
	for j in int(8 * k) + 2:
		var p := _inside_piece(pc, rng, 30.0)
		W.poly(ci, W.blob(p, rng.randf_range(40, 110), rng.randf_range(20, 50), p.x * 0.01, 0.22, 24), Color(P["sol_ombre"], 0.28))
	for j in int(5 * k) + 1:
		var p := _inside_piece(pc, rng, 40.0)
		W.poly(ci, W.blob(p, rng.randf_range(30, 70), rng.randf_range(14, 30), p.y * 0.01, 0.22, 20), Color(P["sol_clair"], 0.22))
	# Traces de racines sous le sol : longues, fines, à demi enfouies.
	for j in int(4 * k) + 1:
		var p := _inside_piece(pc, rng, 60.0)
		var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80, 170)
		var q: Vector2 = map._keep_in(p + d, 20.0)
		W.brush(ci, W.curve(p, (p + q) * 0.5 + d.orthogonal() * 0.25, q, 10), 5.0, Color(P["bois_ombre"], 0.55))
		W.brush(ci, W.curve(p + Vector2(0, -1.5), (p + q) * 0.5 + d.orthogonal() * 0.25 + Vector2(0, -1.5), q, 10), 2.0, Color(P["bois"], 0.45))
	# Fentes de l'argile sèche.
	for j in int(7 * k) + 2:
		var p := _inside_piece(pc, rng, 20.0)
		var pts := PackedVector2Array([p])
		var dir := Vector2.from_angle(rng.randf() * TAU)
		for s in 4:
			dir = dir.rotated(rng.randf_range(-0.7, 0.7))
			pts.append(pts[pts.size() - 1] + dir * rng.randf_range(9, 18))
		W.brush(ci, pts, 2.2, Color(P["trait"], 0.55))
	# Turricules de vers, mottes tombées, cailloux.
	var clod := {"clair": P["dessus"], "ombre": P["dessus_ombre"], "reflet": P["dessus_clair"]}
	var stone := {"clair": P["sol_clair"].lightened(0.1), "ombre": P["sol_ombre"], "reflet": P["lueur"]}
	for j in int(10 * k) + 2:
		var p := _inside_piece(pc, rng, 16.0)
		for s in 3:
			ci.draw_circle(p + Vector2(s * 3.2 - 3.2, -s * 1.6), 3.0 - s * 0.6, P["sol_clair"].lerp(P["dessus"], 0.4))
		ci.draw_arc(p + Vector2(0, -1.6), 4.6, PI * 0.1, PI * 0.9, 6, Color(P["trait"], 0.5), 1.0)
	for j in int(9 * k) + 2:
		var p := _inside_piece(pc, rng, 16.0)
		var r := rng.randf_range(5, 12)
		W.cast_shadow(ci, p + Vector2(0, r * 0.4), r * 2.0, r, 0.28)
		W.part(ci, W.blob(p, r, r * 0.7, p.x, 0.25, 12), clod, 1.2, 1.0, 0.4)
	for j in int(26 * k) + 4:
		W.pebble(ci, _inside_piece(pc, rng, 10.0), rng.randf_range(2.5, 6.0), stone, float(j) + i)
	# Racines qui affleurent au pied des parois : grosses, noueuses, à demi enterrées.
	for j in int(6 * k) + 2:
		var p := _inside_piece(pc, rng, 30.0)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var pts := PackedVector2Array([p])
		for s in 9:
			dir = dir.rotated(rng.randf_range(-0.45, 0.45))
			var q: Vector2 = pts[pts.size() - 1] + dir * rng.randf_range(14, 22)
			if not _walk(q, 14.0) or _in_face(q):
				break
			pts.append(q)
		if pts.size() < 5:
			continue
		W.brush(ci, pts, 9.0, Color(P["trait"], 0.9), 0.7, 0.0)
		W.brush(ci, pts, 6.5, P["bois_ombre"], 0.7, 0.0)
		var hi := PackedVector2Array()
		for q in pts:
			hi.append(q + Vector2(-1, -1.8))
		W.brush(ci, hi, 2.2, Color(P["bois"], 0.9), 0.7, 0.0)
		# La racine replonge sous l'argile par endroits (mottes posées dessus).
		for s in 2:
			var at := pts[rng.randi_range(1, pts.size() - 2)]
			W.part(ci, W.blob(at, 7, 4, at.x, 0.25, 12), clod, 1.0, 1.0, 0.3)
	# Pistes de fourmis : files de points serrés.
	for j in int(2 * k) + 1:
		var p := _inside_piece(pc, rng, 40.0)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		for s in 22:
			dir = dir.rotated(rng.randf_range(-0.25, 0.25))
			p += dir * 7.0
			if _walk(p, 8.0):
				ci.draw_circle(p, 1.3, Color(P["trait"], 0.85))
	# Carapaces vides (termites, scarabées) et petits champignons pâles au pied des parois.
	for j in int(3 * k) + 1:
		var p := _inside_piece(pc, rng, 24.0)
		var r := rng.randf_range(5, 8)
		W.part(ci, W.blob(p, r, r * 0.62, p.x, 0.12, 12, rng.randf() * TAU), {"clair": Color("6b4a32"), "ombre": Color("2e1f16"), "reflet": Color("c89a6a")}, 1.0, 1.0, 0.8)
	for j in int(4 * k) + 1:
		var p := _inside_piece(pc, rng, 18.0)
		for s in rng.randi_range(2, 4):
			var q := p + Vector2(rng.randf_range(-10, 10), rng.randf_range(-4, 4))
			var hgt := rng.randf_range(6, 12)
			W.brush(ci, PackedVector2Array([q, q + Vector2(0, -hgt)]), 2.0, Color("d8ccb0"), 1.0, 1.0)
			W.poly(ci, W.blob(q + Vector2(0, -hgt), 4.0, 2.2, q.x, 0.1, 10), Color("e8dcc0"))
			ci.draw_arc(q + Vector2(0, -hgt), 4.0, 0.0, PI, 6, Color(P["trait"], 0.7), 1.0)
	# Terriers : trous ronds à lèvre d'argile, déblais autour.
	for j in int(2 * k) + (1 if pc["kind"] == "salle" else 0):
		var p := _inside_piece(pc, rng, 60.0)
		var r := rng.randf_range(11, 18)
		W.poly(ci, W.blob(p, r * 1.7, r * 0.9, p.x, 0.2, 18), Color(P["dessus"], 0.9))
		W.poly(ci, W.blob(p + Vector2(0, -1), r, r * 0.55, p.y, 0.12, 16), P["terre"])
		W.brush(ci, PackedVector2Array([p + Vector2(-r, -1), p + Vector2(0, -r * 0.62), p + Vector2(r, -1)]), 1.6, Color(P["trait"], 0.8), 1.0, 1.0)
		for s in 5:
			ci.draw_circle(p + Vector2(rng.randf_range(-r * 2.2, r * 2.2), rng.randf_range(r * 0.6, r * 1.4)), rng.randf_range(1.5, 3), P["dessus_clair"])


## Point tiré dans la pièce, à « inset » au moins de son bord (et hors des autres parois).
func _inside_piece(pc: Dictionary, rng: RandomNumberGenerator, inset: float) -> Vector2:
	for tries in 12:
		var p: Vector2
		if pc["kind"] == "salle":
			p = pc["center"] + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * maxf(0.0, pc["r"] - inset)
		else:
			var n: Vector2 = (pc["b"] - pc["a"]).normalized().orthogonal()
			p = pc["a"].lerp(pc["b"], rng.randf()) + n * rng.randf_range(-1.0, 1.0) * maxf(0.0, pc["w"] * 0.5 - inset)
		if _walk(p, inset) and not _in_face(p):
			return p
	return pc["center"]


## Le point est-il sur une paroi (juste sous un bord nord) ?
func _in_face(p: Vector2) -> bool:
	return not _walk(p - Vector2(0, FACE), -2.0)


# --- Paroi nord, bords, racines pendantes, vers luisants ---

func _draw_wall(ci: CanvasItem, i: int) -> void:
	var P := _pal()
	var pc: Dictionary = pieces[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4241 * (i + 3)
	# La paroi : la part de la pièce dont le point FACE plus haut n'est plus marchable.
	var faces: Array = [pc["poly"]]
	for other in pieces:
		var sh: PackedVector2Array = Transform2D(0.0, Vector2(0, FACE)) * (other["poly"] as PackedVector2Array)
		var next: Array = []
		for f in faces:
			for piece in Geometry2D.clip_polygons(f, sh):
				if not Geometry2D.is_polygon_clockwise(piece):
					next.append(piece)
		faces = next
	for f in faces:
		if f.size() < 3:
			continue
		# Ombre au pied de la paroi, puis la paroi et ses strates.
		W.poly(ci, Transform2D(0.0, Vector2(0, 9)) * f, Color(P["sol_ombre"].darkened(0.3), 0.55))
		W.poly(ci, f, P["paroi"])
		var box := _bbox(f)
		var y := box.position.y + 10.0
		var layer := 0
		while y < box.end.y:
			var line := PackedVector2Array()
			var x := box.position.x - 4.0
			while x <= box.end.x + 4.0:
				line.append(Vector2(x, y + 2.5 * W.wave(x * 0.03, float(layer) + i)))
				x += 14.0
			for seg in Geometry2D.intersect_polyline_with_polygon(line, f):
				if seg.size() >= 2:
					W.brush(ci, seg, 2.0 if layer % 2 == 0 else 1.2, Color(P["paroi_ombre"], 0.7), 0.3, 0.3)
			y += rng.randf_range(10.0, 17.0)
			layer += 1
		# Trous de termites et cailloux pris dans la paroi.
		for s in int(box.size.x / 60.0) + 1:
			var p := box.position + Vector2(rng.randf() * box.size.x, rng.randf() * box.size.y)
			if Geometry2D.is_point_in_polygon(p, f):
				if rng.randf() < 0.5:
					W.poly(ci, W.blob(p, rng.randf_range(3, 6), rng.randf_range(2.5, 4), p.x, 0.15, 10), P["terre"])
				else:
					W.pebble(ci, p, rng.randf_range(3, 5), {"clair": P["dessus_clair"], "ombre": P["paroi_ombre"], "reflet": P["lueur"]}, p.y)
	# Bord à l'encre : seulement là où la pièce ne s'ouvre pas sur une autre.
	var rim := _rim(pc)
	var run := PackedVector2Array()
	for p in rim:
		if _walk(p + (p - _rim_in(pc, p)).normalized() * 6.0, 0.0):
			if run.size() >= 2:
				ci.draw_polyline(run, P["trait"], Art.TRAIT_FORT)
			run = PackedVector2Array()
		else:
			run.append(p)
	if run.size() >= 2:
		ci.draw_polyline(run, P["trait"], Art.TRAIT_FORT)
	# Racines qui pendent du haut des parois nord, vers luisants accrochés à la paroi.
	var lamp := 0
	for j in range(0, rim.size(), 3):
		var p: Vector2 = rim[j]
		var inward := (_rim_in(pc, p) - p).normalized()
		if inward.y < 0.35 or _walk(p - inward * 6.0, 0.0) or not _walk(p + Vector2(0, 8), 0.0):
			continue
		if rng.randf() < 0.55:
			var h := rng.randf_range(26, 70)
			var lean := rng.randf_range(-10, 10)
			var pts := PackedVector2Array([p, p + Vector2(lean * 0.4, h * 0.45), p + Vector2(lean, h)])
			W.brush(ci, pts, rng.randf_range(2.5, 4.5), P["bois"], 1.0, 0.0)
			if rng.randf() < 0.4:
				var b := pts[1]
				W.brush(ci, PackedVector2Array([b, b + Vector2(-lean * 0.5 + 6, 10), b + Vector2(-lean * 0.6 + 9, 20)]), 1.4, P["bois_ombre"], 1.0, 0.0)
		lamp += 1
		if lamp % 11 == 5:
			var q := p + Vector2(rng.randf_range(-8, 8), FACE * rng.randf_range(0.35, 0.6))
			if Geometry2D.is_point_in_polygon(q, pc["poly"]):
				Ink.halo(ci, q, 46.0, P["braise"], 0.7)
				ci.draw_circle(q, 7.0, Color(P["braise"], 0.6))
				W.poly(ci, W.blob(q, 5.5, 3.6, q.x, 0.1, 10), P["braise"])
				ci.draw_circle(q + Vector2(-1.2, -1.0), 2.2, P["braise_coeur"])


func _rim(pc: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pc["kind"] == "salle":
		for k in 144:
			out.append(pc["center"] + Vector2.from_angle(TAU * k / 144.0) * pc["r"])
		return out
	var a: Vector2 = pc["a"]
	var b: Vector2 = pc["b"]
	var n: Vector2 = (b - a).normalized().orthogonal() * pc["w"] * 0.5
	var steps := maxi(2, int(a.distance_to(b) / 14.0))
	for s in [1.0, -1.0]:
		for k in steps + 1:
			out.append(a.lerp(b, float(k) / steps) + n * s)
	return out


## Point de l'axe (ou centre) dont part la normale du bord en p.
func _rim_in(pc: Dictionary, p: Vector2) -> Vector2:
	if pc["kind"] == "salle":
		return pc["center"]
	return Geometry2D.get_closest_point_to_segment(p, pc["a"], pc["b"])


static func _bbox(pts: PackedVector2Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r


# --- Portes et haies de racines (dynamiques) ---

## Une barrière (indice : portes, puis haies) dessinée dans son propre nœud. Fermée au repos (ou qui
## frémit avant de s'ouvrir) : son image cuite, secouée par l'annonce.
func _draw_barrier(ci: CanvasItem, i: int) -> void:
	if murs == null or not murs.active():
		return
	var P := _pal()
	var seg := barrier_seg(i)
	var k: float = seg[2]
	var warn: float = seg[3]
	var gate: bool = i < murs.gates.size()
	var salt: int = i if gate else 50 + i - murs.gates.size()
	var tex: Texture2D = _barrier_tex.get(i)
	if k >= 1.0 and tex != null:
		_hedge(ci, seg[0], seg[1], k, warn, salt, P, gate, 1)
		var n: Vector2 = (seg[1] - seg[0]).normalized().orthogonal()
		var shake := n * warn * (2.0 + 1.5 * sin(t * 31.0 + salt))
		ci.draw_texture_rect(tex, Rect2(_barrier_rect(i).position + shake, _barrier_rect(i).size), false)
		return
	_hedge(ci, seg[0], seg[1], k, warn, salt, P, gate)


## [a, b, pousse, annonce] de la barrière i.
func barrier_seg(i: int) -> Array:
	var ng: int = murs.gates.size()
	if i < ng:
		var g: Dictionary = murs.gates[i]
		var half: float = g["w"] * 0.5
		return [g["mid"] - g["across"] * half, g["mid"] + g["across"] * half, murs.k_gate[i], murs.warning(i)]
	var h: Dictionary = murs.hedges[i - ng]
	return [h["a"], h["b"], murs.k_hedge[i - ng], murs.hedge_warning(i - ng)]


## Rectangle (px du monde) de l'image cuite d'une barrière fermée : la palissade monte de ~120 px.
func _barrier_rect(i: int) -> Rect2:
	var seg := barrier_seg(i)
	return Rect2(seg[0], Vector2.ZERO).expand(seg[1]).grow_individual(60.0, 150.0, 60.0, 50.0)


## Une barrière de racines de a à b : k (0 rentrée → 1 fermée), w (frémissement d'annonce).
## gate : porte de couloir (les racines sortent des deux parois) ; sinon haie (elles sortent du bord a).
## parts : 1 l'annonce (pointillé, poussière), 2 les moignons, 4 la palissade (7 : tout) ; une barrière
## fermée au repos est cuite (moignons et palissade) et seule l'annonce se dessine en direct.
func _hedge(ci: CanvasItem, a: Vector2, b: Vector2, k: float, warn: float, salt: int, P: Dictionary, gate: bool, parts := 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 + salt * 31
	var along := b - a
	var len := along.length()
	var d := along / maxf(len, 0.01)
	var n := d.orthogonal()
	var shake := warn * (2.5 + 2.0 * sin(t * 31.0 + salt))
	var ease := Anim.ease_out(k) if k > 0.0 else 0.0
	# Annonce : trait d'encre claire en pointillé là où la barrière va pousser (ou se retirer).
	if warn > 0.0 and parts & 1:
		var dust := RandomNumberGenerator.new()
		dust.seed = 77 + salt
		var col := Color(Art.ec("seve", "clair"), 0.45 + 0.5 * warn)
		var dash := 18.0
		var s := 0.0
		while s < len:
			ci.draw_line(a + d * s, a + d * minf(len, s + dash * 0.6), col, 4.0)
			s += dash
		# Poussière qui tombe de la paroi au-dessus.
		for j in 6:
			var u := fposmod(t * 1.3 + j * 0.37 + salt * 0.11, 1.0)
			var x := dust.randf_range(0.1, 0.9)
			ci.draw_circle(a + d * len * x + Vector2(0, -50.0 + 50.0 * u), 1.6 + dust.randf(), Color(P["dessus_clair"], warn * (1.0 - u)))
	# Moignons dans les parois (toujours visibles : on sait où les portes poussent).
	var stubs := [[a, d]] if not gate else [[a, d], [b, -d]]
	if not parts & 2:
		stubs = []
	for st in stubs:
		var base: Vector2 = st[0]
		var dir: Vector2 = st[1]
		W.poly(ci, W.blob(base, 16, 9, base.x, 0.15, 14), P["terre"])
		for j in 3:
			var off := n * (j - 1) * 9.0
			var tip: Vector2 = base + off + dir * (14.0 + 6.0 * (j % 2)) + n * shake * (1.0 if j % 2 == 0 else -1.0)
			W.brush(ci, PackedVector2Array([base + off, base + off + dir * 7.0 + Vector2(0, -6), tip]), 5.0, P["bois"], 1.0, 0.0)
	if ease <= 0.01 or not parts & 4:
		return
	# Palissade de racines dressées : elles sortent du sol depuis les parois (porte : des deux côtés vers
	# le milieu ; haie : du bord vers le bout), se tordent et se nouent en haut ; deux brins tressés les
	# lient. Dessinées du fond vers l'avant (vue de trois quarts).
	var spacing := 19.0
	var count := maxi(3, int(len / spacing))
	var posts: Array = []
	for j in count + 1:
		var u := float(j) / count
		var reach := minf(u, 1.0 - u) * 2.0 if gate else u
		var grow := clampf((ease - reach * 0.85) / 0.25, 0.0, 1.0) if reach > 0.0 else ease
		# Tirages faits pour chaque racine, poussée ou pas : la palissade ne saute pas en poussant.
		var jit := rng.randf_range(-7, 7)
		var tall := rng.randf_range(48.0, 112.0)
		var lean := rng.randf_range(-1.6, 1.6)
		if grow <= 0.0:
			continue
		var base := a + along * u + n * (jit + shake * sin(t * 37.0 + j))
		posts.append([base, tall * grow, lean, j, grow])
	posts.sort_custom(func(x, y): return x[0].y < y[0].y)
	var clod := {"clair": P["dessus"], "ombre": P["dessus_ombre"], "reflet": P["dessus_clair"]}
	for po in posts:
		var base: Vector2 = po[0]
		var hgt: float = po[1]
		var lean: float = po[2]
		var top := base + Vector2(lean * 18.0 + shake, -hgt)
		var side := signf(lean + 0.01)
		var curl := top + Vector2(side * (10.0 + 8.0 * absf(lean)), 4.0)
		var hook := curl + Vector2(side * 2.0, 12.0)
		var pts := PackedVector2Array([base, base + Vector2(-lean * 5.0, -hgt * 0.4), top, curl, hook])
		var w: float = 14.0 * (0.55 + 0.45 * po[4])
		W.poly(ci, W.blob(base + Vector2(3, 3), w * 1.1, w * 0.45, base.x, 0.2, 10), Color(0.04, 0.02, 0.02, 0.4))
		W.brush(ci, pts, w + 4.0, P["trait"], 1.0, 0.0)
		W.brush(ci, pts, w, P["bois_ombre"] if po[3] % 3 == 0 else P["bois"], 1.0, 0.0)
		var hi := PackedVector2Array([base + Vector2(-w * 0.25, 0), pts[1] + Vector2(-w * 0.28, 0), top + Vector2(-w * 0.15, 2)])
		W.brush(ci, hi, w * 0.3, Color(P["chair"], 0.6), 0.8, 0.0)
		# Motte d'argile soulevée au pied, radicelle qui pend.
		W.part(ci, W.blob(base + Vector2(0, 2), w * 0.9, w * 0.4, base.y, 0.25, 12), clod, 1.0, 1.0, 0.3)
		if po[3] % 2 == 0:
			var at := pts[1]
			W.brush(ci, PackedVector2Array([at, at + Vector2(6, 8), at + Vector2(8, 18)]), 1.6, P["bois_ombre"], 1.0, 0.0)
	# Deux brins tressés qui lient la palissade.
	if posts.size() >= 2:
		var ordered := posts.duplicate()
		ordered.sort_custom(func(x, y): return x[3] < y[3])
		for band in [0.32, 0.62]:
			var line := PackedVector2Array()
			for po in ordered:
				var wob := sin(po[3] * 1.7 + band * 9.0) * 6.0
				line.append(po[0] + Vector2(0, -po[1] * band + wob))
			W.brush(ci, line, 9.0, P["trait"], 0.6, 0.6)
			W.brush(ci, line, 6.0, P["bois"], 0.6, 0.6)
