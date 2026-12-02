## Dessin de l'Arbre de vie, dans la charte du jeu (Art, Anim) : fond, médaillons des nœuds,
## liens feuillus, icônes des nœuds et petites animations (sève, éclosion, survol, braises).
##
## Fonctions statiques et pures : tree_ui.gd décide quoi dessiner et où (couches, niveau de détail),
## ce fichier décide de quoi ça a l'air. Aucune ne change le jeu.
extends RefCounted

## Icône (Art.icon) de chaque statistique : la même que dans la barre, le journal et les infobulles.
const ICON_OF_STAT := {
	"damage": "degats", "melee_damage": "degats", "thorns": "epine",
	"projectile_damage": "projectile", "projectiles": "projectile", "projectile_size": "projectile", "pierce": "projectile",
	"bleed": "saignement", "bleed_duration": "saignement", "lifesteal": "saignement",
	"max_hp": "vie", "regen": "regen",
	"move_speed": "vitesse", "fire_rate": "attaque", "dash_cd": "esquive", "pickup": "collecte",
	"poison": "poison", "area": "zone", "area_damage": "zone",
	"crit": "critique", "crit_mult": "critique",
	"armor": "armure", "armor_cap": "armure",
	"root_duration": "racine", "skill_slots": "competence",
}
const ICON_OF_ACTION := {"explode": "cendre", "spread_poison": "poison", "survive": "vie", "reduce_cooldown": "attaque"}

## Nombre de points des cercles des médaillons (assez pour rester ronds au zoom maximal).
const CIRCLE_PTS := 28
## Arbre en planche botanique (graphismes, piste 10, variante « gravure riche ») : 2 = écorce gravée
## et feuillage sur le bois, 1 = écorce gravée seule, 0 = dessin d'avant (comparaisons).
static var botanique := 2
## Lumière de la planche : elle vient d'en haut à gauche ; les ombres portées partent dans ce sens.
const LIGHT_SHADOW := Vector2(0.6, 0.8)

## Durée de l'ouverture de l'arbre (onde de sève depuis la graine) et du rebond au survol.
const INTRO_DUR := 0.75
const HOVER_POP := 0.3


## Icône d'un nœud : la compétence qu'il donne ou transforme, la forme de l'attaque qu'il donne,
## sinon son premier effet visible.
static func icon_of(n: Dictionary) -> String:
	# Nœud d'attaque : l'icône de la forme qu'il donne, sinon celle d'une attaque modifiée.
	for e in n["effects"]:
		if e.has("attack_form"):
			return "attaque_" + str(e["attack_form"])
	for e in n["effects"]:
		if e.has("attack_mod"):
			return "attaque_mod"
	for e in n["effects"]:
		if e.has("attack_form"):
			var form := "attaque_" + str(e["attack_form"])
			return form if Art.icon_ids().has(form) else "attaque"
	for e in n["effects"]:
		if e.has("attack_mod"):
			return "attaque_mod" if Art.icon_ids().has("attaque_mod") else "attaque"
	for e in n["effects"]:
		for key in ["skill", "skill_mod"]:
			if e.has(key):
				var sid := str(e[key])
				return sid if Art.ELEMENT_DE_COMPETENCE.has(sid) else "competence"
	for e in n["effects"]:
		if e.get("hidden", false):
			continue
		if e.has("stat") and ICON_OF_STAT.has(e["stat"]):
			return ICON_OF_STAT[e["stat"]]
		if e.has("do") and ICON_OF_ACTION.has(e["do"]):
			return ICON_OF_ACTION[e["do"]]
	return ""


# --- Dessin par lots ---

## Triangle sans triangulation (draw_primitive) : jamais d'erreur « triangulation failed », même aplati.
static func tri(c: CanvasItem, a: Vector2, b: Vector2, d: Vector2, col: Color) -> void:
	c.draw_primitive(PackedVector2Array([a, b, d]), PackedColorArray([col, col, col]), PackedVector2Array())


## Lot de triangles (points, couleurs par sommet, indices), envoyé en un seul appel de dessin.
static func batch() -> Dictionary:
	return {"p": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}


static func flush(c: CanvasItem, b: Dictionary) -> void:
	if b["i"].size() > 0:
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), b["i"], b["p"], b["c"])


## Ajoute au lot une bande qui suit pts et s'affine de w0 (début) à w1 (fin), couleurs c0 → c1.
static func strip(b: Dictionary, pts: PackedVector2Array, w0: float, w1: float, c0: Color, c1: Color) -> void:
	var n := pts.size()
	if n < 2:
		return
	var p: PackedVector2Array = b["p"]
	var start := p.size()
	for i in n:
		var d: Vector2
		if i == 0:
			d = pts[1] - pts[0]
		elif i == n - 1:
			d = pts[n - 1] - pts[n - 2]
		else:
			d = pts[i + 1] - pts[i - 1]
		var o := d.normalized().orthogonal()
		var k := float(i) / (n - 1)
		var hw := lerpf(w0, w1, k) * 0.5
		var col := c0.lerp(c1, k)
		b["p"].append(pts[i] + o * hw)
		b["p"].append(pts[i] - o * hw)
		b["c"].append(col)
		b["c"].append(col)
	for i in n - 1:
		var a := start + i * 2
		b["i"].append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))


## Ajoute au lot un disque (éventail de seg triangles).
static func disc(b: Dictionary, p: Vector2, r: float, col: Color, seg := 20) -> void:
	var start: int = b["p"].size()
	b["p"].append(p)
	b["c"].append(col)
	for i in seg:
		b["p"].append(p + Vector2.from_angle(TAU * i / seg) * r)
		b["c"].append(col)
	for i in seg:
		b["i"].append_array(PackedInt32Array([start, start + 1 + i, start + 1 + (i + 1) % seg]))


# --- Silhouette ---

## Squelette de l'arbre : chaque nœud est rattaché à son voisin le plus proche de la graine
## (parcours en largeur), et porte le nombre de nœuds qui en dépendent. Les liens du squelette
## sont dessinés comme des branches, d'autant plus épaisses qu'elles portent de nœuds.
## Retourne {"tree": PackedByteArray (1 si le lien i est une branche), "weight": poids du nœud
## extérieur de chaque lien, "outer": nœud extérieur de chaque lien}.
static func skeleton(nodes: Array, edges: Array) -> Dictionary:
	var n := nodes.size()
	var depth := PackedInt32Array()
	depth.resize(n)
	depth.fill(-1)
	depth[0] = 0
	var order: Array = [0]
	var head := 0
	while head < order.size():
		var u: int = order[head]
		head += 1
		for m in nodes[u]["neighbors"]:
			if depth[m] < 0:
				depth[m] = depth[u] + 1
				order.append(m)
	var edge_of := {}
	for i in edges.size():
		edge_of[edges[i]] = i
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	for u in order:
		if u == 0:
			continue
		var best := -1
		var bd := INF
		for m in nodes[u]["neighbors"]:
			if depth[m] == depth[u] - 1:
				var d: float = nodes[u]["pos"].distance_squared_to(nodes[m]["pos"])
				if d < bd:
					bd = d
					best = m
		parent[u] = best
	var weight := PackedFloat32Array()
	weight.resize(n)
	weight.fill(1.0)
	for j in range(order.size() - 1, 0, -1):
		var u: int = order[j]
		if parent[u] >= 0:
			weight[parent[u]] += weight[u]
	var is_tree := PackedByteArray()
	is_tree.resize(edges.size())
	is_tree.fill(0)
	var w := PackedFloat32Array()
	w.resize(edges.size())
	w.fill(1.0)
	var outer := PackedInt32Array()
	outer.resize(edges.size())
	for i in edges.size():
		var e: Vector2i = edges[i]
		outer[i] = e.y if depth[e.y] >= depth[e.x] else e.x
	for u in order:
		if parent[u] >= 0:
			var i: int = edge_of[Vector2i(mini(u, parent[u]), maxi(u, parent[u]))]
			is_tree[i] = 1
			w[i] = weight[u]
			outer[i] = u
	return {"tree": is_tree, "weight": w, "outer": outer}


