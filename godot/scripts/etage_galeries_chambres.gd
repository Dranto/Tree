## Décor propre à chaque chambre des galeries (étage II, finitions D2) : piliers et cheminées d'argile, nids de vers luisants, mottes à terrier et l'objet de la région de la chambre, triés en profondeur avec les acteurs ; et ce qui jonche le sol de chaque chambre, cuit avec les carreaux.
##
## Chaque chambre a son objet et sa jonchée, tirés de sa région :
##   ronce : arches de racines-ronces à épines et baies ; épines tombées, baies ;
##   spore : bouquets de grands chapeaux sur une motte ; ronds de sorcière, poussière de spores ;
##   vent : nids de racines tressées et de plumes ; plumes, pelotes ;
##   sève : souches qui pleurent une sève ambrée, flaque figée ; gouttes d'ambre ;
##   aube : géodes d'argile ouvertes sur du verre ; éclats de verre ;
##   racine : souches de racine pétrifiée ; écailles de pierre.
## Les piliers et cheminées portent aussi la marque de la région (épines, consoles, plume, coulure, cristaux,
## pierre). Les objets sont cuits une fois en images (SubViewport, comme les barrières d'etage_galeries.gd) ;
## sans écran (--headless), ils sont seulement posés. Dessin seul : aucune collision. Couleurs :
## Art.ETAGES › galeries (via etage_galeries._pal).
extends RefCounted

const W = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const Flora = preload("res://scripts/flora.gd")

## Objets d'une chambre : [sorte, nombre, où] ; où : "nord" (arc du fond, devant la paroi) ou "tour" (tout
## le bord). « objet » : l'objet de la région de la chambre.
## L'objet de la région passe en premier (il a toute la place).
const PLAN := [["objet", 3, "tour"], ["pilier", 2, "nord"], ["cheminee", 2, "nord"], ["motte", 4, "tour"],
	["lanterne", 4, "tour"], ["oeufs", 2, "tour"], ["boucle", 3, "tour"]]
## Objet de chaque région.
const OBJET := {"ronce": "arche", "spore": "chapeaux", "vent": "nid", "seve": "pleureuse", "aube": "geode",
	"racine": "souche"}
## Cadre de l'image de chaque sorte (px du monde, pied en 0,0).
const BOX := {
	"pilier": Rect2(-62, -182, 124, 204), "cheminee": Rect2(-62, -150, 124, 172), "motte": Rect2(-46, -44, 92, 62),
	"lanterne": Rect2(-58, -84, 116, 108), "arche": Rect2(-96, -128, 192, 150), "chapeaux": Rect2(-72, -138, 144, 160),
	"nid": Rect2(-72, -80, 144, 102), "pleureuse": Rect2(-70, -132, 140, 156), "geode": Rect2(-70, -96, 140, 118),
	"souche": Rect2(-72, -132, 144, 154), "oeufs": Rect2(-48, -44, 96, 62), "boucle": Rect2(-64, -70, 128, 88),
}
## Hauteur qui cache un personnage (fondu quand il passe derrière : flora › DecorTree.tall).
const TALL := {"pilier": 150.0, "cheminee": 112.0, "arche": 96.0, "chapeaux": 110.0, "pleureuse": 100.0,
	"souche": 100.0, "geode": 66.0}
## Suréchantillonnage de la cuisson.
const SS := 2


## Un objet des chambres : son image cuite, ou rien (sans écran).
class Objet extends Flora.DecorTree:
	var kind := "pilier"
	var region := "ronce"
	var tex: Texture2D = null

	func _draw() -> void:
		if tex != null:
			draw_texture_rect(tex, BOX[kind], false)


## Pose les objets de chaque chambre dans le calque trié (flora). Rend la liste des objets posés.
static func place(gal, map) -> Array:
	var out: Array = []
	var flora = map.main.flora if map.main != null else null
	if flora == null:
		return out
	var spots := _keep_clear(map)
	for rm in map.rooms:
		var reg := str(rm["region"])
		if reg == "" or not OBJET.has(reg):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["galeries_chambre", rm["id"]])
		var placed: Array = []
		for it in PLAN:
			var kind: String = OBJET[reg] if it[0] == "objet" else it[0]
			var got := 0
			var tries := 0
			while got < int(it[1]) and tries < 80:
				tries += 1
				var p := _spot(gal, map, rm, kind, str(it[2]), rng)
				if p == Vector2.INF or not _free(p, kind, placed, spots):
					continue
				var o := Objet.new()
				o.kind = kind
				o.region = reg
				o.position = p
				o.tree_seed = rng.randi()
				o.size = 1.0
				# Pseudo-région jamais demandée à decor_bake : l'objet se dessine lui-même.
				o.bake_region = "galeries"
				o.tall = float(TALL.get(kind, 0.0))
				var b: Rect2 = BOX[kind]
				o.set_meta("box", Rect2(b.position.x * 0.7, -o.tall, b.size.x * 0.7, o.tall) if o.tall > 0.0 else b)
				o.set_meta("foot", _foot(kind))
				flora.add_decor(o)
				# Pas le matériau ni la cuisson du décor des régions (decor_bake.prepare) : son image à lui.
				o.material = null
				o.remove_meta("cuit")
				placed.append(o)
				out.append(o)
				got += 1
	return out


## Pied (diamètre au sol) d'une sorte : écart entre objets.
static func _foot(kind: String) -> float:
	return {"pilier": 96.0, "cheminee": 92.0, "motte": 58.0, "lanterne": 54.0, "arche": 150.0, "chapeaux": 100.0,
		"nid": 100.0, "pleureuse": 96.0, "geode": 100.0, "souche": 100.0, "oeufs": 60.0, "boucle": 84.0}.get(kind, 80.0)


## Endroits à laisser dégagés : trouvailles de l'étage (niche, terriers, nid), masques.
static func _keep_clear(map) -> Array:
	var out: Array = []
	var by_id := {}
	for rm in map.rooms:
		by_id[str(rm["id"])] = rm
	var list: Array = Etages.value("curiosites", [], map.built)
	for c in list:
		if not c is Dictionary:
			continue
		var rm = by_id.get(str(c.get("chambre", "")))
		if rm != null and c.has("decalage"):
			out.append(rm["pos"] + Vector2(c["decalage"][0], c["decalage"][1]))
		for tr in c.get("trous", []):
			var rr = by_id.get(str(tr.get("chambre", "")))
			if rr != null:
				out.append(rr["pos"] + Vector2(tr["decalage"][0], tr["decalage"][1]))
	# Masques d'avant (data/masques.json : collés aux trouvailles, déjà couverts) et la niche : large marge.
	return out


## Un point du bord de la chambre pour un objet de cette sorte ; Vector2.INF si la place est mauvaise.
static func _spot(gal, map, rm: Dictionary, kind: String, where: String, rng: RandomNumberGenerator) -> Vector2:
	var rr := float(rm["r"])
	var foot := _foot(kind)
	var a := rng.randf_range(-PI + 0.3, -0.3) if where == "nord" else rng.randf() * TAU
	var d := rr - foot * 0.5 - rng.randf_range(4.0, 36.0 if where == "nord" else 60.0)
	if d < rr * 0.6:
		return Vector2.INF
	var p: Vector2 = rm["pos"] + Vector2.from_angle(a) * d * Vector2(1.0, 0.92)
	# Pas devant la bouche d'un couloir (on ne bouche pas les passages, ni les portes de racines).
	for co in map.corridors:
		var q := Geometry2D.get_closest_point_to_segment(p, co["a"], co["b"])
		if p.distance_to(q) < float(co["w"]) * 0.5 + foot * 0.5 + 26.0 and q.distance_to(rm["pos"]) > rr * 0.45:
			return Vector2.INF
	if map.keep_inside(p, 0.0).distance_to(p) > 0.5:
		return Vector2.INF
	# Ni devant ni derrière une haie de racines (elle doit rester lisible quand elle se lève) : l'image de
	# l'objet ne touche pas la palissade (racines dressées jusqu'à ~115 px au-dessus de la haie).
	if gal != null and gal.murs != null:
		var b: Rect2 = BOX[kind]
		var mine := Rect2(p + b.position, b.size).grow(-b.size.x * 0.12)
		for h in gal.murs.hedges:
			var len: float = h["a"].distance_to(h["b"])
			for k in int(len / 20.0) + 1:
				var q: Vector2 = h["a"].lerp(h["b"], minf(1.0, k * 20.0 / len))
				if mine.intersects(Rect2(q + Vector2(-26, -118), Vector2(52, 132))):
					return Vector2.INF
	return p


