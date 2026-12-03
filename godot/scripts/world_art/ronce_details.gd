## Détails vivants du Roncier (petits secrets, R1), sans récompense : les ronces gardent la trace des charges des Chargeurs, et près du sanctuaire de l'Épine une ronce enlace une arme brisée.
##
## Appelé par ronce_vivant.gd : trace() à chaque charge vue par le monde vivant (react « charge »),
## ensure() de loin en loin quand le héros est dans la région. Deux nœuds, créés à la demande :
##   - Traces (juste sous le calque du sol du monde vivant) : tiges couchées et brisées le long du couloir
##     de la charge, qui se relèvent en TRACE_TIME secondes ; au plus TRACE_MAX bouts de couloir ;
##     trois appels de dessin, redessinés au plus quatre fois par seconde ;
##   - Arme (dans le calque trié du décor) : dessin fixe, redessiné seulement quand la terre revit
##     autour (une églantine s'ouvre alors sur la ronce).
extends RefCounted

const Regions = preload("res://scripts/regions.gd")

const TRACE_TIME := 90.0
const TRACE_MAX := 48
## Deux charges vues à moins de cette distance et de ce délai font un même couloir.
const TRACE_JOIN := 140.0
const TRACE_GAP := 0.6
## Place de l'arme : à côté du sanctuaire de l'Épine (distance à la graine, écart d'angle).
const ARME_DIST := 2290.0
const ARME_ANGLE := 0.25

static var _traces: Traces = null
static var _arme: Arme = null


## Une charge vue en « pos » (pieds du Flétri) : un bout de couloir de plus.
static func trace(life, pos: Vector2) -> void:
	# Sous le monde vivant, à côté de lui (et non dedans : son matériau ne vaut que pour son atlas).
	var host: Node = life.get_parent() if life.get_parent() != null else life
	if not is_instance_valid(_traces) or _traces.get_parent() != host:
		_traces = Traces.new()
		host.add_child(_traces)
		host.move_child(_traces, life.get_index())
	_traces.add(pos)


## L'arme brisée près du sanctuaire de l'Épine, posée une fois par monde.
static func ensure(life) -> void:
	var m = life.main
	if m == null or m.get("flora") == null or m.flora.trees_parent == null:
		return
	if is_instance_valid(_arme) and _arme.get_parent() == m.flora.trees_parent:
		return
	_arme = Arme.new()
	_arme.ground = m.get("ground")
	_arme.position = m.flora.push_out(Regions.place("ronce", {"dist": ARME_DIST, "angle": ARME_ANGLE}), 30.0)
	m.flora.trees_parent.add_child(_arme)