## Largeur (coordonnées de l'arbre) d'une branche qui porte weight nœuds.
static func limb_width(weight: float) -> float:
	return clampf(2.8 * sqrt(weight), 3.0, 30.0)


## Écorce d'une branche de la couleur col (bois sombre, teinté).
static func bark(col: Color) -> Color:
	return col.darkened(0.72).lerp(Color(0.13, 0.095, 0.07), 0.45)


## Silhouette de l'arbre, sous le réseau : le tronc, vu d'en haut autour de la graine, et six
## maîtresses branches qui en partent et s'affinent, chacune avec quatre rameaux. sap[bi] (0 à 1) :
## jusqu'où la sève est montée dans la branche bi (le nœud appris le plus éloigné).
static func silhouette(c: CanvasItem, extent: float, colors: Array, sap: Array, z: float) -> void:
	var count := colors.size()
	var sector := TAU / count
	var under := batch()
	var body := batch()
	var light := batch()
	var sapb := batch()
	var tips: Array = []
	for bi in count:
		var col: Color = colors[bi]
		var a := (bi + 0.5) * sector - PI / 2.0
		var line := _limb_line(a, 0.0, 0.93 * extent, bi, extent)
		var w0 := 0.13 * extent
		var w1 := 0.01 * extent
		var bk := limb_bark(col)
		strip(under, line, w0 + 8.0 / z, w1 + 3.0 / z, Color(Art.c("contour"), 0.7), Color(Art.c("contour"), 0.25))
		strip(body, line, w0, w1, Color(bk, 0.95), Color(bk, 0.5))
		# Reflet d'un côté de la branche : elle prend du volume.
		strip(light, _offset(line, w0 * 0.22, w1 * 0.2), w0 * 0.22, w1 * 0.2, Color(col.lerp(bk, 0.45), 0.4), Color(col.lerp(bk, 0.45), 0.05))
		# Rameaux : deux de chaque côté, de plus en plus courts.
		for j in 4:
			var k: float = [0.26, 0.4, 0.54, 0.68][j]
			var side := 1.0 if (j + bi) % 2 == 0 else -1.0
			var q := _at(line, k)
			var ra := a + side * (0.45 - 0.05 * j)
			var twig := _limb_line(ra, 0.0, (0.36 - 0.045 * j) * extent, bi * 7 + j, extent, q)
			var tw0 := lerpf(w0, w1, k) * 0.6
			strip(under, twig, tw0 + 6.0 / z, 2.0 / z, Color(Art.c("contour"), 0.6), Color(Art.c("contour"), 0.15))
			strip(body, twig, tw0, w1 * 0.5, Color(bk, 0.9), Color(bk, 0.35))
			strip(light, _offset(twig, tw0 * 0.2, w1 * 0.1), tw0 * 0.2, w1 * 0.1, Color(col.lerp(bk, 0.45), 0.3), Color(col.lerp(bk, 0.45), 0.0))
		# Sève montée dans la branche : un filet clair, du tronc jusqu'au nœud appris le plus éloigné.
		var lvl: float = sap[bi] if bi < sap.size() else 0.0
		if lvl > 0.0:
			var part := PackedVector2Array()
			var steps := line.size() - 1
			for i in line.size():
				var k := float(i) / steps
				if k >= lvl:
					break
				part.append(line[i])
			part.append(_at(line, lvl))
			if part.size() >= 2:
				var sc := col.lerp(Art.ec("seve", "clair"), 0.35)
				var sw := lerpf(w0, w1, lvl) * 0.16
				strip(sapb, part, w0 * 0.14, sw, Color(sc, 0.55), Color(sc, 0.75))
				tips.append([part[part.size() - 1], sw, sc])
	flush(c, under)
	flush(c, body)
	flush(c, light)
	if botanique > 0:
		for bi in count:
			var col2: Color = colors[bi]
			var a2 := (bi + 0.5) * sector - PI / 2.0
			var line2 := _limb_line(a2, 0.0, 0.93 * extent, bi, extent)
			var wood := Color(col2.lerp(limb_bark(col2), 0.35), 0.35)
			engrave_limb(c, line2, 0.13 * extent, 0.01 * extent, z, botanique, wood)
			for j in 4:
				var k2: float = [0.26, 0.4, 0.54, 0.68][j]
				var side2 := 1.0 if (j + bi) % 2 == 0 else -1.0
				var twig2 := _limb_line(a2 + side2 * (0.45 - 0.05 * j), 0.0, (0.36 - 0.045 * j) * extent, bi * 7 + j, extent, _at(line2, k2))
				engrave_limb(c, twig2, lerpf(0.13 * extent, 0.01 * extent, k2) * 0.6, 0.005 * extent, z, botanique, wood)
	# Le tronc vu d'en haut : un disque d'écorce, ses cernes, puis la sève qui en part.
	var rt := 0.075 * extent
	var trunk := limb_bark(Color("b08a5c"))
	c.draw_circle(Vector2.ZERO, rt + 8.0 / z, Color(Art.c("contour"), 0.75))
	c.draw_circle(Vector2.ZERO, rt, trunk)
	for i in 4:
		var rr := rt * (0.3 + 0.17 * i)
		c.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 48, Color(trunk.lightened(0.3), 0.4), maxf(1.0, 2.0 / z))
	c.draw_arc(Vector2.ZERO, rt * 0.96, PI * 1.05, PI * 1.7, 24, Color(trunk.lightened(0.45), 0.6), maxf(1.5, 3.0 / z))
	if botanique > 0:
		# Tronc gravé : cernes serrés et ondulés, fentes rayonnantes du bois coupé.
		var ink := Color(Art.c("contour"), 0.5)
		for i in 9:
			var rr2 := rt * (0.12 + 0.098 * i)
			var ring := PackedVector2Array()
			for s in 49:
				var a3 := TAU * s / 48.0
				ring.append(Vector2.from_angle(a3) * rr2 * (1.0 + 0.04 * sin(a3 * 3.0 + i) + 0.02 * sin(a3 * 7.0 - i)))
			c.draw_polyline(ring, ink, maxf(0.8, 1.2 / z))
		var cracks := PackedVector2Array()
		for i in 7:
			var a4 := TAU * i / 7.0 + 0.4
			cracks.append(Vector2.from_angle(a4) * rt * 0.2)
			cracks.append(Vector2.from_angle(a4 + 0.05) * rt * 0.95)
		c.draw_multiline(cracks, Color(Art.c("contour"), 0.65), maxf(1.0, 1.6 / z))
	flush(c, sapb)
	for tip in tips:
		c.draw_circle(tip[0], tip[1] * 2.2, Color(tip[2], 0.25))
		c.draw_circle(tip[0], tip[1] * 0.9, Color(tip[2], 0.85))


## Écorce d'une maîtresse branche : plus claire que celle des liens, teintée de sa branche.
static func limb_bark(col: Color) -> Color:
	return col.darkened(0.6).lerp(Color(0.2, 0.15, 0.1), 0.4)