static func _free(p: Vector2, kind: String, placed: Array, spots: Array) -> bool:
	for s in spots:
		if p.distance_to(s) < _foot(kind) * 0.5 + 70.0:
			return false
	for o in placed:
		if p.distance_to(o.position) < (_foot(kind) + float(o.get_meta("foot"))) * 0.5:
			return false
	return true


# --- Cuisson ---

## Cuit l'image de chaque objet (une image de rendu pour tous), puis la donne à son objet.
static func bake(host: Node, objets: Array, P: Dictionary, bloom: bool) -> int:
	var bytes := 0
	if objets.is_empty() or not host.is_inside_tree() or DisplayServer.get_name() == "headless":
		return 0
	var tree := host.get_tree()
	var vps: Array = []
	for o in objets:
		var box: Rect2 = BOX[o.kind]
		var vp := SubViewport.new()
		vp.size = Vector2i((box.size * SS).ceil())
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		var pn := Painter.new()
		pn.xf = Transform2D(0.0, Vector2(SS, SS), 0.0, -box.position * SS)
		var kind: String = o.kind
		var reg: String = o.region
		var sd: int = o.tree_seed
		pn.paint = func(ci): paint(ci, kind, reg, sd, P, bloom)
		vp.add_child(pn)
		tree.root.add_child(vp)
		vps.append(vp)
	await tree.process_frame
	await RenderingServer.frame_post_draw
	for i in objets.size():
		var vt: ViewportTexture = vps[i].get_texture()
		var img: Image = vt.get_image() if vt != null else null
		vps[i].queue_free()
		var o = objets[i]
		if img == null or img.is_empty() or not is_instance_valid(o):
			continue
		img.resize(img.get_width() / SS, img.get_height() / SS, Image.INTERPOLATE_BILINEAR)
		o.tex = ImageTexture.create_from_image(img)
		o.queue_redraw()
		bytes += img.get_data_size()
	return bytes


class Painter extends Node2D:
	var paint: Callable
	var xf := Transform2D.IDENTITY

	func _draw() -> void:
		draw_set_transform_matrix(xf)
		paint.call(self)


# --- Dessin d'un objet (pied en 0,0) ---