## Tiges couchées le long des couloirs de charge. Trois appels de dessin en tout (bandes de terre
## tassée, traits d'encre, tiges), redessinés au plus quatre fois par seconde.
class Traces extends Node2D:
	## {a, b, t, seed}
	var segs: Array = []
	var _clock := 0.0
	var _last_t := -100.0
	var _dirty := false
	var _next_draw := 0.0

	func add(pos: Vector2) -> void:
		var now := _clock
		var from := pos
		if not segs.is_empty():
			var last: Dictionary = segs[-1]
			if now - _last_t < TRACE_GAP and last["b"].distance_to(pos) < TRACE_JOIN:
				from = last["b"]
		_last_t = now
		if from.distance_to(pos) < 4.0 and not segs.is_empty() and segs[-1]["b"].distance_to(pos) < 4.0:
			return
		segs.append({"a": from, "b": pos, "t": now, "seed": hash(Vector2i(pos))})
		while segs.size() > TRACE_MAX:
			segs.pop_front()
		_dirty = true
		if _clock >= _next_draw:
			_next_draw = _clock + 0.25
			_dirty = false
			queue_redraw()

	func _process(delta: float) -> void:
		_clock += delta
		if segs.is_empty() or _clock < _next_draw:
			return
		# Nouvelle trace : au plus quatre fois par seconde ; sinon la trace pâlit une fois par seconde.
		_next_draw = _clock + (0.25 if _dirty else 1.0)
		_dirty = false
		segs = segs.filter(func(s): return _clock - s["t"] < TRACE_TIME)
		queue_redraw()

	func _draw() -> void:
		var ink := Art.c("contour")
		var stem := Art.c("decor").lerp(Art.c("or"), 0.35)
		var band_pts := PackedVector2Array()
		var band_cols := PackedColorArray()
		var ink_pts := PackedVector2Array()
		var ink_cols := PackedColorArray()
		var stem_pts := PackedVector2Array()
		var stem_cols := PackedColorArray()
		for s in segs:
			var age: float = (_clock - s["t"]) / TRACE_TIME
			# Couchées tout de suite, elles se relèvent lentement : la trace pâlit puis s'efface.
			var alpha := clampf((1.0 - age) * 1.6, 0.0, 1.0)
			if alpha <= 0.0:
				continue
			var a: Vector2 = s["a"]
			var b: Vector2 = s["b"]
			var dir := (b - a).normalized() if a.distance_to(b) > 1.0 else Vector2.RIGHT
			var nrm := dir.orthogonal()
			var r := RandomNumberGenerator.new()
			r.seed = s["seed"]
			# Le couloir foulé : une bande de terre tassée, plus sombre.
			band_pts.append_array(PackedVector2Array([a - dir * 6.0, b + dir * 6.0]))
			band_cols.append(Color(ink, 0.16 * alpha))
			var n := maxi(1, int(a.distance_to(b) / 16.0))
			for i in n:
				var p := a.lerp(b, (i + r.randf()) / n)
				for side: float in [-1.0, 1.0]:
					# Tiges rabattues de part et d'autre du couloir, couchées dans le sens de la charge,
					# avec une épine qui pointe.
					var root := p + nrm * side * r.randf_range(12.0, 20.0)
					var lay := (dir * 0.8 + nrm * side * r.randf_range(0.2, 0.6)).normalized()
					var tip := root + lay * r.randf_range(14.0, 24.0) * (1.0 - 0.4 * age)
					var m := root.lerp(tip, 0.6)
					ink_pts.append_array(PackedVector2Array([root, tip]))
					ink_cols.append(Color(ink, 0.7 * alpha))
					stem_pts.append_array(PackedVector2Array([root, tip, m, m + lay.orthogonal() * side * 4.0]))
					stem_cols.append(Color(stem, 0.9 * alpha))
					stem_cols.append(Color(stem.darkened(0.3), 0.9 * alpha))
				# Un éclat de tige cassée au milieu du couloir, de loin en loin.
				if r.randf() < 0.35:
					var q := p + nrm * r.randf_range(-5.0, 5.0)
					var d2 := Vector2.from_angle(r.randf() * TAU)
					stem_pts.append_array(PackedVector2Array([q - d2 * 3.5, q + d2 * 3.5]))
					stem_cols.append(Color(stem.darkened(0.2), 0.8 * alpha))
		if band_pts.is_empty():
			return
		# Un seul lot de triangles (sommets colorés) pour tout : bandes, puis encre, puis tiges.
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		_quads(pts, cols, idx, band_pts, band_cols, 30.0)
		_quads(pts, cols, idx, ink_pts, ink_cols, 3.6)
		_quads(pts, cols, idx, stem_pts, stem_cols, 2.0)
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)

	## Chaque paire de points devient un trait épais (deux triangles) de la couleur du trait.
	static func _quads(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, lines: PackedVector2Array, lc: PackedColorArray, w: float) -> void:
		for i in lc.size():
			var a: Vector2 = lines[i * 2]
			var b: Vector2 = lines[i * 2 + 1]
			var n := (b - a).orthogonal().normalized() * w * 0.5 if a.distance_squared_to(b) > 0.01 else Vector2(0, w * 0.5)
			var base := pts.size()
			pts.append_array(PackedVector2Array([a + n, b + n, b - n, a - n]))
			for k in 4:
				cols.append(lc[i])
			idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))