## Ligne décalée sur le côté (de d0 au début à d1 à la fin).
static func _offset(pts: PackedVector2Array, d0: float, d1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var d := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		out.append(pts[i] + d.normalized().orthogonal() * lerpf(d0, d1, float(i) / (n - 1)))
	return out


## Ligne médiane d'une branche (dans la direction a, de r0 à r1), légèrement sinueuse.
static func _limb_line(a: float, r0: float, r1: float, key: int, extent: float, from := Vector2.ZERO) -> PackedVector2Array:
	var d := Vector2.from_angle(a)
	var o := d.orthogonal()
	var pts := PackedVector2Array()
	var steps := 18
	for i in steps + 1:
		var k := float(i) / steps
		var wig := sin(k * PI * 1.7 + key * 1.9) * 0.03 * extent * k
		pts.append(from + d * lerpf(r0, r1, k) + o * wig)
	return pts


## Point d'une ligne brisée à la fraction k (0 à 1) de ses segments.
static func _at(pts: PackedVector2Array, k: float) -> Vector2:
	var f := clampf(k, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)


# --- Fond ---

## Cernes de croissance : un anneau légèrement ondulé par anneau de l'arbre, comme le bois coupé.
static func growth_rings(rings: int, gap: float) -> Array:
	var out: Array = []
	for r in range(1, rings + 1):
		var pts := PackedVector2Array()
		var n := 72 + r * 8
		var ph := r * 1.7
		for i in n + 1:
			var a := TAU * i / n
			var wob := 1.0 + 0.018 * sin(a * 5.0 + ph) + 0.011 * sin(a * 11.0 - ph * 2.0) + 0.006 * sin(a * 23.0 + ph)
			pts.append(Vector2.from_angle(a) * r * gap * wob)
		out.append(pts)
	return out


## Fond de l'arbre, en coordonnées de l'arbre : lueur de la graine qui se fond dans le secteur teinté
## de chaque branche (une seule couche de remplissage, pour le rendu logiciel), cernes de croissance
## et fines racines qui séparent les branches. Dessiné une fois par zoom.
static func background(c: CanvasItem, extent: float, colors: Array, rings: Array, z: float) -> void:
	var count := colors.size()
	var sector := TAU / count
	var steps := 12
	var glow := Art.c("sol_vivant")
	# Rayons (en part de l'étendue) : lueur au centre, teinte de la branche plus loin, fondu au bord.
	# D'un secteur à l'autre, la teinte se mélange à celle du voisin : aucune frontière nette.
	var radii := [0.03, 0.3, 0.65, 1.0, 1.22]
	var b := batch()
	for bi in count:
		var a0 := bi * sector - PI / 2.0
		var mixed: Array = []
		for i in steps + 1:
			var f := float(i) / steps
			var other: Color = colors[(bi - 1 + count) % count] if f < 0.5 else colors[(bi + 1) % count]
			mixed.append((colors[bi] as Color).lerp(other, absf(f - 0.5)))
		for ri in radii.size() - 1:
			# Une bande de quadrilatères par anneau du dégradé (sans triangulation).
			var start: int = b["p"].size()
			for i in steps + 1:
				var d := Vector2.from_angle(a0 + sector * i / steps)
				b["p"].append(d * extent * radii[ri])
				b["c"].append(_bg_tint(ri, mixed[i], glow))
				b["p"].append(d * extent * radii[ri + 1])
				b["c"].append(_bg_tint(ri + 1, mixed[i], glow))
			for i in steps:
				var q := start + i * 2
				b["i"].append_array(PackedInt32Array([q, q + 1, q + 2, q + 1, q + 3, q + 2]))
	flush(c, b)
	var ring_col := Color(Art.c("brume"), 0.11)
	var lw := maxf(1.0, 1.0 / z)
	for pts in rings:
		c.draw_polyline(pts, ring_col, lw)
	# Racines de séparation entre deux branches : un trait noueux.
	var root_col := Color(Art.c("brume"), 0.16)
	for bi in count:
		var a := bi * sector - PI / 2.0
		var d := Vector2.from_angle(a)
		var o := d.orthogonal()
		var line := PackedVector2Array()
		for i in 13:
			var k := i / 12.0
			line.append(d * extent * lerpf(0.1, 1.0, k) + o * extent * 0.018 * sin(k * 9.0 + bi * 2.3))
		c.draw_polyline(line, root_col, maxf(1.5, 1.6 / z))


## Marges de l'arbre (jalon 10, F) : au-delà du disque des nœuds, l'écran de l'arbre ne reste pas noir.
## Brume teintée par branche qui s'éteint avec la distance, cernes de croissance qui continuent,
## radicelles qui s'effilent vers l'extérieur et spores de loin en loin. Tout est déterministe
## (aucun hasard) et dessiné seulement dans `area` (zone enregistrée, coordonnées de l'arbre).
const MARGIN_FROM := 1.15
const MARGIN_TO := 3.6

static func margin(c: CanvasItem, extent: float, colors: Array, area: Rect2, z: float) -> void:
	var count := colors.size()
	if count == 0:
		return
	var far := maxf(maxf(absf(area.position.x), absf(area.end.x)), maxf(absf(area.position.y), absf(area.end.y))) * 1.42
	if far < extent * MARGIN_FROM:
		return
	var sector := TAU / count
	# Brume : bandes radiales par secteur, teinte de la branche mêlée à celle de sa voisine.
	var radii := [MARGIN_FROM, 1.6, 2.3, MARGIN_TO]
	var alphas := [0.0, 0.075, 0.04, 0.0]
	var steps := 10
	var b := batch()
	for bi in count:
		var a0 := bi * sector - PI / 2.0
		for ri in radii.size() - 1:
			if extent * radii[ri] > far:
				break
			var start: int = b["p"].size()
			for i in steps + 1:
				var f := float(i) / steps
				var other: Color = colors[(bi - 1 + count) % count] if f < 0.5 else colors[(bi + 1) % count]
				var col: Color = (colors[bi] as Color).lerp(other, absf(f - 0.5))
				var d := Vector2.from_angle(a0 + sector * f)
				b["p"].append(d * extent * radii[ri])
				b["c"].append(Color(col, alphas[ri]))
				b["p"].append(d * extent * radii[ri + 1])
				b["c"].append(Color(col, alphas[ri + 1]))
			for i in steps:
				var q := start + i * 2
				b["i"].append_array(PackedInt32Array([q, q + 1, q + 2, q + 1, q + 3, q + 2]))
	flush(c, b)
	# Cernes qui continuent, de plus en plus pâles.
	var lw := maxf(1.0, 1.0 / z)
	for j in 9:
		var rr := extent * (1.2 + j * 0.27)
		if rr > far:
			break
		c.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 96, Color(Art.c("brume"), 0.09 * (1.0 - j / 9.0)), lw, true)
	# Radicelles : deux par branche, le long de la direction du secteur, qui s'effilent et pâlissent.
	var tb := batch()
	for bi in count:
		var col: Color = colors[bi]
		for side in 2:
			var a := (bi + 0.5 + (side - 0.5) * 0.5) * sector - PI / 2.0
			var d := Vector2.from_angle(a)
			var o := d.orthogonal()
			var pts := PackedVector2Array()
			var n := 24
			for i in n + 1:
				var k := float(i) / n
				var rr := extent * lerpf(0.98, 3.1, k)
				pts.append(d * rr + o * extent * (0.045 * sin(k * 7.0 + bi * 1.7 + side * 2.1) + 0.02 * sin(k * 17.0 + bi)))
			# Naît en s'épaississant (le bout ne finit pas en bloc carré), puis s'effile et pâlit.
			var grow_to := 5
			var rise := pts.slice(0, grow_to + 1)
			strip(tb, rise, extent * 0.002, extent * 0.012, Color(bark(col), 0.0), Color(bark(col), 0.5))
			strip(tb, pts.slice(grow_to), extent * 0.012, extent * 0.002, Color(bark(col), 0.5), Color(bark(col), 0.0))
			# Bourgeons le long de la radicelle.
			for i in range(3, n, 3):
				var k := float(i) / n
				if pts[i].length() > far:
					break
				disc(tb, pts[i], extent * lerpf(0.008, 0.003, k), Color(col.lightened(0.15), 0.34 * (1.0 - k)), 12)
	flush(c, tb)
	# Spores : points fixes, plus rares et plus pâles vers l'extérieur.
	var sb := batch()
	for i in 220:
		var h1 := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(i * 78.233) * 12543.1234, 1.0)
		var h3 := fposmod(sin(i * 39.425) * 24634.6345, 1.0)
		var rr := extent * lerpf(MARGIN_FROM, 3.2, h1 * h1)
		if rr > far:
			continue
		var ang := h2 * TAU
		var bi := int(fposmod(ang + PI / 2.0, TAU) / sector) % count
		var fade := 1.0 - (rr / extent - MARGIN_FROM) / (3.2 - MARGIN_FROM)
		disc(sb, Vector2.from_angle(ang) * rr, extent * (0.003 + 0.004 * h3), Color((colors[bi] as Color).lightened(0.3), 0.1 + 0.3 * fade * h3), 6)
	flush(c, sb)