static func paint(ci: CanvasItem, kind: String, reg: String, sd: int, P: Dictionary, bloom := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	match kind:
		"pilier":
			_pilier(ci, rng, P, reg)
		"cheminee":
			_cheminee(ci, rng, P, reg)
		"motte":
			_motte(ci, rng, P)
		"lanterne":
			_lanterne(ci, rng, P)
		"arche":
			_arche(ci, rng, P, bloom)
		"chapeaux":
			_chapeaux(ci, rng, P)
		"nid":
			_nid(ci, rng, P)
		"pleureuse":
			_pleureuse(ci, rng, P)
		"geode":
			_geode(ci, rng, P)
		"souche":
			_souche(ci, rng, P)
		"oeufs":
			_oeufs(ci, rng, P)
		"boucle":
			_boucle(ci, rng, P)


static func _clay(P: Dictionary) -> Dictionary:
	return {"clair": P["argile"], "ombre": P["argile_ombre"], "reflet": P["argile_clair"]}


static func _wood(P: Dictionary) -> Dictionary:
	return {"clair": P["bois"], "ombre": P["bois_ombre"], "reflet": P["chair"]}


## Colonne d'argile (de bas en haut : largeur w0 → w1 sur la hauteur h), ondulée, ombre à droite.
static func _column(h: float, w0: float, w1: float, sd: float) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var n := 10
	for i in n + 1:
		var u := float(i) / n
		var w := lerpf(w0, w1, u) * 0.5 * (1.0 + 0.09 * W.wave(u * 7.0, sd))
		left.append(Vector2(-w + 2.0 * W.wave(u * 5.0, sd + 3.0), -h * u))
		right.append(Vector2(w + 2.0 * W.wave(u * 5.0, sd + 7.0), -h * u))
	var pts := PackedVector2Array()
	pts.append_array(left)
	# Sommet arrondi.
	for k in range(1, 6):
		var a := PI + PI * k / 6.0
		pts.append(Vector2(cos(a) * w1 * 0.5, -h + sin(a) * w1 * 0.22))
	right.reverse()
	pts.append_array(right)
	return pts


## Un trou de ver dans l'argile (paroi verticale) : ovale sombre, lèvre claire en dessous.
static func _hole(ci: CanvasItem, p: Vector2, r: float, P: Dictionary) -> void:
	W.poly(ci, W.blob(p, r, r * 0.8, p.x, 0.15, 12), P["terre"])
	ci.draw_arc(p + Vector2(0, 0.5), r, 0.15, PI - 0.15, 8, Color(P["argile_clair"], 0.9), 1.4)


static func _pilier(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary, reg: String) -> void:
	var h := rng.randf_range(128, 166)
	var w0 := rng.randf_range(58, 72)
	var w1 := w0 * rng.randf_range(0.62, 0.78)
	var sd := rng.randf() * 50.0
	W.cast_shadow(ci, Vector2.ZERO, w0 * 1.1, h, 0.38)
	W.poly(ci, W.blob(Vector2(0, -2), w0 * 0.7, 11, sd, 0.2, 16), Color(P["argile_ombre"], 0.9))
	var body := _column(h, w0, w1, sd)
	W.part(ci, body, _clay(P), 1.6, 1.0, 0.3)
	# Ombre du côté droit (lumière en haut à gauche) et liseré clair à gauche.
	var shade := PackedVector2Array()
	for i in 11:
		var u := i / 10.0
		shade.append(Vector2(lerpf(w0, w1, u) * 0.12, -h * u))
	for i in range(10, -1, -1):
		var u := i / 10.0
		shade.append(Vector2(lerpf(w0, w1, u) * 0.5 - 2.0, -h * u))
	W.poly(ci, shade, Color(P["argile_ombre"], 0.55))
	W.brush(ci, PackedVector2Array([Vector2(-w0 * 0.38, -6), Vector2(-w1 * 0.4, -h * 0.6), Vector2(-w1 * 0.3, -h + 6)]), 3.0, Color(P["argile_clair"], 0.6), 0.6, 0.6)
	# Assises d'argile maçonnée (comme une termitière) : joints courbes.
	var rows := int(h / 22.0)
	for i in range(1, rows):
		var y := -h * float(i) / rows
		var w := lerpf(w0, w1, float(i) / rows) * 0.5
		ci.draw_arc(Vector2(0, y - 6), w * 1.02, PI * 0.2, PI * 0.8, 10, Color(P["argile_ombre"].darkened(0.3), 0.7), 1.3)
	# Dessus vu de trois quarts.
	W.poly(ci, W.blob(Vector2(0, -h), w1 * 0.46, w1 * 0.17, sd, 0.12, 14), P["argile_clair"])
	W.poly(ci, W.blob(Vector2(2, -h + 1), w1 * 0.2, w1 * 0.07, sd + 1.0, 0.12, 10), Color(P["terre"], 0.8))
	# Trous de vers et de termites.
	for i in rng.randi_range(3, 6):
		var u := rng.randf_range(0.12, 0.85)
		var x := rng.randf_range(-0.32, 0.3) * lerpf(w0, w1, u)
		_hole(ci, Vector2(x, -h * u), rng.randf_range(2.2, 4.2), P)
	# Une racine qui s'enroule autour du pilier.
	var root := PackedVector2Array()
	var turns := rng.randf_range(1.2, 1.8)
	var ph := rng.randf() * TAU
	for i in 19:
		var u := float(i) / 18.0
		var a := ph + u * turns * TAU
		if sin(a) < -0.2:
			if root.size() >= 3:
				_root_line(ci, root, 5.0, P)
			root = PackedVector2Array()
			continue
		var w := lerpf(w0, w1, u * 0.8) * 0.52
		root.append(Vector2(cos(a) * w, -h * u * 0.8 - 4.0 + sin(a) * 6.0))
	if root.size() >= 3:
		_root_line(ci, root, 5.0, P)
	_garnish(ci, rng, P, reg, h, w0, w1)


## Termitière : trois ou quatre cônes d'argile soudés, cheminées ouvertes en haut.
## Cônes d'une termitière : [x, hauteur, largeur, graine] (premiers tirages de sa graine : l'animation
## retrouve les cheminées sans l'image).
static func cones_of(rng: RandomNumberGenerator) -> Array:
	var n := rng.randi_range(3, 4)
	var cones: Array = []
	for i in n:
		var x := (float(i) - (n - 1) * 0.5) * rng.randf_range(16, 22) + rng.randf_range(-4, 4)
		var h := rng.randf_range(54, 124) * (1.0 - 0.35 * absf(float(i) - (n - 1) * 0.5) / n)
		cones.append([x, h, rng.randf_range(22, 34), rng.randf() * 40.0])
	return cones


static func _cheminee(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary, reg: String) -> void:
	var cones := cones_of(rng)
	var hmax := 0.0
	for c in cones:
		hmax = maxf(hmax, c[1])
	W.cast_shadow(ci, Vector2.ZERO, 96.0, hmax, 0.36)
	W.part(ci, W.blob(Vector2(0, -12), 48, 20, 3.0, 0.12, 20), _clay(P), 1.4, 1.0, 0.2)
	# Du plus haut (au fond) au plus bas.
	cones.sort_custom(func(x, y): return x[1] > y[1])
	for c in cones:
		var base := Vector2(c[0], -4)
		var body := _column(c[1], c[2], c[2] * 0.3, c[3])
		var moved := PackedVector2Array()
		for q in body:
			moved.append(q + base)
		W.part(ci, moved, _clay(P), 1.4, 1.0, 0.3)
		var top: Vector2 = base + Vector2(0, -c[1])
		W.poly(ci, W.blob(top + Vector2(0, 1), c[2] * 0.16, c[2] * 0.08, c[3], 0.1, 10), P["terre"])
		ci.draw_line(base + Vector2(c[2] * 0.22, -4), top + Vector2(c[2] * 0.1, 6), Color(P["argile_ombre"], 0.6), c[2] * 0.22)
		for k in 2:
			var u := rng.randf_range(0.25, 0.7)
			_hole(ci, base + Vector2(rng.randf_range(-0.2, 0.2) * c[2], -c[1] * u), rng.randf_range(2.0, 3.2), P)
	_garnish(ci, rng, P, reg, hmax * 0.8, 70.0, 30.0)


## Racine roulée : trait d'encre, bois, reflet (comme les palissades).
static func _root_line(ci: CanvasItem, pts: PackedVector2Array, w: float, P: Dictionary) -> void:
	W.brush(ci, pts, w + 3.0, P["trait"], 0.6, 0.6)
	W.brush(ci, pts, w, P["bois"], 0.6, 0.6)
	var hi := PackedVector2Array()
	for q in pts:
		hi.append(q + Vector2(-w * 0.2, -w * 0.25))
	W.brush(ci, hi, w * 0.35, Color(P["chair"], 0.55), 0.6, 0.6)


## Marque de la région sur un pilier ou une cheminée (hauteur h, largeurs w0 en bas, w1 en haut).
static func _garnish(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary, reg: String, h: float, w0: float, w1: float) -> void:
	match reg:
		"ronce":
			# Une ronce qui grimpe : tige, épines, deux baies.
			var pts := PackedVector2Array()
			for i in 9:
				var u := float(i) / 8.0
				pts.append(Vector2(lerpf(-w0 * 0.42, w1 * 0.3, u) + sin(u * 9.0) * 6.0, -u * h * 0.75))
			W.brush(ci, pts, 3.4, P["trait"], 0.4, 0.8)
			W.brush(ci, pts, 2.2, P["bois_ombre"].lerp(P["baie"], 0.25), 0.4, 0.8)
			for i in range(1, 8):
				var q := pts[i]
				var side := 1.0 if i % 2 == 0 else -1.0
				W.poly(ci, PackedVector2Array([q + Vector2(0, -2), q + Vector2(side * 7, -4), q + Vector2(0, 2)]), P["epine"])
			for i in 2:
				var q := pts[3 + i * 3] + Vector2(5, 3)
				ci.draw_circle(q, 3.6, P["trait"])
				ci.draw_circle(q, 2.8, P["baie"])
				ci.draw_circle(q + Vector2(-0.9, -0.9), 0.9, P["lueur"])
		"spore":
			# Consoles (polypores) en escalier sur le flanc.
			for i in rng.randi_range(2, 4):
				var y := -h * rng.randf_range(0.25, 0.8)
				var side := -1.0 if i % 2 == 0 else 1.0
				var x := side * lerpf(w0, w1, -y / h) * 0.42
				var c := Vector2(x + side * 6.0, y)
				var r := rng.randf_range(8, 13)
				W.part(ci, W.blob(c, r, r * 0.42, c.x, 0.15, 14), {"clair": P["spore_chapeau"], "ombre": P["spore_ombre"], "reflet": P["chair"]}, 1.2, 1.0, 0.5)
				ci.draw_arc(c + Vector2(0, 1), r * 0.8, 0.2, PI - 0.2, 8, Color(P["chair"], 0.6), 1.0)
		"vent":
			# Une plume prise dans l'argile, une pelote au pied.
			var base := Vector2(rng.randf_range(-0.2, 0.2) * w1, -h * rng.randf_range(0.45, 0.7))
			_feather(ci, base, Vector2.from_angle(-PI * 0.5 + rng.randf_range(-0.7, 0.7)) * 30.0, P)
			_pellet(ci, Vector2(w0 * 0.45, 4), rng, P)
		"seve":
			# Coulure ambrée sur la face, goutte pendante.
			var x := rng.randf_range(-0.2, 0.15) * w0
			var top := Vector2(x, -h * rng.randf_range(0.55, 0.8))
			var pts := PackedVector2Array([top, top + Vector2(2, h * 0.2), top + Vector2(-1, h * 0.38), top + Vector2(1, h * 0.5)])
			W.brush(ci, pts, 6.0, P["seve"], 0.5, 1.0)
			W.brush(ci, pts, 2.0, Color(P["seve_clair"], 0.8), 0.3, 1.0)
			ci.draw_circle(pts[3] + Vector2(0, 4), 3.0, P["seve"])
			ci.draw_circle(pts[3] + Vector2(-0.8, 3), 1.1, P["seve_clair"])
		"aube":
			for i in rng.randi_range(2, 3):
				var c := Vector2(rng.randf_range(-0.35, 0.35) * w1, -h * rng.randf_range(0.2, 0.75))
				_crystal(ci, c, rng.randf_range(8, 14), rng.randf_range(-0.7, 0.7), P)
		"racine":
			# Plaques de pierre : l'argile se pétrifie par endroits.
			for i in rng.randi_range(2, 3):
				var c := Vector2(rng.randf_range(-0.3, 0.3) * w1, -h * rng.randf_range(0.15, 0.7))
				var r := rng.randf_range(9, 15)
				W.part(ci, W.blob(c, r, r * 0.7, c.x, 0.3, 8), {"clair": P["pierre"], "ombre": P["pierre"].darkened(0.4), "reflet": P["pierre_clair"]}, 1.2, 1.0, 0.4)
				ci.draw_line(c + Vector2(-r * 0.5, -1), c + Vector2(r * 0.4, 2), Color(P["trait"], 0.6), 1.0)


static func _feather(ci: CanvasItem, base: Vector2, d: Vector2, P: Dictionary) -> void:
	var n := d.orthogonal().normalized()
	var tip := base + d
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 7:
		var u := float(i) / 6.0
		var w := sin(u * PI) * d.length() * 0.18
		left.append(base.lerp(tip, u) + n * w)
		right.append(base.lerp(tip, u) - n * w * 0.8)
	right.reverse()
	left.append_array(right)
	W.part(ci, left, {"clair": P["plume"], "ombre": P["plume_ombre"], "reflet": P["lueur"]}, 1.0, 1.0, 0.4)
	W.brush(ci, PackedVector2Array([base - d * 0.15, tip]), 1.2, P["plume_ombre"].darkened(0.3), 0.0, 1.0)
	for i in 3:
		var q := base.lerp(tip, 0.3 + i * 0.2)
		ci.draw_line(q, q + n * d.length() * 0.12 + d * 0.06, Color(P["plume_ombre"], 0.7), 1.0)


static func _pellet(ci: CanvasItem, c: Vector2, rng: RandomNumberGenerator, P: Dictionary) -> void:
	var r := rng.randf_range(6, 9)
	W.part(ci, W.blob(c, r * 1.3, r * 0.75, c.x, 0.25, 12), {"clair": P["plume_ombre"], "ombre": P["plume_ombre"].darkened(0.45), "reflet": P["plume"]}, 1.0, 1.0, 0.3)
	for i in 3:
		ci.draw_line(c + Vector2(rng.randf_range(-r, r * 0.5), rng.randf_range(-r * 0.4, r * 0.2)), c + Vector2(rng.randf_range(-r * 0.3, r), rng.randf_range(-r * 0.3, r * 0.3)), Color(P["plume"], 0.8), 1.0)


static func _crystal(ci: CanvasItem, c: Vector2, h: float, lean: float, P: Dictionary) -> void:
	var up := Vector2.from_angle(-PI * 0.5 + lean)
	var n := up.orthogonal()
	var w := h * 0.28
	var pts := PackedVector2Array([c - n * w, c - n * w + up * h * 0.75, c + up * h, c + n * w + up * h * 0.75, c + n * w])
	W.part(ci, pts, {"clair": P["verre"], "ombre": P["verre"].darkened(0.35), "reflet": P["verre_clair"]}, 1.1, 1.0, 0.9)
	ci.draw_line(c + up * h * 0.1, c + up * h * 0.92, Color(P["verre_clair"], 0.8), 1.0)


static func _motte(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	var r := rng.randf_range(24, 32)
	W.cast_shadow(ci, Vector2.ZERO, r * 2.0, 18.0, 0.3)
	W.part(ci, W.blob(Vector2(0, -8), r, r * 0.55, rng.randf() * 9.0, 0.2, 18), _clay(P), 1.3, 1.0, 0.3)
	var hole := Vector2(rng.randf_range(-4, 4), -12)
	W.poly(ci, W.blob(hole, r * 0.36, r * 0.2, hole.x, 0.12, 12), P["terre"])
	ci.draw_arc(hole + Vector2(0, 1), r * 0.36, 0.2, PI - 0.2, 8, P["argile_clair"], 1.6)
	# Déblais : grains d'argile.
	for i in 7:
		var q := Vector2(rng.randf_range(-r * 1.3, r * 1.3), rng.randf_range(-2, 8))
		ci.draw_circle(q, rng.randf_range(1.5, 3.0), P["argile_clair"] if i % 2 == 0 else P["argile"])


## Nid de vers luisants : boule d'argile percée, larves lumineuses aux trous, halo ambré (cuit).
static func _lanterne(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	var c := Vector2(0, -30)
	Ink.halo(ci, c, 62.0, P["ver"], 1.5)
	W.cast_shadow(ci, Vector2.ZERO, 40.0, 30.0, 0.3)
	W.part(ci, W.blob(c, 20, 24, rng.randf() * 9.0, 0.14, 18), _clay(P), 1.3, 1.0, 0.3)
	W.part(ci, W.blob(Vector2(0, -6), 26, 9, 2.0, 0.2, 14), _clay(P), 1.2, 1.0, 0.2)
	for i in rng.randi_range(4, 6):
		var q := c + Vector2(rng.randf_range(-11, 11), rng.randf_range(-15, 13))
		W.poly(ci, W.blob(q, 3.6, 3.0, q.x, 0.1, 10), P["terre"])
		ci.draw_circle(q, 6.0, Color(P["ver"], 0.25))
		ci.draw_circle(q + Vector2(0, 0.5), 2.2, P["ver"])
		ci.draw_circle(q + Vector2(-0.6, -0.2), 0.9, P["lueur"])
	# Un ver sorti, qui pend.
	var a := c + Vector2(rng.randf_range(-12, 12), 14)
	var pts := PackedVector2Array([a, a + Vector2(2, 6), a + Vector2(-1, 12)])
	W.brush(ci, pts, 3.2, P["ver"], 1.0, 0.4)


static func _arche(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary, bloom: bool) -> void:
	var span := rng.randf_range(110, 150)
	var h := rng.randf_range(70, 100)
	var a := Vector2(-span * 0.5, 0)
	var b := Vector2(span * 0.5, 4)
	W.cast_shadow(ci, Vector2.ZERO, span, h * 0.5, 0.32)
	for i in 2:
		var off := Vector2(0, i * 7.0)
		var pts := W.curve(a + off + Vector2(i * 9, 0), Vector2(rng.randf_range(-14, 14), -h * 1.7 + i * 30.0), b + off - Vector2(i * 6, 0), 14)
		_root_line(ci, pts, 10.0 - i * 3.0, P)
		for k in range(1, pts.size() - 1):
			var q := pts[k]
			var side := 1.0 if k % 2 == 0 else -1.0
			var tng := (pts[k + 1] - pts[k - 1]).normalized()
			var nn := tng.orthogonal() * side
			W.poly(ci, PackedVector2Array([q + tng * 3.0 + nn * 3.0, q + nn * 11.0 + tng * 2.0, q - tng * 3.0 + nn * 3.0]), P["epine"])
			if k % 4 == 2:
				var bq := q + nn * 8.0 + Vector2(0, 3)
				ci.draw_circle(bq, 4.2, P["trait"])
				ci.draw_circle(bq, 3.3, P["baie"])
				ci.draw_circle(bq + Vector2(-1, -1), 1.1, P["lueur"])
			if bloom and k % 5 == 3:
				W.flower(ci, q + nn * 6.0, 5.0, P["lueur"], P["baie"], float(k))
	# Mottes soulevées aux deux pieds.
	for q in [a, b]:
		W.part(ci, W.blob(q + Vector2(0, 2), 20, 9, q.x, 0.25, 14), _clay(P), 1.2, 1.0, 0.3)


static func _chapeaux(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	W.cast_shadow(ci, Vector2.ZERO, 110.0, 80.0, 0.34)
	W.part(ci, W.blob(Vector2(0, -6), 50, 16, rng.randf() * 9.0, 0.18, 18), _clay(P), 1.3, 1.0, 0.2)
	var n := rng.randi_range(3, 5)
	var caps: Array = []
	for i in n:
		caps.append([rng.randf_range(-36, 36), rng.randf_range(40, 120), rng.randf_range(14, 26), rng.randf_range(-0.25, 0.25)])
	caps.sort_custom(func(x, y): return x[1] > y[1])
	var cap := {"clair": P["spore_chapeau"], "ombre": P["spore_ombre"], "reflet": P["chair"]}
	var stem := {"clair": P["chair"], "ombre": P["chair_ombre"], "reflet": P["lueur"]}
	for c in caps:
		var base := Vector2(c[0], -8)
		var top := base + Vector2(c[3] * c[1], -c[1])
		var sw: float = c[2] * 0.26
		var st := PackedVector2Array([base + Vector2(-sw * 1.2, 0), top + Vector2(-sw * 0.8, 0), top + Vector2(sw * 0.8, 0), base + Vector2(sw * 1.2, 0)])
		W.part(ci, st, stem, 1.1, 1.0, 0.4)
		# Dessous à lamelles, puis le chapeau bombé.
		W.poly(ci, W.blob(top + Vector2(0, 2), c[2], c[2] * 0.22, top.x, 0.06, 18), P["chair_ombre"])
		for k in 7:
			var u := (float(k) / 6.0 - 0.5) * 1.6
			ci.draw_line(top + Vector2(0, 1), top + Vector2(u * c[2] * 0.6, 3.5), Color(P["trait"], 0.5), 1.0)
		var dome := PackedVector2Array()
		for k in 13:
			var a := PI + PI * k / 12.0
			dome.append(top + Vector2(cos(a) * c[2], sin(a) * c[2] * 0.62))
		W.part(ci, dome, cap, 1.3, 1.0, 0.6)
		for k in 3:
			ci.draw_circle(top + Vector2(rng.randf_range(-0.55, 0.55) * c[2], -rng.randf_range(0.15, 0.45) * c[2]), rng.randf_range(1.2, 2.4), Color(P["chair"], 0.7))
	# Petits chapeaux au pied.
	for i in 4:
		var q := Vector2(rng.randf_range(-44, 44), rng.randf_range(-6, 6))
		W.brush(ci, PackedVector2Array([q, q + Vector2(0, -8)]), 2.0, P["chair"], 1.0, 1.0)
		W.part(ci, W.blob(q + Vector2(0, -8), 5, 3, q.x, 0.1, 10), cap, 0.9, 1.0, 0.5)


static func _nid(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	W.cast_shadow(ci, Vector2.ZERO, 120.0, 40.0, 0.32)
	var c := Vector2(0, -22)
	# Fond du nid (creux sombre), puis la couronne de racines tressées.
	W.part(ci, W.blob(c + Vector2(0, 6), 52, 26, 1.0, 0.12, 22), _wood(P), 1.4, 1.0, 0.2)
	W.poly(ci, W.blob(c, 40, 15, 2.0, 0.1, 20), P["terre"])
	for k in 9:
		ci.draw_circle(c + Vector2(rng.randf_range(-26, 26), rng.randf_range(-4, 7)), rng.randf_range(2.0, 4.0), Color(P["plume"], 0.35))
	for i in 7:
		var a0 := rng.randf() * TAU
		var pts := PackedVector2Array()
		for k in 8:
			var a := a0 + k * 0.32
			pts.append(c + Vector2(cos(a) * 48.0, sin(a) * 20.0 + 6.0) + Vector2(0, rng.randf_range(-2, 2)))
		_root_line(ci, pts, 4.0, P)
	# Plumes plantées dans le bord, une pelote, une plume tombée.
	for i in rng.randi_range(4, 6):
		var a := rng.randf_range(-PI, 0.0)
		var base := c + Vector2(cos(a) * 44.0, sin(a) * 16.0)
		_feather(ci, base, Vector2.from_angle(a * 0.6 - PI * 0.3) * rng.randf_range(22, 34), P)
	_pellet(ci, Vector2(-44, 6), rng, P)
	_feather(ci, Vector2(30, 10), Vector2(22, -6), P)


static func _pleureuse(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	var h := rng.randf_range(80, 110)
	W.cast_shadow(ci, Vector2.ZERO, 90.0, h, 0.34)
	# Flaque de sève figée au pied.
	W.poly(ci, W.blob(Vector2(10, 4), 40, 11, 4.0, 0.2, 20), Color(P["trait"], 0.6))
	W.poly(ci, W.blob(Vector2(9, 3), 36, 9, 5.0, 0.2, 18), P["seve"].darkened(0.3))
	W.poly(ci, W.blob(Vector2(4, 2), 22, 5, 6.0, 0.2, 14), Color(P["seve"], 0.8))
	W.brush(ci, PackedVector2Array([Vector2(-18, 0), Vector2(6, -3), Vector2(30, 0)]), 2.0, Color(P["seve_clair"], 0.8), 0.5, 0.5)
	# Souche de racine qui sort de l'argile et se recourbe.
	var pts := PackedVector2Array([Vector2(-14, 0), Vector2(-18, -h * 0.5), Vector2(-4, -h), Vector2(18, -h * 0.92), Vector2(26, -h * 0.7)])
	_root_line(ci, pts, 18.0, P)
	W.part(ci, W.blob(Vector2(-14, -2), 26, 10, 1.0, 0.2, 14), _clay(P), 1.2, 1.0, 0.3)
	# Elle pleure : gouttes et coulures d'ambre.
	for i in 3:
		var q: Vector2 = pts[3].lerp(pts[4], 0.3 * i) + Vector2(0, 6)
		var d := PackedVector2Array([q, q + Vector2(1, 10 + i * 6), q + Vector2(0, 16 + i * 10)])
		W.brush(ci, d, 3.6, P["seve"], 0.4, 1.0)
		ci.draw_circle(d[2] + Vector2(0, 3), 2.6, P["seve"])
		ci.draw_circle(d[2] + Vector2(-0.7, 2.2), 0.9, P["seve_clair"])
	for i in 4:
		var q := Vector2(rng.randf_range(-40, 50), rng.randf_range(-2, 10))
		ci.draw_circle(q, rng.randf_range(2.0, 4.0), P["seve"])
		ci.draw_circle(q + Vector2(-0.8, -0.8), 1.0, P["seve_clair"])


static func _geode(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	W.cast_shadow(ci, Vector2.ZERO, 110.0, 50.0, 0.32)
	var c := Vector2(0, -26)
	W.part(ci, W.blob(c, 54, 34, rng.randf() * 9.0, 0.12, 22), _clay(P), 1.5, 1.0, 0.3)
	# La coque fendue : l'intérieur creux, tapissé de cristaux.
	W.poly(ci, W.blob(c + Vector2(4, -4), 38, 22, 2.0, 0.18, 20), P["argile_ombre"].darkened(0.4))
	var crys: Array = []
	for i in 11:
		var a := rng.randf_range(-PI, PI)
		crys.append([c + Vector2(4, -4) + Vector2(cos(a) * 26.0, sin(a) * 12.0), rng.randf_range(10, 22), -cos(a) * 0.5])
	crys.sort_custom(func(x, y): return x[0].y < y[0].y)
	for k in crys:
		_crystal(ci, k[0], k[1], k[2], P)
	Ink.halo(ci, c + Vector2(4, -10), 40.0, P["verre_clair"], 0.35)
	# Éclats tombés au pied.
	for i in 3:
		_crystal(ci, Vector2(rng.randf_range(-56, 56), rng.randf_range(0, 8)), rng.randf_range(6, 10), rng.randf_range(-1.0, 1.0), P)


static func _souche(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	var h := rng.randf_range(82, 112)
	W.cast_shadow(ci, Vector2.ZERO, 100.0, h, 0.34)
	var stone := {"clair": P["pierre"], "ombre": P["pierre"].darkened(0.42), "reflet": P["pierre_clair"]}
	# Contreforts de racines pétrifiées.
	for s in [-1.0, 1.0]:
		var pts := PackedVector2Array([Vector2(s * 50, 6), Vector2(s * 30, -6), Vector2(s * 14, -30)])
		W.brush(ci, pts, 15.0, P["trait"], 0.8, 0.2)
		W.brush(ci, pts, 12.0, P["pierre"].darkened(0.2), 0.8, 0.2)
	var body := _column(h, 52, 38, rng.randf() * 30.0)
	W.part(ci, body, stone, 1.5, 1.0, 0.3)
	# Cassure du haut (bois devenu pierre) : cernes.
	W.poly(ci, W.blob(Vector2(0, -h), 19, 7, 1.0, 0.2, 14), P["pierre_clair"])
	for r in [5.0, 10.0, 15.0]:
		ci.draw_arc(Vector2(0, -h), r, 0.0, TAU, 16, Color(P["pierre"].darkened(0.3), 0.7), 1.0)
	# Écorce : longues fentes verticales, fissures.
	for i in 6:
		var x := rng.randf_range(-20, 18)
		var y0 := -rng.randf_range(8, 30)
		var y1 := y0 - rng.randf_range(24, h * 0.6)
		W.brush(ci, PackedVector2Array([Vector2(x, y0), Vector2(x + rng.randf_range(-3, 3), (y0 + y1) * 0.5), Vector2(x + rng.randf_range(-2, 2), y1)]), 1.6, Color(P["trait"], 0.65), 0.5, 0.8)
	# L'argile remonte encore sur le pied.
	W.part(ci, W.blob(Vector2(0, -2), 36, 10, 1.0, 0.25, 14), _clay(P), 1.1, 1.0, 0.2)


## Couvain de termites : coupe d'argile pleine d'œufs pâles, deux ouvrières.
static func _oeufs(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	W.cast_shadow(ci, Vector2.ZERO, 70.0, 18.0, 0.3)
	W.part(ci, W.blob(Vector2(0, -8), 34, 15, rng.randf() * 9.0, 0.15, 18), _clay(P), 1.3, 1.0, 0.3)
	W.poly(ci, W.blob(Vector2(0, -12), 26, 9, 2.0, 0.12, 16), P["argile_ombre"].darkened(0.3))
	var eggs: Array = []
	for i in 14:
		eggs.append(Vector2(rng.randf_range(-20, 20), rng.randf_range(-19, -8)))
	eggs.sort_custom(func(a, b): return a.y < b.y)
	var egg := {"clair": P["chair"], "ombre": P["chair_ombre"], "reflet": P["lueur"]}
	for e in eggs:
		W.part(ci, W.blob(e, 4.2, 2.8, e.x, 0.05, 10, rng.randf_range(-0.5, 0.5)), egg, 0.8, 1.0, 0.7)
	for i in 2:
		_termite(ci, Vector2(rng.randf_range(-30, 30), rng.randf_range(0, 8)), rng.randf() * TAU, P)


## Une termite ouvrière (vue de dessus, 3/4) : tête rousse, corps pâle.
static func _termite(ci: CanvasItem, p: Vector2, a: float, P: Dictionary) -> void:
	var d := Vector2.from_angle(a)
	for k in 3:
		var q := p - d * (k * 3.2)
		ci.draw_circle(q, 2.6 - k * 0.3 + 0.8, P["trait"])
		ci.draw_circle(q, 2.6 - k * 0.3, P["chair"] if k > 0 else P["argile"])
	var n := d.orthogonal()
	for s in [-1.0, 1.0]:
		ci.draw_line(p - d * 3.0, p - d * 3.0 + n * s * 4.0 + d * 1.0, P["trait"], 0.8)


## Boucle de racine qui sort de l'argile et y replonge, radicelles, motte à chaque bout.
static func _boucle(ci: CanvasItem, rng: RandomNumberGenerator, P: Dictionary) -> void:
	var span := rng.randf_range(60, 96)
	var h := rng.randf_range(34, 56)
	var a := Vector2(-span * 0.5, 0)
	var b := Vector2(span * 0.5, rng.randf_range(-4, 4))
	W.cast_shadow(ci, Vector2.ZERO, span, h * 0.4, 0.28)
	var pts := W.curve(a, Vector2(rng.randf_range(-12, 12), -h * 1.8), b, 12)
	_root_line(ci, pts, rng.randf_range(7, 10), P)
	for k in 3:
		var q: Vector2 = pts[3 + k * 3]
		W.brush(ci, PackedVector2Array([q, q + Vector2(rng.randf_range(-6, 6), 8), q + Vector2(rng.randf_range(-8, 8), 16)]), 1.3, P["bois_ombre"], 1.0, 0.0)
	for q in [a, b]:
		W.part(ci, W.blob(q + Vector2(0, 2), 13, 6, q.x, 0.25, 12), _clay(P), 1.1, 1.0, 0.3)


# --- Jonchée du sol, par chambre (cuite avec les carreaux) ---

## Ce qui jonche le sol de la chambre (pc : pièce d'etage_galeries, ses fonctions de tirage). Appelé par
## etage_galeries._draw_piece.
static func paint_floor(ci: CanvasItem, gal, pc: Dictionary, rng: RandomNumberGenerator, P: Dictionary) -> void:
	var reg := str(pc.get("region", ""))
	var k := PI * float(pc["r"]) * float(pc["r"]) / (PI * 340.0 * 340.0)
	# Plaques d'argile craquelée au pied des parois (anneau du bord).
	for j in int(9 * k) + 3:
		var a := rng.randf() * TAU
		var p: Vector2 = pc["center"] + Vector2.from_angle(a) * (float(pc["r"]) - rng.randf_range(24, 70))
		if not gal._walk(p, 10.0) or gal._in_face(p):
			continue
		var r := rng.randf_range(20, 38)
		W.poly(ci, W.blob(p, r, r * 0.55, p.x, 0.25, 16), Color(P["argile"].darkened(0.35), 0.45))
		for s in 4:
			var d := Vector2.from_angle(rng.randf() * TAU)
			W.brush(ci, PackedVector2Array([p, p + d * r * 0.4 + d.orthogonal() * 3.0, p + d * r * 0.8]), 1.4, Color(P["trait"], 0.55))
	match reg:
		"ronce":
			for j in int(16 * k) + 4:
				var p: Vector2 = gal._inside_piece(pc, rng, 18.0)
				var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10, 22)
				W.brush(ci, PackedVector2Array([p, p + d]), 2.6, P["trait"], 0.0, 0.6)
				W.brush(ci, PackedVector2Array([p, p + d]), 1.6, P["bois_ombre"].lerp(P["baie"], 0.3), 0.0, 0.6)
				W.poly(ci, PackedVector2Array([p + d * 0.5, p + d * 0.5 + d.orthogonal().normalized() * 5.0, p + d * 0.62]), P["epine"])
				if j % 3 == 0:
					ci.draw_circle(p + d + Vector2(2, 2), 2.8, P["trait"])
					ci.draw_circle(p + d + Vector2(2, 2), 2.1, P["baie"])
		"spore":
			# Ronds de sorcière : cercles de petits chapeaux ; poussière de spores.
			for j in int(3 * k) + 1:
				var c: Vector2 = gal._inside_piece(pc, rng, 60.0)
				var rr := rng.randf_range(22, 38)
				for s in 11:
					var q := c + Vector2.from_angle(TAU * s / 11.0 + rng.randf() * 0.2) * Vector2(rr, rr * 0.55)
					W.brush(ci, PackedVector2Array([q, q + Vector2(0, -5)]), 1.6, P["chair"], 1.0, 1.0)
					W.poly(ci, W.blob(q + Vector2(0, -5), 3.4, 2.0, q.x, 0.1, 8), P["spore_chapeau"])
			for j in int(14 * k) + 4:
				var p: Vector2 = gal._inside_piece(pc, rng, 12.0)
				W.poly(ci, W.blob(p, rng.randf_range(10, 22), rng.randf_range(5, 10), p.x, 0.3, 12), Color(P["spore_chapeau"], 0.14))
		"vent":
			for j in int(10 * k) + 3:
				var p: Vector2 = gal._inside_piece(pc, rng, 16.0)
				_feather(ci, p, Vector2.from_angle(rng.randf() * TAU) * Vector2(1.0, 0.5) * rng.randf_range(14, 24), P)
			for j in int(6 * k) + 2:
				_pellet(ci, gal._inside_piece(pc, rng, 16.0), rng, P)
		"seve":
			for j in int(18 * k) + 5:
				var p: Vector2 = gal._inside_piece(pc, rng, 12.0)
				if j % 4 == 0:
					W.poly(ci, W.blob(p, rng.randf_range(10, 18), rng.randf_range(4, 7), p.x, 0.25, 12), Color(P["seve"].darkened(0.3), 0.55))
				ci.draw_circle(p, rng.randf_range(1.8, 3.4), P["seve"])
				ci.draw_circle(p + Vector2(-0.7, -0.7), 0.9, P["seve_clair"])
		"aube":
			for j in int(16 * k) + 4:
				var p: Vector2 = gal._inside_piece(pc, rng, 12.0)
				var r := rng.randf_range(3, 6)
				var a := rng.randf() * TAU
				var pts := PackedVector2Array([p + Vector2.from_angle(a) * r, p + Vector2.from_angle(a + 2.2) * r * 0.6, p + Vector2.from_angle(a + 3.9) * r * 0.8])
				W.poly(ci, pts, P["verre"])
				ci.draw_line(pts[0], pts[1], P["verre_clair"], 1.0)
				if j % 4 == 0:
					Ink.halo(ci, p, 10.0, P["verre_clair"], 0.3)
		"racine":
			for j in int(16 * k) + 4:
				var p: Vector2 = gal._inside_piece(pc, rng, 12.0)
				var r := rng.randf_range(4, 9)
				W.part(ci, W.blob(p, r, r * 0.6, p.x, 0.35, 7), {"clair": P["pierre"], "ombre": P["pierre"].darkened(0.4), "reflet": P["pierre_clair"]}, 0.9, 1.0, 0.3)


# --- Ce qui vit dans les chambres (dessiné à chaque image, seulement à l'écran) ---

## Animations des chambres : vers luisants qui battent dans leurs nids, poussière qui sort des termitières,
## spores qui montent des chapeaux, gouttes de sève qui tombent, éclats qui scintillent dans les géodes,
## plume qui descend près des nids, grains de pierre qui s'effritent ; dans chaque chambre, terre qui
## s'éboule de la lèvre, vers luisants qui rampent et file de termites. Rien n'est cuit : seuls les
## éléments près de l'écran se dessinent (un nœud pour tout l'étage).
class Vie extends Node2D:
	var P: Dictionary = {}
	var t := 0.0
	## [sorte, position, données] : sources tirées des objets et des chambres.
	var spots: Array = []
	## Sources dessinées à la dernière image (banc, tests).
	var drawn := 0
	## Ce script (ses fonctions statiques : cônes des termitières, dessin d'une termite).
	var C = null

	func setup(objets: Array, rooms: Array, pal: Dictionary) -> void:
		C = load("res://scripts/etage_galeries_chambres.gd")
		P = pal
		spots = []
		for o in objets:
			var rng := RandomNumberGenerator.new()
			rng.seed = o.tree_seed
			match str(o.kind):
				"lanterne":
					spots.append(["lanterne", o.position, {"ph": float(o.tree_seed % 100) * 0.13}])
				"cheminee":
					var tops: Array = []
					for c in C.cones_of(rng):
						tops.append(Vector2(c[0], -4.0 - c[1]))
					spots.append(["cheminee", o.position, {"tops": tops, "ph": float(o.tree_seed % 97) * 0.11}])
				"chapeaux":
					spots.append(["spores", o.position, {"ph": float(o.tree_seed % 89) * 0.17}])
				"pleureuse":
					var h := rng.randf_range(80, 110)
					spots.append(["goutte", o.position, {"h": h, "ph": float(o.tree_seed % 83) * 0.07}])
				"geode":
					spots.append(["eclats", o.position, {"ph": float(o.tree_seed % 79) * 0.19}])
				"nid":
					spots.append(["plume", o.position, {"ph": float(o.tree_seed % 73) * 0.23}])
				"souche":
					spots.append(["grains", o.position + Vector2(0, -90), {"ph": float(o.tree_seed % 71) * 0.1}])
				"oeufs":
					spots.append(["termites", o.position + Vector2(0, -6), {"r": 30.0, "n": 3, "ph": float(o.tree_seed % 67) * 0.3}])
		for i in rooms.size():
			var rm: Dictionary = rooms[i]
			if str(rm["region"]) == "":
				continue
			var r := float(rm["r"])
			for k in 3:
				var a := -PI * 0.5 + (float(k) - 1.0) * 0.55
				spots.append(["eboulis", rm["pos"] + Vector2.from_angle(a) * r * Vector2(1.0, 0.98), {"ph": i * 1.7 + k * 2.3}])
			for k in 2:
				spots.append(["ver", rm["pos"], {"r": r * (0.62 + 0.12 * k), "ph": i * 2.1 + k * 3.0, "dir": 1.0 if k == 0 else -1.0}])
			spots.append(["termites", rm["pos"] + Vector2.from_angle(i * 1.3) * r * 0.5, {"r": 46.0, "n": 5, "ph": float(i)}])

	var _acc := 0.0
	## Redessin à 20 images/s au plus (tout bouge lentement) et seulement s'il y a quelque chose à l'écran.
	const STEP := 1.0 / 20.0
	var _was_drawn := true

	func _process(delta: float) -> void:
		t += delta
		_acc += delta
		if _acc < STEP:
			return
		_acc = fmod(_acc, STEP)
		if _was_drawn or Engine.get_process_frames() % 12 == 0:
			queue_redraw()

	func _view() -> Rect2:
		var vp := get_viewport()
		var cam := vp.get_camera_2d() if vp != null else null
		if cam == null:
			return Rect2(-1.0e6, -1.0e6, 2.0e6, 2.0e6)
		var size := vp.get_visible_rect().size / cam.zoom
		return Rect2(cam.get_screen_center_position() - size * 0.5, size).grow(160.0)

	func _draw() -> void:
		var view := _view()
		drawn = 0
		for s in spots:
			var at: Vector2 = s[1]
			if s[0] == "ver":
				# Le ver tourne sur un cercle : seulement si sa tête est près de l'écran.
				var d: Dictionary = s[2]
				at = at + Vector2.from_angle(d["ph"] + t * 0.05 * d["dir"]) * d["r"] * Vector2(1.0, 0.92)
			if not view.has_point(at):
				continue
			drawn += 1
			var d: Dictionary = s[2]
			var ph: float = d["ph"]
			match str(s[0]):
				"lanterne":
					_lanterne(at, ph)
				"cheminee":
					for i in d["tops"].size():
						_wisp(at + d["tops"][i], ph + i * 0.9)
				"spores":
					_spores(at, ph)
				"goutte":
					_goutte(at, d["h"], ph)
				"eclats":
					_eclats(at, ph)
				"plume":
					_plume(at, ph)
				"grains":
					_grains(at, ph, P["pierre_clair"])
				"eboulis":
					_grains(at, ph, P["argile_clair"])
				"ver":
					_ver(s[1], d["r"], ph, d["dir"])
				"termites":
					_file(at, d["r"], int(d["n"]), ph)
		_was_drawn = drawn > 0

	## Le nid bat comme un cœur : halo qui respire, larves qui s'allument tour à tour.
	func _lanterne(at: Vector2, ph: float) -> void:
		var c := at + Vector2(0, -30)
		var k := 0.5 + 0.5 * sin(t * 2.2 + ph)
		# Deux cercles seulement (le halo fixe est cuit dans l'image du nid) : il respire par-dessus.
		draw_circle(c, 40.0 + 12.0 * k, Color(P["ver"], 0.05 + 0.07 * k))
		draw_circle(c, 22.0 + 6.0 * k, Color(P["ver"], 0.06 + 0.1 * k))
		for i in 3:
			var u := fposmod(t * 0.35 + ph + i * 0.33, 1.0)
			var a := ph * 3.0 + i * 2.1 + t * 0.6
			var q := c + Vector2(cos(a) * (26.0 + 10.0 * u), -18.0 * u + sin(a) * 8.0)
			var al := sin(u * PI)
			draw_circle(q, 3.2, Color(P["ver"], 0.25 * al))
			draw_circle(q, 1.3, Color(P["lueur"], 0.9 * al))

	## Bouffée de poussière qui sort d'une cheminée de termitière et se défait.
	func _wisp(top: Vector2, ph: float) -> void:
		for i in 3:
			var u := fposmod(t * 0.28 + ph + i / 3.0, 1.0)
			var q := top + Vector2(sin(u * 5.0 + ph) * 6.0 * u, -40.0 * u)
			draw_circle(q, 2.5 + 7.0 * u, Color(P["argile_clair"], 0.32 * (1.0 - u) * minf(1.0, u * 6.0)))

	func _spores(at: Vector2, ph: float) -> void:
		for i in 6:
			var u := fposmod(t * 0.16 + ph + i / 6.0, 1.0)
			var x := sin(i * 2.4 + ph) * 34.0 + sin(t * 1.3 + i) * 8.0 * u
			var q := at + Vector2(x, -70.0 - 90.0 * u)
			var al := sin(u * PI)
			draw_circle(q, 3.0, Color(P["spore_chapeau"].lightened(0.3), 0.35 * al))
			draw_circle(q, 1.2, Color(P["chair"], 0.8 * al))

	## Une goutte se forme au bout de la souche, tombe, et ride la flaque.
	func _goutte(at: Vector2, h: float, ph: float) -> void:
		var period := 2.4
		var u := fposmod(t / period + ph, 1.0)
		var tip := at + Vector2(21, -h * 0.82 + 10.0)
		var floor_y := at.y - 1.0
		if u < 0.45:
			var g := u / 0.45
			draw_circle(tip + Vector2(0, 2.0 * g), 1.2 + 2.0 * g, P["seve"])
		elif u < 0.62:
			var f := (u - 0.45) / 0.17
			var q := Vector2(tip.x, lerpf(tip.y + 2.0, floor_y, f * f))
			draw_circle(q, 2.8, P["seve"])
			draw_circle(q + Vector2(-0.8, -0.8), 1.0, P["seve_clair"])
		else:
			var f := (u - 0.62) / 0.38
			var c := Vector2(tip.x, floor_y)
			draw_arc(c, 3.0 + 16.0 * f, 0.0, TAU, 20, Color(P["seve_clair"], 0.7 * (1.0 - f)), 1.4)

	## Un éclat de verre de la géode s'allume, puis un autre.
	func _eclats(at: Vector2, ph: float) -> void:
		for i in 3:
			var u := fposmod(t * 0.45 + ph + i * 0.37, 1.0)
			if u > 0.3:
				continue
			var k := sin(u / 0.3 * PI)
			var q := at + Vector2(sin(ph * 7.0 + i * 2.7) * 30.0, -32.0 + cos(ph * 5.0 + i * 1.9) * 12.0)
			var l := 4.0 + 7.0 * k
			draw_line(q - Vector2(l, 0), q + Vector2(l, 0), Color(P["verre_clair"], k), 1.4)
			draw_line(q - Vector2(0, l), q + Vector2(0, l), Color(P["verre_clair"], k), 1.4)
			draw_circle(q, 2.0 * k, P["verre_clair"])

	## Une plume tombe en se balançant près du nid, se pose, s'efface.
	func _plume(at: Vector2, ph: float) -> void:
		var u := fposmod(t / 7.0 + ph, 1.0)
		var fall := minf(1.0, u / 0.8)
		var q := at + Vector2(-40.0 + sin(fall * 9.0 + ph) * 18.0, -150.0 + 154.0 * fall)
		var al := minf(1.0, u * 8.0) * (1.0 - smoothstep(0.85, 1.0, u))
		var a := -PI * 0.5 + sin(fall * 9.0 + ph) * 0.8
		var d := Vector2.from_angle(a) * 16.0
		var n := d.orthogonal().normalized() * 3.4
		draw_colored_polygon(PackedVector2Array([q, q + d * 0.5 + n, q + d, q + d * 0.5 - n]), Color(P["plume"], al))
		draw_line(q - d * 0.2, q + d, Color(P["plume_ombre"], al), 1.0)

	## Grains qui s'effritent et tombent (lèvre d'une chambre, haut d'une souche).
	func _grains(at: Vector2, ph: float, col: Color) -> void:
		var cycle := fposmod(t / 5.0 + ph, 1.0)
		if cycle > 0.4:
			return
		for i in 5:
			var u := fposmod(cycle / 0.4 * 1.6 - i * 0.12, 1.0)
			var q := at + Vector2(sin(ph * 4.0 + i * 1.7) * 10.0, 70.0 * u * u)
			draw_circle(q, 1.6, Color(col, 0.85 * (1.0 - u)))

	## Ver luisant qui rampe en rond dans la chambre (corps en anneaux, queue qui luit).
	func _ver(c: Vector2, r: float, ph: float, dir: float) -> void:
		var a0 := ph + t * 0.05 * dir
		for k in 6:
			var a := a0 - dir * k * 0.022
			var wob := sin(t * 3.0 - k * 0.9 + ph) * 3.0
			var q := c + Vector2.from_angle(a) * (r + wob) * Vector2(1.0, 0.92)
			var sz := 3.4 - k * 0.3
			draw_circle(q, sz + 0.8, P["trait"])
			draw_circle(q, sz, P["chair"] if k < 5 else P["ver"])
		var tail := c + Vector2.from_angle(a0 - dir * 5.0 * 0.022) * r * Vector2(1.0, 0.92)
		var k2 := 0.5 + 0.5 * sin(t * 4.0 + ph)
		draw_circle(tail, 7.0, Color(P["ver"], 0.18 + 0.2 * k2))

	## File de termites qui tourne sur sa piste (deux points par termite : tête rousse, corps pâle).
	func _file(c: Vector2, r: float, n: int, ph: float) -> void:
		for i in n:
			var a := ph + t * 0.35 + i * 0.32
			var q := c + Vector2(cos(a) * r, sin(a) * r * 0.55)
			var back := Vector2(sin(a), -cos(a) * 0.55).normalized() * 3.4
			draw_circle(q - back, 2.6, P["chair"])
			draw_circle(q, 2.2, P["argile"])
