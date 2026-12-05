## La descente marque la surface (worldbuilding W1, 5/12) : l'état d'un gardien de région vis-à-vis de sa vraie forme et les dessins qui le disent en surface.
##
## Chaque gardien de surface a sa vraie forme sous terre (etages.json › gardiens_cfg › <id> › chambre =
## sa région ; le fond, la Racine de la Flétrissure, n'en fait pas partie). Trois états, lus sur les
## drapeaux, sans un mot :
##   - « avant » : le gardien de surface est vaincu, sa vraie forme pas encore. Le mal a quitté l'arène
##     guérie par une fine racine de cendre qui s'enfonce vers la Graine (descente_racines.gd) ;
##   - pendant le combat : la vraie forme porte, brûlé, le signe de son gardien (vraie_forme.gd ›
##     brand_point, draw_brand ici), le même que sur sa pierre de la Graine ;
##   - « apres » : la vraie forme est vaincue. La racine de cendre est effacée, la pierre du gardien se
##     couvre de radicelles claires (gardiens_pierres.gd › state « racines »), la stèle montre la vraie
##     forme en filigrane derrière le gardien (guardian_stele.gd), et l'arène guérie passe au stade adulte
##     (boss_<région>.gd › draw_victory, adult()).
##
## Le souvenir d'un cycle (worldbuilding W4, 5/12) : au New Game+, l'arène est de nouveau à guérir, mais le
## sol garde l'empreinte fanée de ce qu'elle a été, comme une plante pressée dans un herbier. note_cycle
## (Cycles.advance_state) note, par région, le stade le plus haut atteint (drapeau trace_<région> : 1 guérie,
## 2 adulte) ; draw_souvenir l'imprime sous le gardien endormi (boss_arena.gd).
## Aucun effet sur la partie : dessin seulement. Hors de la descente (démo, « actif » faux), rien ne change.
extends RefCounted

## etages.gd est lu à la demande (load) : il nomme l'autoload Game, et les tests qui préchargent ce
## script (par gardiens_pierres.gd) le compilent avant les autoloads.
const ETAGES_PATH := "res://scripts/etages.gd"
const Regions = preload("res://scripts/regions.gd")

## Région → [étage, id du gardien d'étage], lu une fois dans etages.json.
static var _pairs: Dictionary = {}


static func _node(n: String) -> Node:
	var ml := Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null(n) if ml is SceneTree else null


static func _flags() -> Dictionary:
	var g := _node("Game")
	return g.flags if g != null else {}


## Toutes les régions qui ont une vraie forme : {région: [étage, id]} (le fond exclu).
static func pairs() -> Dictionary:
	_ensure()
	return _pairs.duplicate(true)


static func _ensure() -> void:
	if _pairs.is_empty():
		var es: GDScript = load(ETAGES_PATH)
		var data: Dictionary = es.load_data()
		for n in range(1, int(es.FOND)):
			var cfg = es.resolve(data, "gardiens_cfg", {}, n)
			if not cfg is Dictionary:
				continue
			for id in cfg:
				var c = cfg[id]
				var reg := str(c.get("chambre", "")) if c is Dictionary else ""
				if reg != "" and Regions.exists(reg) and not _pairs.has(reg):
					_pairs[reg] = [n, str(id)]


## [étage, id] de la vraie forme d'une région, [] sans elle.
static func pair_of(region: String) -> Array:
	_ensure()
	return _pairs.get(region, [])


## Région de surface d'une vraie forme (étage n, id), "" sans elle.
static func region_of(n: int, id: String) -> String:
	_ensure()
	for reg in _pairs:
		var p: Array = _pairs[reg]
		if int(p[0]) == n and str(p[1]) == id:
			return reg
	return ""


## Drapeau de la vraie forme d'une région ("" sans elle).
static func true_form_flag(region: String) -> String:
	var p := pair_of(region)
	return "etage%d_%s" % [int(p[0]), str(p[1])] if not p.is_empty() else ""  # Etages.flag