## Teinte du fond au cercle ri du dégradé (voir background).
static func _bg_tint(ri: int, col: Color, glow: Color) -> Color:
	match ri:
		0:
			return Color(glow, 0.3)
		1:
			return Color(glow.lerp(col, 0.3), 0.16)
		2:
			return Color(col, 0.11)
		3:
			return Color(col, 0.08)
	return Color(col, 0.0)


## Particules d'ambiance (pollen de sève qui monte doucement), en coordonnées de l'écran.
static func motes(c: CanvasItem, size: Vector2, t: float) -> void:
	var count := clampi(int(size.x * size.y / 30000.0), 20, 90)
	var light := Art.ec("seve", "clair")
	var warm := Art.c("or")
	for i in count:
		var h1 := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(i * 78.233) * 12543.1234, 1.0)
		var h3 := fposmod(sin(i * 39.425) * 24634.6345, 1.0)
		var speed := 6.0 + 14.0 * h2
		var y := fposmod(h3 * (size.y + 40.0) - t * speed, size.y + 40.0) - 20.0
		var x := h1 * size.x + sin(t * (0.3 + 0.4 * h3) + i) * (8.0 + 10.0 * h2)
		var tw := 0.55 + 0.45 * sin(t * (1.2 + h1 * 1.6) + i * 2.1)
		var col := light if i % 5 != 0 else warm
		var r := 1.0 + 1.8 * h2
		c.draw_circle(Vector2(x, y), r, Color(col, (0.12 + 0.18 * h1) * tw))


# --- Nœuds ---

## Médaillon d'un nœud (tout sauf les petits) : ombre, double trait (contour sombre et anneau à la
## couleur de la branche), fond sombre ou plein selon l'état, volume et reflet.
## shape : contour du nœud (vide pour un cercle de rayon r). st : "locked", "available" ou "owned".
## detail : vrai au zoom proche seulement (ombre, volume, anneau intérieur, reflet).
static func medallion(c: CanvasItem, shape: PackedVector2Array, p: Vector2, r: float, st: String, col: Color, w: float, detail: bool, ring_w: float) -> void:
	var is_round := shape.is_empty()
	var closed := shape.duplicate()
	if not is_round:
		closed.append(shape[0])
	if detail:
		if is_round:
			c.draw_circle(p + Vector2(0, r * 0.14), r, Art.c("ombre"))
		else:
			var shadow := PackedVector2Array()
			for q in shape:
				shadow.append(q + Vector2(0, r * 0.14))
			c.draw_colored_polygon(shadow, Art.c("ombre"))
	var ring: Color
	var fill: Color
	match st:
		"owned":
			fill = col.darkened(0.12) if detail else col
			ring = col.lerp(Color.WHITE, 0.55)
		"available":
			fill = col.darkened(0.74)
			ring = Color(col, 0.9)
		_:
			fill = col.darkened(0.84).lerp(Color(0.1, 0.1, 0.1), 0.35)
			ring = Color(col, 0.38)
	var volume := st == "owned" and detail
	if is_round:
		if volume:
			Art.volume_circle(c, p, r, fill, 0.9)
		else:
			c.draw_circle(p, r, fill)
		c.draw_arc(p, r, 0.0, TAU, CIRCLE_PTS, Art.c("contour"), ring_w + 2.4 * w)
		c.draw_arc(p, r, 0.0, TAU, CIRCLE_PTS, ring, ring_w)
	else:
		if volume:
			Art.volume(c, shape, fill, 0.9)
		else:
			c.draw_colored_polygon(shape, fill)
		c.draw_polyline(closed, Art.c("contour"), ring_w + 2.4 * w)
		c.draw_polyline(closed, ring, ring_w)
	if botanique > 0 and r / maxf(w, 0.001) >= 9.0:
		seal(c, p, r, st, col, w, detail)
	if not detail:
		return
	if st != "owned":
		# Anneau intérieur du médaillon.
		var inner_col := Color(col, 0.16 if st == "locked" else 0.3)
		var iw := maxf(w, ring_w * 0.4)
		if is_round:
			c.draw_arc(p, r * 0.8, 0.0, TAU, CIRCLE_PTS, inner_col, iw)
		else:
			var cen := _center(shape)
			var inner := PackedVector2Array()
			for q in closed:
				inner.append(cen + (q - cen) * 0.8)
			c.draw_polyline(inner, inner_col, iw)
	if is_round:
		c.draw_arc(p + Vector2(-0.04, -0.06) * r, r * 0.8, PI * 1.08, PI * 1.62, 12, Color(1, 1, 1, 0.22 if st == "owned" else 0.1), maxf(w, r * 0.09))


static func _center(pts: PackedVector2Array) -> Vector2:
	var cen := Vector2.ZERO
	for q in pts:
		cen += q
	return cen / pts.size()


## Petit nœud : une perle, pleine et bombée une fois apprise ; un bourgeon en planche botanique.
static func pearl(c: CanvasItem, p: Vector2, r: float, st: String, col: Color, w: float, detail: bool, dir := Vector2.ZERO) -> void:
	if botanique > 0:
		# Planche botanique : un bourgeon tourné vers l'extérieur de l'arbre (dir), ou vers le haut hors de l'arbre.
		if dir == Vector2.ZERO:
			dir = p.normalized() if p.length() > 1.0 else Vector2.UP
		bud(c, p, r, st, col, w, detail, dir)
		return
	match st:
		"owned":
			c.draw_circle(p, r * 1.8, Color(col, 0.16))
			if detail:
				Art.volume_circle(c, p, r, col, 0.9)
				c.draw_arc(p, r, 0.0, TAU, 20, col.lerp(Color.WHITE, 0.5), maxf(1.5, 1.0 * w))
			else:
				c.draw_circle(p, r, col)
		"available":
			c.draw_circle(p, r, col.darkened(0.7))
			c.draw_arc(p, r, 0.0, TAU, 20, Color(col, 0.85), maxf(2.0, 1.2 * w))
			if detail:
				c.draw_circle(p, r * 0.3, Color(col, 0.5))
		_:
			c.draw_circle(p, r, col.darkened(0.86).lerp(Color(0.1, 0.1, 0.1), 0.35))
			c.draw_arc(p, r, 0.0, TAU, 16, Color(col, 0.2), maxf(2.0, 1.2 * w))


## Couture d'un nœud de frontière hybride : un anneau en deux moitiés autour du nœud, chacune à la
## couleur de la branche qui est de son côté (dir : vecteur unitaire de « own » vers « other »).
static func border_seam(c: CanvasItem, p: Vector2, r: float, dir: Vector2, own: Color, other: Color, st: String, w: float) -> void:
	var alpha := 1.0 if st == "owned" else (0.85 if st == "available" else 0.4)
	var rr := r + maxf(3.0, 3.0 * w)
	var width := maxf(2.0, 1.6 * w)
	var a := dir.angle()
	var gap := 0.32
	c.draw_arc(p, rr, a + PI * 0.5 + gap, a + PI * 1.5 - gap, 12, Color(own.lerp(Color.WHITE, 0.15), alpha), width)
	c.draw_arc(p, rr, a - PI * 0.5 + gap, a + PI * 0.5 - gap, 12, Color(other.lerp(Color.WHITE, 0.15), alpha), width)


