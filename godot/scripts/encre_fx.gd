## Encre et pigment des signatures (vague B de l'étude graphique, 1/12) : les effets des attaques et
## des compétences quittent le cercle parfait et l'aplat numérique pour un dessin à l'encre.
##   lavis   : une tache de pigment au bord irrégulier, plus soutenue au bord (le pigment s'y dépose
##             en séchant, comme une aquarelle), au lieu d'un disque plat translucide ;
##   cercle  : un cercle tracé d'un coup de pinceau, appuyé puis relâché, qui ne se referme pas tout à
##             fait exactement (léger dépassement), au lieu d'un anneau d'épaisseur constante ;
##   pinceau : un coup de pinceau effilé le long d'un chemin (Ink.brush dans le repère du monde).
## Les petits points (r < PETIT) et les disques opaques restent des cercles nets : ils coûtent peu et
## ce sont des éclats, pas des taches. Les contours sont des tables de rayons précalculées.
## Réglages : data/feel.json › encre (force 0 : rendu d'avant, pour comparer).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const Content = preload("res://scripts/content.gd")

## En dessous, un disque reste un cercle net (éclat, goutte, particule).
const PETIT := 14.0
## Au-delà de cette opacité, un disque est un objet (perle, cœur de lumière), pas un lavis.
const OPAQUE := 0.6

## Niveau de détail des effets (lot 7 du plan de performances, 5/12), posé par main.gd comme celui des
## Flétris (Enemy.lod_level : beaucoup de Flétris à l'écran, en jeu et au banc ; 0 dans les captures) :
## 0 : tout ; 1 : rubans (cercles, rayons, arcs) sans leurs deux bords lissés ; 2 : aussi des rayons
## en deux fois moins de points, et des impacts de graine et d'épine à moins d'éclats (skill_fx.gd).
static var leger := 0

static var _tables := {}
static var _tuned := false
static var _force := 1.0
static var _bord := 2.2
static var _bosse := 0.045


static func _feel() -> void:
	if _tuned:
		return
	_tuned = true
	var f = Content.feel().get("encre", {})
	if f is Dictionary:
		_force = float(f.get("force", 1.0))
		_bord = float(f.get("bord", 2.2))
		_bosse = float(f.get("bosse", 0.045))


static func on() -> bool:
	_feel()
	return _force > 0.0


## Table des rayons (1 ± bosse) d'un contour de n points : trois ondes lentes, déphasées par seed.
static func _table(n: int, seed: int) -> PackedFloat32Array:
	var key := n * 64 + (seed & 63)
	if _tables.has(key):
		return _tables[key]
	var t := PackedFloat32Array()
	t.resize(n)
	var s := float(seed & 63) * 1.618
	for i in n:
		var a := TAU * i / n
		t[i] = 1.0 + _bosse * (0.55 * sin(a * 3.0 + s) + 0.3 * sin(a * 5.0 + s * 2.3) + 0.15 * sin(a * 9.0 + s * 0.7))
	_tables[key] = t
	return t


static func _pts(p: Vector2, r: float, n: int, seed: int, squash := 1.0) -> PackedVector2Array:
	var t := _table(n, seed)
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var a := TAU * i / n
		out[i] = p + Vector2(cos(a), sin(a) * squash) * r * t[i]
	return out


static func _n(r: float) -> int:
	return clampi(int(r / 2.6), 24, 112)


## Indices d'un lavis de n points : centre (0), anneau intérieur (1..n), bord (n+1..2n).
static var _idx := {}


static func _indices(n: int) -> PackedInt32Array:
	if _idx.has(n):
		return _idx[n]
	var ix := PackedInt32Array()
	for i in n:
		var j := (i + 1) % n
		ix.append_array([0, 1 + i, 1 + j])
		ix.append_array([1 + i, 1 + n + i, 1 + n + j])
		ix.append_array([1 + i, 1 + n + j, 1 + j])
	_idx[n] = ix
	return ix


## Remplace draw_circle : lavis pour les grandes taches translucides, cercle net sinon.
static func disque(ci: CanvasItem, p: Vector2, r: float, col: Color, seed := -1) -> void:
	if r < PETIT or col.a >= OPAQUE or col.a <= 0.002 or not on():
		ci.draw_circle(p, r, col)
		return
	lavis(ci, p, r, col, seed)