## La descente existe dans cette partie (autoload Etages ; vrai sans lui, pour les dessins de test).
static func descent_on() -> bool:
	var e := _node("Etages")  # i18n: non (autoload)
	return e == null or bool(e.active())


## État de la trace d'une région : "" (rien à montrer), "avant" ou "apres".
static func stage(region: String, flags = null) -> String:
	if flags == null:
		flags = _flags()
	var f := true_form_flag(region)
	if f == "" or not descent_on() or not bool(flags.get(Regions.boss_flag(region), false)):
		return ""
	return "apres" if bool(flags.get(f, false)) else "avant"


## Couleurs de la cendre : le corps de la racine, son ombre, la braise de ses fentes.
static func ash() -> Color:
	return Color("5e5550")


static func ash_dark() -> Color:
	return Color("221b18")


## Le signe brûlé d'un gardien sur sa vraie forme (centre c, demi-taille s ; t : horloge, pour la braise
## qui couve) : une marque charbonneuse, la braise qui luit au fond du trait, un liseré de la couleur
## de la région autour (le lien avec sa pierre). k : 0 à 1, présence (s'efface à la mort).
static func draw_brand(ci: CanvasItem, region: String, c: Vector2, s: float, t: float, k := 1.0) -> void:
	if k <= 0.01:
		return
	const Gardiens = preload("res://scripts/world_art/gardiens_pierres.gd")
	var glow := 0.55 + 0.45 * sin(t * 2.2)
	var col := Gardiens.color(region)
	ci.draw_circle(c, s * 1.9, Color(Art.bc("encre"), 0.28 * k))
	ci.draw_circle(c, s * 1.55, Color(col, 0.10 * k))
	Gardiens.sigil(ci, region, c, s, Color(Art.bc("encre"), 0.9 * k), s * 0.62)
	Gardiens.sigil(ci, region, c, s, Color(Art.bc("braise"), (0.55 + 0.4 * glow) * k), s * 0.28)
	Gardiens.sigil(ci, region, c, s, Color(Art.bc("braise_coeur"), 0.5 * glow * k), s * 0.11)


## Radicelles claires sur une pierre (pied en p, hauteur hh, penche lean ; graine i pour le hasard) :
## de fines racines pâles qui montent du sol, s'accrochent au flanc et coiffent un peu la tête.
static func draw_rootlets(ci: CanvasItem, p: Vector2, hh: float, lean: float, i: int, col: Color) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 6113 + 31 * i
	var pale := Color(0.93, 0.89, 0.76)
	var ink := Color(Art.c("contour"), 0.55)
	var w := hh * 0.34
	for k in 7:
		var x0 := r.randf_range(-w * 0.55, w * 0.55)
		var top := r.randf_range(0.35, 0.95)
		var pts := PackedVector2Array()
		var n := 7
		for j in n + 1:
			var u := float(j) / n
			var y := -hh * top * u
			var x := x0 * (1.0 - 0.3 * u) + lean * (-y) + sin(u * 5.0 + k * 1.7) * 2.2
			pts.append(p + Vector2(x, y + 2.0))
		ci.draw_polyline(pts, ink, 2.4, true)
		ci.draw_polyline(pts, pale if k % 3 else pale.lerp(col, 0.25), 1.3, true)
		# Deux radicelles de côté.
		for j in [3, 5]:
			if j >= pts.size():
				continue
			var side := 1.0 if (k + j) % 2 == 0 else -1.0
			var a := pts[j]
			var b := a + Vector2(side * r.randf_range(4.0, 7.0), r.randf_range(-4.0, 1.0))
			ci.draw_line(a, b, pale.darkened(0.08), 1.0, true)
	# Un chevelu au pied, et deux bourgeons clairs.
	for k in 5:
		var a := p + Vector2(r.randf_range(-w * 0.8, w * 0.8), 3.0)
		ci.draw_line(a, a + Vector2(r.randf_range(-6.0, 6.0), r.randf_range(2.0, 5.0)), Color(pale, 0.8), 1.0, true)
	for k in 2:
		var b := p + Vector2(r.randf_range(-w * 0.3, w * 0.3) + lean * hh * 0.7, -hh * r.randf_range(0.65, 0.85))
		ci.draw_circle(b, 2.2, Color(Art.c("contour"), 0.6))
		ci.draw_circle(b, 1.5, Art.mc("commun", "", "seve").lightened(0.25))