## Une épée brisée plantée de biais, une ronce qui l'enlace, la pointe tombée à côté.
class Arme extends Node2D:
	var ground
	var alive := false
	var _clock := 0.0

	func _ready() -> void:
		alive = _alive_now()

	func _alive_now() -> bool:
		return ground != null and ground.life_at(position) > 0.45

	func _process(delta: float) -> void:
		_clock += delta
		if _clock < 1.0:
			return
		_clock = 0.0
		var now := _alive_now()
		if now != alive:
			alive = now
			queue_redraw()

	func _draw() -> void:
		var ink := Art.c("contour")
		var steel := Art.c("papier").lerp(Color("8c8f94"), 0.75)
		var rust := Art.ec("racine", "sombre").lerp(Color("8a4f2a"), 0.5)
		var stem := Art.c("decor").lerp(Art.ec("racine", "sombre"), 0.45)
		if alive:
			stem = stem.lerp(Art.c("decor_vivant"), 0.55)
		var thorn := Art.ec("epine", "sombre")
		# Ombre au sol, et la pointe cassée couchée dans l'herbe.
		draw_set_transform(Vector2(4, 2), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 22.0, Color(ink, 0.3))
		draw_set_transform(Vector2.ZERO)
		var tip := PackedVector2Array([Vector2(16, 6), Vector2(38, 2), Vector2(44, 4), Vector2(38, 7), Vector2(17, 10)])
		draw_colored_polygon(tip, steel.darkened(0.15))
		draw_polyline(tip + PackedVector2Array([tip[0]]), ink, 1.4)
		# La lame plantée de biais : le tronçon resté, cassé net en dents.
		var lean := Transform2D(-0.22, Vector2.ZERO)
		var blade := PackedVector2Array([Vector2(-5, 2), Vector2(5, 2), Vector2(5, -30), Vector2(2, -27), Vector2(0, -33), Vector2(-3, -28), Vector2(-5, -31)])
		blade = lean * blade
		draw_colored_polygon(blade, steel)
		draw_polyline(blade + PackedVector2Array([blade[0]]), ink, 1.6)
		draw_line(lean * Vector2(0, 0), lean * Vector2(0, -26), Color(ink, 0.35), 1.0)
		# Garde et poignée (la poignée est en haut : l'arme a été plantée pointe en bas).
		var guard := PackedVector2Array([Vector2(-14, -33), Vector2(14, -33), Vector2(15, -37), Vector2(-15, -37)])
		guard = lean * guard
		draw_colored_polygon(guard, rust)
		draw_polyline(guard + PackedVector2Array([guard[0]]), ink, 1.4)
		var grip := lean * PackedVector2Array([Vector2(-3, -37), Vector2(3, -37), Vector2(3, -52), Vector2(-3, -52)])
		draw_colored_polygon(grip, rust.darkened(0.3))
		draw_circle(lean * Vector2(0, -55), 4.5, rust)
		draw_arc(lean * Vector2(0, -55), 4.5, 0.0, TAU, 14, ink, 1.2)
		# La ronce : sort du sol, s'enroule trois fois autour de la lame et de la garde.
		var coil := PackedVector2Array()
		for i in 37:
			var f := i / 36.0
			var y := 4.0 - f * 52.0
			var x := sin(f * TAU * 3.0) * (9.0 + 3.0 * sin(f * 5.0))
			coil.append(lean * Vector2(x - 10.0 * (1.0 - f) * (1.0 - f), y))
		draw_polyline(coil, ink, 4.0)
		for i in coil.size() - 1:
			# Le brin passe derrière la lame quand il redescend de l'autre côté.
			var front := cos(i / 36.0 * TAU * 3.0) > 0.0
			draw_line(coil[i], coil[i + 1], stem if front else stem.darkened(0.35), 2.4)
		for i in range(3, coil.size() - 1, 5):
			var d := (coil[i + 1] - coil[i]).normalized()
			var nn := d.orthogonal()
			draw_colored_polygon(PackedVector2Array([coil[i] + d * 1.5, coil[i] + nn * 5.0, coil[i] - d * 1.5]), thorn)
		# Deux feuilles ; sur la terre ravivée, une églantine ouverte sur la garde.
		var lc := Art.c("decor_vivant") if alive else stem.darkened(0.1)
		for q in [[coil[12], -0.6], [coil[27], 2.4]]:
			var p: Vector2 = q[0]
			var a: float = q[1]
			draw_colored_polygon(PackedVector2Array([p, p + Vector2.from_angle(a - 0.4) * 9.0, p + Vector2.from_angle(a) * 13.0, p + Vector2.from_angle(a + 0.4) * 9.0]), lc)
		if alive:
			var fc: Vector2 = lean * Vector2(11, -40)
			for i in 5:
				draw_circle(fc + Vector2.from_angle(TAU * i / 5.0 - PI / 2.0) * 3.6, 3.2, Color("f4a3b4"))
			draw_circle(fc, 1.8, Art.c("or"))