## Icône d'un nœud dans son médaillon : à la couleur de la branche, sombre sur un nœud appris.
static func node_icon(c: CanvasItem, id: String, p: Vector2, s: float, st: String, col: Color) -> void:
	if id == "":
		c.draw_circle(p, s * 0.35, Art.c("contour") if st == "owned" else Color(col, 0.6))
		return
	var ic: Color
	match st:
		"owned":
			ic = Art.c("contour").lerp(col, 0.18)
		"available":
			ic = col.lerp(Color.WHITE, 0.15)
		_:
			ic = Color(col.lerp(Color(0.5, 0.5, 0.5), 0.35), 0.6)
	Art.icon(c, id, Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), ic)


## Graine de l'Arbre-Monde (l'origine) : halo, perle crème bombée et petite graine.
static func seed_node(c: CanvasItem, p: Vector2, r: float, col: Color, w: float, detail: bool) -> void:
	c.draw_circle(p, r * 2.6, Color(col, 0.06))
	c.draw_circle(p, r * 1.75, Color(col, 0.12))
	if detail:
		Art.volume_circle(c, p, r, col, 1.0)
		# Le germe : une pousse de sève au cœur de la graine.
		Art._leaf(c, p + Vector2(-0.12, 0.05) * r, r * 0.26, -PI * 0.7, Art.ec("seve").darkened(0.2))
		Art._leaf(c, p + Vector2(0.14, 0.02) * r, r * 0.22, -PI * 0.25, Art.ec("seve"))
		c.draw_arc(p, r, 0.0, TAU, 40, Art.c("contour"), 2.5 * w)
		c.draw_arc(p, r * 0.98, 0.0, TAU, 40, col.lerp(Color.WHITE, 0.6), maxf(1.0, 1.4 * w))
	else:
		c.draw_circle(p, r, col)


## Feuilles le long d'une branche apprise (zoom proche) : deux feuilles alternées par lien.
static func link_leaves(c: CanvasItem, pts: PackedVector2Array, col: Color, size: float, key: int) -> void:
	var n := pts.size() - 1
	for j in 2:
		var k := 0.34 + 0.32 * j
		var f := k * n
		var i := mini(int(f), n - 1)
		var q := pts[i].lerp(pts[i + 1], f - i)
		var d := (pts[i + 1] - pts[i]).normalized()
		var side := 1.0 if (key + j) % 2 == 0 else -1.0
		var a := d.angle() + side * 0.85
		var leaf := col.darkened(0.15 + 0.1 * j)
		Art._leaf(c, q + Vector2.from_angle(a) * size * 0.95, size, a, leaf)


# --- Animations ---

## Braises qui montent d'un nœud flétri encore couvert de cendre.
static func embers(c: CanvasItem, p: Vector2, r: float, t: float, key: int) -> void:
	var col := Art.ec("cendre")
	var light := Art.ec("cendre", "clair")
	for i in 3:
		var u := fposmod(t * 0.55 + i / 3.0 + (key % 97) / 97.0, 1.0)
		var a := (key % 13) * 0.5 + i * 2.1
		var q := p + Vector2(cos(a) * r * 0.7 + sin(t * 2.0 + i) * r * 0.15, -r * 0.2 - u * r * 1.9)
		var fade := sin(u * PI)
		Art._ember(c, q, r * 0.11 * (1.0 - u * 0.5), Color(col, 0.85 * fade))
		c.draw_circle(q, r * 0.05, Color(light, fade))


## Rayons de la graine d'origine : une couronne qui tourne lentement et respire.
## « arms » : six couleurs (une par branche) pour les grands rayons, après la Flétrissure (« Six bras »).
static func seed_rays(c: CanvasItem, p: Vector2, r: float, col: Color, t: float, arms: Array = []) -> void:
	var b := Anim.breathe(t, 0.08)
	var light := col.lerp(Art.c("or"), 0.5)
	for i in 12:
		var a := TAU * i / 12.0 + t * 0.12
		var d := Vector2.from_angle(a)
		var o := d.orthogonal()
		var long := 1.0 if i % 2 == 0 else 0.7
		var base := p + d * r * 1.12
		var tip := p + d * r * (1.12 + 0.75 * long * b)
		if i % 2 == 0 and arms.size() == 6:
			var arm: Color = arms[i / 2]
			tip = p + d * r * (1.12 + 1.0 * b)
			tri(c, base + o * r * 0.11, tip, base - o * r * 0.11, Color(arm.lerp(Art.c("or"), 0.2), 0.6))
			continue
		tri(c, base + o * r * 0.09, tip, base - o * r * 0.09, Color(light, 0.32 * long))


## Halo d'un nœud appris qui respire, décalé d'un nœud à l'autre.
static func owned_halo(c: CanvasItem, p: Vector2, r: float, col: Color, t: float, phase: float) -> void:
	var b := 0.5 + 0.5 * sin(t * TAU / Anim.DUREE["respiration"] + phase)
	c.draw_circle(p, r * (1.45 + 0.2 * b), Color(col, 0.07 + 0.07 * b))


## Invitation d'un nœud disponible : anneau qui pulse et trois arcs qui tournent autour.
static func invite(c: CanvasItem, p: Vector2, r: float, col: Color, t: float, w: float, phase: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 4.0 + phase)
	var lw := maxf(3.0, 2.0 * w)
	c.draw_arc(p, r + maxf(2.0, 2.0 * w), 0.0, TAU, 32, Color(col, 0.3 + 0.6 * pulse), lw)
	var rr := r + maxf(7.0, 7.0 * w) + 2.0 * w * pulse
	var spin := t * 0.9 + phase
	for i in 3:
		var a := spin + TAU * i / 3.0
		c.draw_arc(p, rr, a, a + 0.75, 8, Color(col.lerp(Color.WHITE, 0.3), 0.25 + 0.35 * pulse), maxf(2.0, 1.4 * w))


## Survol : anneau clair, quatre épines qui tournent et pointent vers le nœud, onde au premier instant.
static func hover_mark(c: CanvasItem, p: Vector2, r: float, col: Color, t: float, since: float, w: float) -> void:
	var pop := Anim.pop(minf(since / HOVER_POP, 1.0))
	var rr := r + 6.0 * maxf(1.0, w)
	c.draw_arc(p, rr, 0.0, TAU, 40, Color(1, 1, 1, 0.95), 2.0 * w)
	var light := col.lerp(Color.WHITE, 0.6)
	var spin := t * 0.6
	for i in 4:
		var d := Vector2.from_angle(spin + TAU * i / 4.0)
		var o := d.orthogonal()
		var tip := p + d * (rr + 3.0 * w)
		var base := p + d * (rr + (3.0 + 11.0 * pop) * w)
		tri(c, base + o * 4.0 * w, tip, base - o * 4.0 * w, light)
	if since < HOVER_POP:
		var k := since / HOVER_POP
		c.draw_arc(p, rr + 18.0 * w * Anim.ease_out(k), 0.0, TAU, 40, Color(light, 0.7 * (1.0 - k)), 3.0 * w * (1.0 - k) + w)


## Goutte de sève qui coule vers un nœud qu'on vient d'apprendre : tête lumineuse et traînée.
static func sap_drop(c: CanvasItem, head: Vector2, tail: Vector2, col: Color, base: float) -> void:
	var light := col.lerp(Art.ec("seve", "clair"), 0.5).lerp(Color.WHITE, 0.3)
	c.draw_line(tail, head, Color(light, 0.55), base * 0.7)
	c.draw_circle(head, base * 1.6, Color(light, 0.22))
	c.draw_circle(head, base * 0.7, light)
	c.draw_circle(head, base * 0.3, Color.WHITE)