## Tache de pigment : pâle au cœur, le pigment se dépose et fonce vers le bord, bord net.
static func lavis(ci: CanvasItem, p: Vector2, r: float, col: Color, seed := -1, squash := 1.0) -> void:
	var sd := seed if seed >= 0 else int(r * 0.37)
	var n := _n(r)
	var t := _table(n, sd)
	var t2 := _table(n, sd + 11)
	var pts := PackedVector2Array()
	pts.resize(2 * n + 1)
	var cols := PackedColorArray()
	cols.resize(2 * n + 1)
	var a := col.a
	# Le cœur du pigment glisse un peu vers l'ombre (bas droite).
	pts[0] = p + Vector2(r, r * squash) * 0.06
	cols[0] = Color(col, a * 0.5)
	var edge := PackedVector2Array()
	edge.resize(n + 1)
	for i in n:
		var ang := TAU * i / n
		var d := Vector2(cos(ang), sin(ang) * squash)
		pts[1 + i] = p + d * r * 0.72 * t2[i]
		cols[1 + i] = Color(col, a * 0.72)
		pts[1 + n + i] = p + d * r * t[i]
		cols[1 + n + i] = Color(col, minf(1.0, a * 1.5))
		edge[i] = pts[1 + n + i]
	edge[n] = edge[0]
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _indices(n), pts, cols)
	# Le bord net seulement pour une grande tache (les bouffées d'un nuage restent douces).
	if r >= 45.0:
		ci.draw_polyline(edge, Color(col, minf(1.0, a * _bord)), clampf(r * 0.022, 1.2, 3.2), true)


## Remplace draw_arc(p, r, 0, TAU, n, col, w) : un cercle tracé d'un coup de pinceau.
static func cercle(ci: CanvasItem, p: Vector2, r: float, col: Color, w := 1.0, seed := -1) -> void:
	if r < PETIT or col.a <= 0.002 or not on():
		ci.draw_arc(p, r, 0.0, TAU, maxi(16, _n(r)), col, w, true)
		return
	var sd := seed if seed >= 0 else int(r * 0.53)
	var n := _n(r)
	var wid := maxf(w, 1.2) * 1.15
	# Le tracé ne dépend que de (n, sd) : directions, rayon relatif, appui et pression gardés.
	var tr: Array = _trace(n, sd)
	var dirs: PackedVector2Array = tr[0]
	var rel: PackedFloat64Array = tr[1]
	var ends: PackedFloat64Array = tr[2]
	var press: PackedFloat64Array = tr[3]
	var m := dirs.size()
	var pts := PackedVector2Array()
	pts.resize(m)
	var widths := PackedFloat32Array()
	widths.resize(m)
	for j in m:
		pts[j] = p + dirs[j] * r * rel[j]
		widths[j] = wid * ends[j] * press[j]
	# En deux moitiés (un ruban qui se recouvre ne se triangule pas).
	var half := m / 2
	_ribbon(ci, pts.slice(0, half + 1), widths.slice(0, half + 1), col)
	_ribbon(ci, pts.slice(half), widths.slice(half), col)


static var _traces := {}


## Tracé d'un cercle au pinceau de n points, graine sd : [directions, rayon relatif, appui, pression].
static func _trace(n: int, sd: int) -> Array:
	var key := n * 4096 + (sd & 4095)
	if _traces.has(key) and _traces[key][4] == sd:
		return _traces[key]
	var t := _table(n, sd + 3)
	var a0 := float(sd & 15) * 0.41
	var over := 0.18
	var total := TAU + over
	var m := n + int(n * over / TAU) + 1
	var dirs := PackedVector2Array()
	dirs.resize(m)
	var rel := PackedFloat64Array()
	rel.resize(m)
	var ends := PackedFloat64Array()
	ends.resize(m)
	var press := PackedFloat64Array()
	press.resize(m)
	for j in m:
		var u := float(j) / (m - 1)
		var ang := a0 + total * u
		var ti: float = t[posmod(int(round(ang / TAU * n)), n)]
		dirs[j] = Vector2(cos(ang), sin(ang))
		rel[j] = 1.0 + (ti - 1.0) * 0.6
		# Appuyé au départ, relâché à la fin ; la pression ondule le long du tour.
		ends[j] = clampf(minf(u / 0.05, (1.0 - u) / 0.1), 0.1, 1.0)
		press[j] = clampf(0.85 + 0.35 * sin(u * TAU * 2.0 + float(sd)) + 6.0 * (ti - 1.0), 0.35, 1.5)
	var tr := [dirs, rel, ends, press, sd]
	_traces[key] = tr
	return tr


## Couleur unique d'un ruban ou d'une forme (réutilisée d'un appel à l'autre).
static var _one := PackedColorArray([Color.WHITE])
static var _ribbon_idx := {}