# --- Le souvenir d'un cycle ---

## Drapeau du souvenir d'une région : 0 (rien), 1 (arène guérie), 2 (arène au stade adulte). Gardé d'un cycle
## à l'autre (Cycles.KEEP_PREFIXES).
const SOUVENIR_PREFIX := "trace_"


static func souvenir(region: String, flags = null) -> int:
	if flags == null:
		flags = _flags()
	return int(flags.get(SOUVENIR_PREFIX + region, 0))


## Fin d'un cycle (avant la remise à zéro des drapeaux) : le stade atteint par chaque arène guérie, sans jamais
## baisser (un cycle où l'on n'a pas guéri la région garde le souvenir du précédent).
static func note_cycle(flags: Dictionary) -> void:
	for reg in Regions.ids():
		if not bool(flags.get(Regions.boss_flag(reg), false)):
			continue
		var level := 2 if stage(reg, flags) == "apres" else 1
		flags[SOUVENIR_PREFIX + reg] = maxi(level, souvenir(reg, flags))


## L'empreinte d'une arène guérie au cycle d'avant, centrée en c (arène de rayon rad) : des feuilles pressées,
## pâles, en couronne sur le sol, à la couleur de la région. Niveau 1 : une couronne de neuf feuilles ; niveau 2
## (adulte) : une seconde couronne plus large et une tige pressée qui monte du centre.
static func draw_souvenir(ci: CanvasItem, region: String, c: Vector2, rad: float, level: int) -> void:
	if level <= 0:
		return
	const Gardiens = preload("res://scripts/world_art/gardiens_pierres.gd")
	const Ink = preload("res://scripts/creature_art/ink.gd")
	var col: Color = Gardiens.color(region)
	var paper := Color("e9dfc4")
	var body := Color(col.lerp(paper, 0.55), 0.16)
	var edge := Color(col.darkened(0.2).lerp(paper, 0.35), 0.28)
	var rings := [[0.36, 9, 0.17]]
	if level >= 2:
		rings.append([0.62, 14, 0.15])
	for ri in rings.size():
		var r: float = rad * float(rings[ri][0])
		var n: int = int(rings[ri][1])
		var l: float = rad * float(rings[ri][2])
		for i in n:
			# Le même tirage à chaque image : pas de hasard, des feuilles un peu inégales.
			var a := TAU * i / n + ri * 0.31 + 0.08 * sin(i * 2.7)
			var b := c + Vector2.from_angle(a) * r * Vector2(1.0, 0.62)
			var dir := a + PI * 0.5 * (1.0 if (i + ri) % 2 == 0 else -1.0) * 0.5
			var ll := l * (0.85 + 0.25 * sin(i * 1.9 + ri))
			var pts := Ink.leaf(b, dir, ll, ll * 0.42, 0.12 * (1.0 if i % 2 == 0 else -1.0))
			ci.draw_colored_polygon(pts, body)
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 1.2, true)
			ci.draw_line(b, b + Vector2.from_angle(dir) * ll * 0.9, edge, 1.0, true)
	if level >= 2:
		# La tige pressée, de la souche à la couronne.
		var base := c + Vector2(0, rad * 0.1)
		var top := c + Vector2(0, -rad * 0.34)
		ci.draw_line(base, top, edge, 2.2, true)
		for sd in [-1.0, 1.0]:
			var p0 := base.lerp(top, 0.6)
			var pts := Ink.leaf(p0, -PI * 0.5 + sd * 0.9, rad * 0.16, rad * 0.07, 0.1 * sd)
			ci.draw_colored_polygon(pts, body)
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 1.0, true)