## Éclosion d'un nœud qu'on vient d'apprendre (k de 0 à 1) : éclair, onde, feuilles qui s'ouvrent
## et s'envolent, graines lumineuses projetées.
static func bloom(c: CanvasItem, p: Vector2, r: float, col: Color, k: float, petals: int, w: float, key: int) -> void:
	var light := col.lerp(Color.WHITE, 0.45)
	var open := Anim.ease_out(minf(k * 1.8, 1.0))
	var fade := 1.0 - maxf(0.0, k - 0.45) / 0.55
	# Anticipation : le nœud se gonfle, puis l'éclair.
	var swell := Anim.pop(minf(k * 3.0, 1.0))
	c.draw_circle(p, r * (1.0 + 0.35 * swell), Color(light, 0.55 * Anim.flash(k * 1.6)))
	c.draw_circle(p, r * 0.8, Color(Color.WHITE, 0.7 * Anim.flash(k * 3.0)))
	c.draw_arc(p, r * (1.0 + 2.6 * open), 0.0, TAU, 40, Color(light, 0.85 * (1.0 - k)), maxf(3.0, 3.0 * w) * (1.0 - 0.6 * k))
	c.draw_arc(p, r * (1.0 + 1.5 * open), 0.0, TAU, 40, Color(col, 0.5 * (1.0 - k)), maxf(2.0, 1.5 * w))
	var spin := k * 0.9
	for j in petals:
		var a := TAU * j / petals + spin
		var d := Vector2.from_angle(a)
		var l := r * (0.28 + 0.34 * open)
		Art._leaf(c, p + d * r * (0.9 + 1.6 * open), l, a, Color(light, 0.75 * fade))
	for j in 10:
		var h := fposmod(sin((key + j) * 12.9898) * 43758.5453, 1.0)
		var a := TAU * (j + h * 0.8) / 10.0
		var d := Vector2.from_angle(a)
		var dist := r * (1.2 + (2.6 + 1.6 * h) * Anim.ease_out(k))
		var q := p + d * dist
		var sf := clampf(1.0 - k * 1.1, 0.0, 1.0)
		c.draw_line(q - d * r * 0.5 * sf, q, Color(light, 0.5 * sf), maxf(1.5, w))
		c.draw_circle(q, r * 0.1 * (0.6 + h), Color(light, 0.95 * sf))


## Grande fleur d'un nœud clé, d'une maîtrise ou d'une mutation (k de 0 à 1) : deux couronnes de
## feuilles qui s'ouvrent l'une après l'autre, un cœur qui flambe, une onde qui s'étend dans l'écran.
## « reduced » : moins de feuilles (Réglages › Réduire les effets).
static func flower(c: CanvasItem, p: Vector2, r: float, col: Color, k: float, petals: int, w: float, key: int, reach: float, reduced := false) -> void:
	var light := col.lerp(Color.WHITE, 0.5)
	var open := Anim.ease_out(minf(k * 1.5, 1.0))
	var late := Anim.ease_out(clampf((k - 0.12) / 0.6, 0.0, 1.0))
	var fade := 1.0 - maxf(0.0, k - 0.5) / 0.5
	var n := maxi(petals / 3, 4) if reduced else petals
	# Le cœur se gonfle puis flambe.
	var swell := Anim.pop(minf(k * 2.5, 1.0))
	c.draw_circle(p, r * (1.1 + 0.6 * swell), Color(light, 0.5 * Anim.flash(k * 1.3)))
	c.draw_circle(p, r * 0.95, Color(Color.WHITE, 0.8 * Anim.flash(k * 2.4)))
	# Deux ondes : une courte et vive, une large qui part dans l'arbre.
	c.draw_arc(p, r * (1.0 + 2.0 * open), 0.0, TAU, 48, Color(light, 0.9 * (1.0 - k)), maxf(3.5, 3.5 * w) * (1.0 - 0.6 * k))
	c.draw_arc(p, r * (1.0 + reach * Anim.ease_out(k)), 0.0, TAU, 64, Color(col, 0.55 * (1.0 - k) * (1.0 - k)), maxf(2.0, 2.5 * w) * (1.0 - 0.7 * k))
	# Couronne extérieure (grandes feuilles), puis couronne intérieure (petites, en sens inverse).
	for j in n:
		var a := TAU * j / n + k * 0.7
		var d := Vector2.from_angle(a)
		Art._leaf(c, p + d * r * (1.0 + 2.1 * open), r * (0.35 + 0.5 * open), a, Color(light, 0.8 * fade))
	if not reduced:
		for j in n:
			var a := TAU * (j + 0.5) / n - k * 0.5
			var d := Vector2.from_angle(a)
			Art._leaf(c, p + d * r * (0.8 + 1.2 * late), r * (0.22 + 0.3 * late), a, Color(col.lerp(Color.WHITE, 0.2), 0.85 * fade))
	# Graines lumineuses projetées.
	var seeds := 6 if reduced else 16
	for j in seeds:
		var h := fposmod(sin((key + j) * 12.9898) * 43758.5453, 1.0)
		var a := TAU * (j + h * 0.8) / seeds
		var d := Vector2.from_angle(a)
		var q := p + d * r * (1.4 + (3.6 + 2.4 * h) * Anim.ease_out(k))
		var sf := clampf(1.0 - k * 1.05, 0.0, 1.0)
		c.draw_line(q - d * r * 0.6 * sf, q, Color(light, 0.5 * sf), maxf(1.5, w))
		c.draw_circle(q, r * 0.12 * (0.6 + h), Color(light, 0.95 * sf))


## Contour lumineux d'un nœud (k de 0 à 1) : à la place de l'éclair d'écran quand il est coupé.
static func contour(c: CanvasItem, p: Vector2, r: float, col: Color, k: float, w: float) -> void:
	var light := col.lerp(Color.WHITE, 0.5)
	c.draw_arc(p, r * (1.35 + 0.5 * Anim.ease_out(k)), 0.0, TAU, 40, Color(light, 0.85 * (1.0 - k)), maxf(2.5, 2.5 * w))


## Étincelle d'un nœud qui se rallume dans la vague d'une bascule de build (k de 0 à 1) : légère.
static func glint(c: CanvasItem, p: Vector2, r: float, col: Color, k: float, w: float) -> void:
	var light := col.lerp(Color.WHITE, 0.5)
	c.draw_circle(p, r * (1.0 + 0.5 * k), Color(light, 0.5 * Anim.flash(k * 1.4)))
	c.draw_arc(p, r * (1.0 + 1.6 * Anim.ease_out(k)), 0.0, TAU, 28, Color(light, 0.7 * (1.0 - k)), maxf(2.0, 2.0 * w))


## Nœud oublié (k de 0 à 1) : sa lueur se retire, les feuilles tombent et se ternissent, l'anneau
## se resserre. Rien de brutal : un fanage court, puis plus rien. « reduced » : une seule feuille.
static func wilt(c: CanvasItem, p: Vector2, r: float, col: Color, k: float, w: float, key: int, reduced := false) -> void:
	var ash := col.lerp(Color(0.5, 0.48, 0.44), Anim.ease_out(minf(k * 1.6, 1.0)))
	var fade := 1.0 - Anim.ease_in(k)
	c.draw_circle(p, r * (1.0 - 0.3 * k), Color(ash, 0.35 * fade))
	c.draw_arc(p, r * (1.5 - 0.5 * Anim.ease_out(k)), 0.0, TAU, 32, Color(ash, 0.6 * fade), maxf(2.0, 2.0 * w))
	for j in (1 if reduced else 4):
		var h := fposmod(sin((key + j) * 78.233) * 43758.5453, 1.0)
		var a := TAU * (j + h * 0.5) / 4.0
		var drop := r * 2.2 * k * k
		var q := p + Vector2.from_angle(a) * r * (0.9 + 0.6 * k) + Vector2(0.0, drop)
		Art._leaf(c, q, r * 0.32, a + k * 2.0 * (h - 0.5), Color(ash, 0.8 * fade))