## Indices d'un ruban de n points (deux triangles par segment), gardés par taille.
static func _ribbon_indices(n: int) -> PackedInt32Array:
	if _ribbon_idx.has(n):
		return _ribbon_idx[n]
	var ix := PackedInt32Array()
	ix.resize(6 * (n - 1))
	for i in n - 1:
		var j := 6 * i
		ix[j] = 2 * i
		ix[j + 1] = 2 * i + 1
		ix[j + 2] = 2 * i + 2
		ix[j + 3] = 2 * i + 1
		ix[j + 4] = 2 * i + 3
		ix[j + 5] = 2 * i + 2
	_ribbon_idx[n] = ix
	return ix


## Ruban de largeur variable en triangles, bords lissés par une ligne fine.
static func _ribbon(ci: CanvasItem, pts: PackedVector2Array, widths: PackedFloat32Array, col: Color) -> void:
	var n := pts.size()
	if n < 2:
		return
	var verts := PackedVector2Array()
	verts.resize(2 * n)
	var left := PackedVector2Array()
	left.resize(n)
	var right := PackedVector2Array()
	right.resize(n)
	var last := n - 1
	for i in n:
		var a := pts[i]
		var o := (pts[i + 1 if i < last else last] - pts[i - 1 if i > 0 else 0]).normalized().orthogonal() * maxf(widths[i] * 0.5 - 0.35, 0.05)
		var l := a + o
		var r := a - o
		left[i] = l
		right[i] = r
		verts[2 * i] = l
		verts[2 * i + 1] = r
	_one[0] = col
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _ribbon_indices(n), verts, _one)
	if leger > 0:
		return
	var e := Color(col, col.a * 0.4)
	ci.draw_polyline(left, e, 0.8, true)
	ci.draw_polyline(right, e, 0.8, true)


## Coup de pinceau effilé dans le repère du monde.
static func pinceau(ci: CanvasItem, pts: PackedVector2Array, w: float, col: Color, taper_start := 0.0, taper_end := 0.0) -> void:
	Ink.brush(ci, Transform2D.IDENTITY, pts, w, col, taper_start, taper_end)


## Remplace draw_colored_polygon : une forme translucide assez grande (secteur, cône, voile) reçoit le
## bord où le pigment se dépose ; les petites formes et les formes opaques (épines, feuilles) restent nettes.
static func forme(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	# Petite forme loin de l'origine (étages, à ~10 000 px) : la triangulation peut échouer (erreur
	# « Invalid polygon data ») ; on la vérifie pour les formes de moins de 16 px.
	# Une seule triangulation (draw_colored_polygon la refaisait) : mêmes triangles, mêmes pixels.
	if pts.size() < 3:
		ci.draw_colored_polygon(pts, col)
		return
	var box := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		box = box.expand(q)
	var tri := Geometry2D.triangulate_polygon(pts)
	if tri.is_empty():
		if minf(box.size.x, box.size.y) < 16.0:
			return
		ci.draw_colored_polygon(pts, col)
	else:
		_one[0] = col
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), tri, pts, _one)
	if col.a >= OPAQUE or col.a <= 0.002 or not on():
		return
	var sz := maxf(box.size.x, box.size.y)
	if sz < 40.0:
		return
	var edge := pts.duplicate()
	edge.append(pts[0])
	ci.draw_polyline(edge, Color(col, minf(1.0, col.a * _bord)), clampf(sz * 0.011, 1.2, 3.0), true)


## Lavis à contour libre (nuage, flaque) : rayon(angle) donné par une fonction, même dépôt au bord.
## lobes : nombre de bosses ; phase et vie font onduler le contour (un nuage qui respire).
static func nuee(ci: CanvasItem, p: Vector2, r: float, col: Color, lobes := 7, phase := 0.0, vie := 0.0, bord := true) -> void:
	if col.a <= 0.002:
		return
	var n := _n(r)
	var pts := PackedVector2Array()
	pts.resize(2 * n + 1)
	var cols := PackedColorArray()
	cols.resize(2 * n + 1)
	var a := col.a
	pts[0] = p + Vector2(r, r) * 0.05
	cols[0] = Color(col, a * 0.45)
	var edge := PackedVector2Array()
	edge.resize(n + 1)
	for i in n:
		var ang := TAU * i / n
		# Bosses arrondies (valeur absolue d'un sinus : des volutes, pas des pointes).
		var m := 0.84 + 0.14 * absf(sin(ang * lobes * 0.5 + phase)) + 0.05 * sin(ang * 3.0 + vie * 1.3 + phase)
		var d := Vector2(cos(ang), sin(ang))
		pts[1 + i] = p + d * r * m * 0.7
		cols[1 + i] = Color(col, a * 0.7)
		pts[1 + n + i] = p + d * r * m
		cols[1 + n + i] = Color(col, minf(1.0, a * 1.6))
		edge[i] = pts[1 + n + i]
	edge[n] = edge[0]
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _indices(n), pts, cols)
	if bord:
		ci.draw_polyline(edge, Color(col, minf(1.0, a * _bord)), clampf(r * 0.02, 1.2, 3.0), true)