## Racines qui poussent d'un emplacement de la couronne (k de 0 à 1), en pixels d'écran : des brins
## qui descendent en serpentant et se divisent, tête lumineuse.
static func roots(c: CanvasItem, p: Vector2, size: float, col: Color, k: float, count: int, key: int) -> void:
	var grow := Anim.ease_out(minf(k * 1.25, 1.0))
	var fade := 1.0 - maxf(0.0, k - 0.7) / 0.3
	for j in count:
		var h := fposmod(sin((key * 7 + j) * 12.9898) * 43758.5453, 1.0)
		var base := PI * (0.12 + 0.76 * (float(j) + 0.5) / float(count)) + (h - 0.5) * 0.25
		var pts := PackedVector2Array()
		var steps := 10
		var len := size * (0.7 + 0.6 * h)
		var cur := p
		var dir := base
		pts.append(cur)
		for s in steps:
			if float(s) / steps > grow:
				break
			dir += sin(float(s) * 1.3 + h * 6.0) * 0.28
			cur += Vector2.from_angle(dir) * len / steps
			pts.append(cur)
		if pts.size() >= 2:
			c.draw_polyline(pts, Color(col.darkened(0.25), 0.9 * fade), 2.4, true)
			c.draw_polyline(pts, Color(col.lightened(0.15), 0.55 * fade), 1.0, true)
			if grow < 1.0:
				c.draw_circle(pts[pts.size() - 1], 2.6, Color(col.lerp(Color.WHITE, 0.6), 0.9 * fade))
			# Une radicelle au milieu.
			if pts.size() > 5:
				var m: Vector2 = pts[pts.size() / 2]
				var side := Vector2.from_angle(base + (1.0 if j % 2 == 0 else -1.0) * 0.9)
				c.draw_line(m, m + side * size * 0.28 * grow, Color(col.darkened(0.2), 0.8 * fade), 1.4, true)
	c.draw_arc(p, 15.0 + 8.0 * Anim.ease_out(k), 0.0, TAU, 32, Color(col.lerp(Color.WHITE, 0.4), 0.7 * (1.0 - k)), 2.0)


## Héritage d'un gardien qui s'ouvre (tree_ui.gd › _ash_falls) : le médaillon de cendre pâlit et
## s'efface, ses flocons tombent en tournoyant ; k de 0 à 1.
static func ash_fall(c: CanvasItem, p: Vector2, r: float, k: float, key: int, w: float, reduced := false) -> void:
	var ash := Art.c("brume").lightened(0.25)
	var cover := 1.0 - Anim.ease_out(minf(k * 1.6, 1.0))
	if cover > 0.0:
		c.draw_circle(p, r * 1.05, Color(ash, 0.85 * cover))
		c.draw_arc(p, r * 1.05, 0.0, TAU, 24, Color(Art.ec("cendre"), 0.7 * cover), maxf(1.5, 1.2 * w))
	if reduced:
		return
	var light := Art.ec("cendre", "clair")
	var col := Art.ec("cendre")
	for i in 9:
		var h := absi(hash(key * 31 + i))
		var a := (h % 628) / 100.0
		var start := p + Vector2.from_angle(a) * r * (0.3 + 0.6 * ((h >> 4) % 100) / 100.0)
		var u := clampf(k * 1.2 - (i % 3) * 0.08, 0.0, 1.0)
		var drift := sin(u * 6.0 + i) * r * 0.35
		var q := start + Vector2(drift, u * r * 3.2)
		var fade := (1.0 - u) * minf(u * 6.0, 1.0)
		c.draw_circle(q, r * (0.06 + 0.04 * (h % 3)), Color(col if i % 2 == 0 else light, 0.8 * fade))
	# Une lueur de sève monte du nœud libéré.
	var glow := sin(minf(k, 1.0) * PI)
	c.draw_arc(p, r * (1.1 + 0.5 * k), 0.0, TAU, 32, Color(Art.ec("seve", "clair"), 0.45 * glow), maxf(2.0, 2.5 * w))


# --- Arbre en planche botanique (piste 10) ---

## Écorce gravée d'une branche : hachures en travers du côté de l'ombre, deux fils de bois le long.
static func engrave_limb(c: CanvasItem, line: PackedVector2Array, w0: float, w1: float, z: float, v: int, ink := Color(0, 0, 0, 0)) -> void:
	if ink.a <= 0.0:
		ink = Color(Art.c("contour"), 0.42)
	var px := 1.0 / z
	var gap := maxf((5.0 if v > 1 else 7.0) * px, 2.5)
	var hatch := PackedVector2Array()
	var n := line.size()
	var length := 0.0
	for i in n - 1:
		length += line[i].distance_to(line[i + 1])
	var count := int(length / gap)
	for s in count:
		var k := float(s) / maxf(count, 1)
		var q := _at(line, k)
		var t := (_at(line, minf(k + 0.01, 1.0)) - _at(line, maxf(k - 0.01, 0.0))).normalized()
		var o := t.orthogonal()
		var wk := lerpf(w0, w1, k) * 0.5
		if wk < 1.5 * px:
			break
		hatch.append(q + o * wk * 0.15)
		hatch.append(q + o * wk * 0.92 + t * wk * 0.25)
	if hatch.size() >= 2:
		c.draw_multiline(hatch, ink, maxf(0.7 * px, 0.6))
	# Fils du bois : deux traits fins qui suivent la branche.
	for d in [-0.45, 0.1]:
		var grain := _offset(line, w0 * d * 0.5, w1 * d * 0.5)
		c.draw_polyline(grain, Color(ink, ink.a * 0.7), maxf(0.8 * px, 0.6))


## Feuillage des six maîtresses branches, dans la couche fixe (à la résolution de l'écran : le fond
## cuit est trop grossier pour des feuilles). Seules les touffes dans area sont dessinées.
static func limbs_foliage(c: CanvasItem, extent: float, colors: Array, z: float, area: Rect2) -> void:
	var count := colors.size()
	var sector := TAU / count
	for bi in count:
		var a := (bi + 0.5) * sector - PI / 2.0
		foliage(c, _limb_line(a, 0.0, 0.93 * extent, bi, extent), 0.13 * extent, colors[bi], z, bi, area)


## Vue d'ensemble (lot C) : chaque maîtresse branche porte quelques houppiers, des masses de feuillage
## gravées à la teinte de sa région (contour festonné, ombre hachurée du côté opposé à la lumière, en
## haut à gauche). mass (0..1) : 1 en vue d'ensemble, s'efface en zoomant, quand les feuilles prennent le relais.
static func crowns(c: CanvasItem, extent: float, colors: Array, z: float, area: Rect2, mass: float) -> void:
	if mass <= 0.0:
		return
	var count := colors.size()
	var sector := TAU / count
	var px := 1.0 / z
	var light := -LIGHT_SHADOW
	for bi in count:
		var a := (bi + 0.5) * sector - PI / 2.0
		var col: Color = colors[bi]
		# Une couronne par région : des masses réparties dans le secteur, plus grosses vers le milieu.
		for s in 11:
			var h := sin(s * 91.7 + bi * 37.1) * 43758.5453
			h -= floorf(h)
			var h2 := sin(s * 17.3 + bi * 11.9) * 24634.6345
			h2 -= floorf(h2)
			var k := 0.32 + 0.6 * float(s) / 10.0
			var big := extent * lerpf(0.13, 0.09, k) * (0.8 + 0.4 * h)
			var spread := (h2 - 0.5) * sector * lerpf(0.35, 0.7, k)
			var p := Vector2.from_angle(a + spread) * extent * k
			if not area.grow(big * 1.3).has_point(p):
				continue
			var outline := PackedVector2Array()
			var inner := PackedVector2Array()
			var ph := h * TAU
			for i in 29:
				var th := TAU * i / 28.0
				var rr := big * (0.82 + 0.18 * absf(sin(3.5 * th + ph)))
				outline.append(p + Vector2.from_angle(th) * rr)
				# Ombre : la même masse, plus petite et poussée à l'opposé de la lumière.
				inner.append(p - light * big * 0.22 + Vector2.from_angle(th) * rr * 0.7)
			outline.remove_at(28)
			inner.remove_at(28)
			c.draw_colored_polygon(outline, Color(col.darkened(0.4), 0.2 * mass))
			c.draw_colored_polygon(inner, Color(col.darkened(0.7), 0.16 * mass))
			outline.append(outline[0])
			c.draw_polyline(outline, Color(col.darkened(0.15), 0.42 * mass), maxf(1.2 * px, 0.8))
			# Reflet : un arc clair du côté de la lumière.
			var la := light.angle()
			c.draw_arc(p, big * 0.72, la - 0.7, la + 0.7, 10, Color(col.lightened(0.35), 0.3 * mass), maxf(1.4 * px, 0.8))


## Nœud majeur en relief (vue d'ensemble) : ombre portée à l'opposé de la lumière, puis reflet après le
## médaillon (relief_light).
static func relief_shadow(c: CanvasItem, shape: PackedVector2Array, p: Vector2, r: float) -> void:
	var off := LIGHT_SHADOW * r * 0.3
	var col := Color(0.0, 0.0, 0.0, 0.35)
	if shape.is_empty():
		c.draw_circle(p + off, r * 1.08, col)
		return
	var moved := PackedVector2Array()
	for q in shape:
		moved.append(p + (q - p) * 1.08 + off)
	c.draw_colored_polygon(moved, col)


static func relief_light(c: CanvasItem, p: Vector2, r: float, w: float) -> void:
	var la := (-LIGHT_SHADOW).angle()
	c.draw_arc(p, r * 0.74, la - 0.75, la + 0.75, 12, Color(1.0, 1.0, 1.0, 0.32), maxf(r * 0.12, 1.2 * w))


## Feuillage sur une maîtresse branche : touffes de feuilles teintées, de part et d'autre, avec leur
## pétiole gravé ; plus fines vers le bout de la branche.
static func foliage(c: CanvasItem, line: PackedVector2Array, w0: float, col: Color, z: float, key: int, area: Rect2) -> void:
	var leaf := col.darkened(0.5)
	var vein := Color(col.darkened(0.75), 0.7)
	var count := 56
	for s in count:
		var k := 0.14 + 0.84 * s / float(count)
		var q := _at(line, k)
		var t := (_at(line, minf(k + 0.01, 1.0)) - _at(line, k - 0.01)).normalized()
		var h := sin(s * 12.9898 + key * 78.233) * 43758.5453
		h -= floorf(h)
		var side := 1.0 if (s + key) % 2 == 0 else -1.0
		var size := w0 * lerpf(0.32, 0.12, k) * (0.75 + 0.5 * h)
		var a := t.angle() + side * (0.7 + 0.6 * h)
		var base := q + t.orthogonal() * side * w0 * lerpf(0.45, 0.08, k) * (0.4 + 0.6 * h)
		if not area.grow(size * 2.2).has_point(base):
			continue
		var d := Vector2.from_angle(a)
		Art._leaf(c, base + d * size, size, a, Color(leaf.lerp(col, 0.25 * h), 0.6))
		# Nervure et deux nervures secondaires, comme sur une planche gravée.
		c.draw_line(base, base + d * size * 1.9, vein, maxf(0.8 / z, 0.6))
		for f in [0.7, 1.2]:
			var m: Vector2 = base + d * size * f
			c.draw_line(m, m + d.rotated(side * 0.7) * size * 0.3, Color(vein, 0.45), maxf(0.6 / z, 0.5))


## Petit nœud en bourgeon (dir : vers l'extérieur de l'arbre). Fermé tant qu'il n'est pas appris,
## entrouvert quand il est disponible, ouvert en deux feuilles une fois appris.
static func bud(c: CanvasItem, p: Vector2, r: float, st: String, col: Color, w: float, detail: bool, dir: Vector2) -> void:
	var o := dir.orthogonal()
	match st:
		"owned":
			c.draw_circle(p, r * 1.8, Color(col, 0.14))
			var a := dir.angle()
			Art._leaf(c, p + Vector2.from_angle(a - 0.55) * r * 0.95, r * 0.95, a - 0.55, col.darkened(0.15))
			Art._leaf(c, p + Vector2.from_angle(a + 0.55) * r * 0.95, r * 0.95, a + 0.55, col)
			if detail:
				for sgn in [-1.0, 1.0]:
					var aa: float = a + sgn * 0.55
					c.draw_line(p, p + Vector2.from_angle(aa) * r * 1.7, Color(Art.c("contour"), 0.55), maxf(0.8, w))
			c.draw_circle(p, r * 0.38, col.lerp(Color.WHITE, 0.45))
		"available":
			c.draw_circle(p, r, col.darkened(0.72))
			c.draw_arc(p, r, 0.0, TAU, 20, Color(col, 0.85), maxf(2.0, 1.2 * w))
			_bud_shape(c, p, r * 0.8, dir, o, col.darkened(0.1), 0.42, w)
		_:
			c.draw_circle(p, r, col.darkened(0.86).lerp(Color(0.1, 0.1, 0.1), 0.35))
			c.draw_arc(p, r, 0.0, TAU, 16, Color(col, 0.2), maxf(2.0, 1.2 * w))
			_bud_shape(c, p, r * 0.75, dir, o, Color(col.darkened(0.55), 0.85), 0.3, w)


static func _bud_shape(c: CanvasItem, p: Vector2, r: float, dir: Vector2, o: Vector2, col: Color, wide: float, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var k := float(i) / 12.0
		var a := k * TAU
		var along := cos(a)
		var across := sin(a) * wide * (1.0 - 0.55 * maxf(along, 0.0))
		pts.append(p + dir * along * r + o * across * r)
	c.draw_colored_polygon(pts, col)
	c.draw_line(p - dir * r * 0.9, p + dir * r * 0.95, Color(Art.c("contour"), 0.5), maxf(0.6, w * 0.8))


## Sceau gravé d'un médaillon : hachures dans le bas à droite, comme l'ombre d'une gravure ; en
## gravure riche, une couronne de pétales autour des nœuds appris.
static func seal(c: CanvasItem, p: Vector2, r: float, st: String, col: Color, w: float, detail: bool) -> void:
	var hatch := PackedVector2Array()
	var d := Vector2(0.7071, -0.7071)
	var o := Vector2(0.7071, 0.7071)
	for i in 5:
		var off := r * (0.12 + 0.13 * i) * 0.8
		var half := sqrt(maxf(0.0, (r * 0.72) * (r * 0.72) - off * off))
		var m := p + o * off
		hatch.append(m - d * half)
		hatch.append(m + d * half)
	c.draw_multiline(hatch, Color(0, 0, 0, 0.32 if st == "owned" else 0.4), maxf(0.8, w))
	if botanique > 1 and st == "owned":
		for i in 8:
			var a := TAU * i / 8.0 + 0.2
			Art._leaf(c, p + Vector2.from_angle(a) * r * 1.32, r * 0.24, a, Color(col.lerp(Color.WHITE, 0.25), 0.75))