## Ruban de largeur variable (public) : widths[i] est la largeur au point i.
static func ruban(ci: CanvasItem, pts: PackedVector2Array, widths: PackedFloat32Array, col: Color) -> void:
	if col.a <= 0.002:
		return
	_ribbon(ci, pts, widths, col)


## Rayon tracé d'un coup de pinceau : plein au départ, la pression ondule le long du trait, la pointe
## s'effile. seed décale l'ondulation (chaque couche d'un rayon a la sienne).
static func rayon(ci: CanvasItem, from: Vector2, to: Vector2, w: float, col: Color, seed := 0.0, steps := 24) -> void:
	if col.a <= 0.002 or w <= 0.0:
		return
	if leger >= 2:
		steps = maxi(6, steps / 2)
	if not on():
		ci.draw_line(from, to, col, w, true)
		return
	var d := to - from
	var nrm := d.normalized().orthogonal()
	# Pression, pointe, départ et ondulation ne dépendent que de (steps, seed) : gardés.
	var pr: Array = _profil_rayon(steps, seed)
	var us: PackedFloat64Array = pr[0]
	var press: PackedFloat64Array = pr[1]
	var tip: PackedFloat64Array = pr[2]
	var start: PackedFloat64Array = pr[3]
	var wave: PackedFloat64Array = pr[4]
	var pts := PackedVector2Array()
	pts.resize(steps + 1)
	var widths := PackedFloat32Array()
	widths.resize(steps + 1)
	for i in steps + 1:
		pts[i] = from + d * us[i] + nrm * w * 0.06 * wave[i]
		widths[i] = w * press[i] * tip[i] * start[i]
	_ribbon(ci, pts, widths, col)


static var _profils := {}


## Profil d'un rayon de steps segments, graine seed : [u, pression, pointe, départ, ondulation].
static func _profil_rayon(steps: int, seed: float) -> Array:
	var key := seed * 1024.0 + steps
	if _profils.has(key):
		var got: Array = _profils[key]
		if got[5] == steps and got[6] == seed:
			return got
	var us := PackedFloat64Array()
	var press := PackedFloat64Array()
	var tip := PackedFloat64Array()
	var start := PackedFloat64Array()
	var wave := PackedFloat64Array()
	for a in [us, press, tip, start, wave]:
		a.resize(steps + 1)
	for i in steps + 1:
		var u := float(i) / steps
		us[i] = u
		press[i] = 1.0 + 0.16 * sin(u * 11.0 + seed) + 0.08 * sin(u * 29.0 + seed * 2.3)
		tip[i] = clampf((1.0 - u) / 0.1, 0.6, 1.0)
		start[i] = clampf(u / 0.03, 0.6, 1.0)
		wave[i] = sin(u * 7.0 + seed)
	var pr := [us, press, tip, start, wave, steps, seed]
	if _profils.size() > 512:
		_profils.clear()
	_profils[key] = pr
	return pr


## Arc tracé au pinceau de a0 à a1 (radians) : appuyé au départ, effilé à l'arrivée (recharge).
static func arc(ci: CanvasItem, p: Vector2, r: float, a0: float, a1: float, col: Color, w := 2.0) -> void:
	if col.a <= 0.002 or absf(a1 - a0) < 0.01:
		return
	if not on():
		ci.draw_arc(p, r, a0, a1, 48, col, w, true)
		return
	var n := clampi(int(absf(a1 - a0) * r / 4.0), 6, 64)
	var pts := PackedVector2Array()
	var widths := PackedFloat32Array()
	for i in n + 1:
		var u := float(i) / n
		var ang := lerpf(a0, a1, u)
		pts.append(p + Vector2(cos(ang), sin(ang)) * r)
		var ends := clampf(minf(u / 0.04 + 0.5, (1.0 - u) / 0.15), 0.25, 1.0)
		widths.append(w * 1.3 * ends * (0.9 + 0.12 * sin(ang * 3.0)))
	_ribbon(ci, pts, widths, col)
