## Loi des galeries (étage II, data/etages.json › loi "murs", autoload « Murs ») : des racines ferment et rouvrent les couloirs en mesure.
##
## Chaque couloir de la carte (etage_map.gd › corridors) a une porte de racines en son milieu ; chaque
## chambre a une haie de racines qui part du bord vers le centre (jamais jusqu'au bord d'en face). Sur
## une mesure de TEMPS temps de la musique d'étage (horloge Music.clock, un temps = MusicSynth.CHORD_TIME / 4),
## l'état de la mesure suivante est tiré (state_at(m), reproductible) ; ANNONCE temps avant le premier
## temps, les racines qui vont bouger frémissent et le son d'accroche « murs_ferment » part. Au premier
## temps, elles poussent (ou se retirent) en un demi-temps.
##
## Garanties : la carte reste connexe à chaque mesure (puits et six chambres reliés par des couloirs
## ouverts : le landing, la lumière et la faille, qui sont dans le puits, mènent partout) ; une porte
## qui se ferme sur un acteur le pousse du côté le plus proche, sans dégâts (keep_out).
##
## API (pour les Flétris d'étage, les épreuves, les vraies formes) : active(), open(i), blocked(a, b),
## path(from, to), steer(from, to), keep_out(pos, r), warning(i), signal changed(measure) ; pour les
## gardiens : hold(i, fermée, mesures), release_all(), passages(id de salle).
## Hors de l'étage II, tout est ouvert : open() vrai, blocked() faux, path() = [to].
## Réglages : data/etages.json › "2" › murs (temps, annonce, fermes, haies, graine).
extends Node

const MusicSynth = preload("res://scripts/music_synth.gd")
const Galeries = preload("res://scripts/etage_galeries.gd")

## Durée d'un temps (s) : celui de la musique du code (MusicSynth, 80 à la noire).
const BEAT := MusicSynth.CHORD_TIME / 4.0
## Une porte pousse (ou se retire) en GROW temps ; elle tient les acteurs à partir de SOLID de sa pousse.
const GROW := 0.5
const SOLID := 0.35
## Demi-épaisseur d'une porte fermée (px) : plus qu'un pas d'esquive, on ne la traverse pas d'une image.
const HALF := 30.0
## Haie de chambre : part du bord, s'arrête à HEDGE_IN × rayon du centre.
const HEDGE_IN := 0.32

signal changed(measure: int)

## Réglages (data/etages.json › murs).
var temps := 8
var annonce := 2
var fermes := 4
var haies := true
var graine := 1

## Carte (etage_map.gd) dont la loi tient les portes ; null hors de l'étage II.
var map
## Décor de l'étage II et dessin des portes (etage_galeries.gd), enfant de la carte.
var art: Node2D
## Portes : une par couloir {a, b, mid, dir (le long du couloir), across (en travers), w (largeur)}.
var gates: Array = []
## Haies : une par chambre {room (indice dans map.rooms), a (bord), b (bout intérieur)}.
var hedges: Array = []
## Nœuds du graphe : indices de map.rooms ; arêtes : gates[i] relie ends[i] = [ia, ib].
var ends: Array = []

## Temps écoulés depuis le début (monotone, calé sur l'horloge de la musique).
var beats := 0.0
## Mesure en cours, son état, celui de la suivante.
var measure := -1
var closed: Array = []
var next_closed: Array = []
var hedge_up: Array = []
var next_hedge_up: Array = []
## Pousse de chaque porte et de chaque haie (0 ouverte → 1 fermée).
var k_gate: PackedFloat32Array = PackedFloat32Array()
var k_hedge: PackedFloat32Array = PackedFloat32Array()
## Horloge imposée (tests, bancs) : l'horloge de la musique n'est plus suivie.
var manual := false
var _announced := -1


## La loi tient-elle l'étage monté ?
func active() -> bool:
	return map != null and is_instance_valid(map) and map.built > 0 and not gates.is_empty()


## Monte la loi sur la carte de l'étage n (etage_map.gd › build) ; hors de la loi « murs », la retire.
func attach(m, n: int) -> void:
	if str(Etages.value("loi", "", n)) != "murs" or m == null:
		detach()
		return
	map = m
	var cfg: Dictionary = Etages.value("murs", {}, n)
	temps = maxi(2, int(cfg.get("temps", 8)))
	annonce = clampi(int(cfg.get("annonce", 2)), 1, temps - 1)
	fermes = maxi(0, int(cfg.get("fermes", 4)))
	haies = bool(cfg.get("haies", true))
	graine = int(cfg.get("graine", 1))
	_build_shapes()
	measure = -1
	_announced = -1
	_solids_ok = false
	_step_state(true)
	if art != null and is_instance_valid(art):
		art.free_all()
	# Le décor des galeries peint la terre et le sol sous la carte (lumière et faille par-dessus) ; les
	# portes passent au-dessus.
	art = Galeries.new()
	art.name = "Galeries" # i18n: non (nom de nœud)
	art.show_behind_parent = true
	map.ground_cover = true
	map.add_child(art)
	art.setup(map, self)


func detach() -> void:
	_solids_ok = false
	holds.clear()
	if art != null and is_instance_valid(art):
		art.free_all()
	art = null
	if map != null and is_instance_valid(map):
		map.ground_cover = false
	map = null
	gates = []
	hedges = []
	ends = []
	closed = []
	next_closed = []
	hedge_up = []
	next_hedge_up = []
	k_gate = PackedFloat32Array()
	k_hedge = PackedFloat32Array()
	measure = -1


func _build_shapes() -> void:
	gates = []
	ends = []
	hedges = []
	var rooms: Array = map.rooms
	for co in map.corridors:
		var a: Vector2 = co["a"]
		var b: Vector2 = co["b"]
		var ia := _room_at(a)
		var ib := _room_at(b)
		var ra: float = rooms[ia]["r"] if ia >= 0 else 0.0
		var rb: float = rooms[ib]["r"] if ib >= 0 else 0.0
		var dir := (b - a).normalized()
		var length := a.distance_to(b)
		# Milieu de la part du couloir qui n'est dans aucune salle.
		var mid := a + dir * (ra + (length - ra - rb) * 0.5)
		gates.append({"a": a, "b": b, "mid": mid, "dir": dir, "across": dir.orthogonal(), "w": float(co["w"])})
		ends.append([ia, ib])
	if not haies:
		return
	for i in rooms.size():
		var rm: Dictionary = rooms[i]
		if rm["kind"] != "chambre":
			continue
		# Entrées de la chambre (directions des couloirs) : la haie part du bord le plus loin de toutes.
		var dirs: Array = []
		for g in gates:
			if g["a"] == rm["pos"]:
				dirs.append((g["b"] - g["a"]).angle())
			elif g["b"] == rm["pos"]:
				dirs.append((g["a"] - g["b"]).angle())
		var best := 0.0
		var best_gap := -1.0
		for s in 36:
			var ang := TAU * s / 36.0
			var gap := PI
			for d in dirs:
				gap = minf(gap, absf(angle_difference(ang, d)))
			if gap > best_gap:
				best_gap = gap
				best = ang
		var out := Vector2.from_angle(best)
		hedges.append({"room": i, "a": rm["pos"] + out * (rm["r"] + 10.0), "b": rm["pos"] + out * rm["r"] * HEDGE_IN})


func _room_at(p: Vector2) -> int:
	for i in map.rooms.size():
		if map.rooms[i]["pos"].distance_squared_to(p) < 1.0:
			return i
	return -1


# --- États (reproductibles) ---

## État de la mesure m : [portes fermées (bool par couloir), haies levées (bool par chambre)].
## Au plus « fermes » portes, tirées une à une : une porte ne se ferme que si la carte reste connexe.
func state_at(m: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, m, gates.size()])
	var shut: Array = []
	shut.resize(gates.size())
	shut.fill(false)
	var order: Array = range(gates.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x = order[i]
		order[i] = order[j]
		order[j] = x
	var n := 0
	for i in order:
		if n >= fermes:
			break
		shut[i] = true
		if connected(shut):
			n += 1
		else:
			shut[i] = false
	var up: Array = []
	for h in hedges:
		up.append(rng.randf() < 0.5)
	return [shut, up]


## Toutes les salles (puits et chambres) sont-elles reliées par les couloirs ouverts ?
func connected(shut: Array) -> bool:
	var count: int = map.rooms.size() if map != null else 0
	if count <= 1:
		return true
	var seen := {0: true}
	var stack := [0]
	while not stack.is_empty():
		var at: int = stack.pop_back()
		for i in ends.size():
			if shut[i]:
				continue
			var e: Array = ends[i]
			var other := -1
			if e[0] == at:
				other = e[1]
			elif e[1] == at:
				other = e[0]
			if other >= 0 and not seen.has(other):
				seen[other] = true
				stack.append(other)
	return seen.size() >= count


# --- Prises des gardiens (vague 2 : Rhizome, Harfang terré…) ---

## Portes tenues : indice → [fermée (bool), dernière mesure tenue]. Le tirage de chaque mesure passe
## après ; une porte tenue fermée ne l'est que si la carte reste connexe (sinon elle reste ouverte).
var holds := {}


## Tient la porte i fermée (shut) ou ouverte pendant « mesures » mesures, dès maintenant. Faux si la
## fermeture couperait la carte (refusée). mesures <= 0 : relâche la porte.
func hold(i: int, shut: bool, mesures: int) -> bool:
	if not active() or i < 0 or i >= gates.size():
		return false
	if mesures <= 0:
		holds.erase(i)
	else:
		holds[i] = [shut, maxi(measure, 0) + mesures - 1]
	closed = _with_holds(state_at(measure)[0], measure)
	next_closed = _with_holds(state_at(measure + 1)[0], measure + 1)
	_solids_ok = false
	changed.emit(measure)
	return mesures <= 0 or not shut or closed[i]


## Relâche toutes les portes tenues (fin d'un combat).
func release_all() -> void:
	holds.clear()
	if active():
		closed = state_at(measure)[0]
		next_closed = state_at(measure + 1)[0]
		_solids_ok = false
		changed.emit(measure)


func _with_holds(shut: Array, m: int) -> Array:
	if holds.is_empty():
		return shut
	var out := shut.duplicate()
	# Ouvertures d'abord (elles ne coupent rien), puis fermetures si la carte reste reliée.
	for i in holds:
		if m <= int(holds[i][1]) and not bool(holds[i][0]):
			out[i] = false
	for i in holds:
		if m <= int(holds[i][1]) and bool(holds[i][0]) and not out[i]:
			out[i] = true
			if not connected(out):
				out[i] = false
	return out


## Passages d'une salle (id de etage_map.rooms, "puits" compris) : [{index, centre (milieu de la
## porte), a, b (segment en travers du couloir), vers (id de la salle d'en face), ouvert}].
func passages(room_id: String) -> Array:
	var out: Array = []
	if not active():
		return out
	for i in gates.size():
		var e: Array = ends[i]
		var here := -1
		for side in 2:
			if e[side] >= 0 and map.rooms[e[side]]["id"] == room_id:
				here = side
		if here < 0:
			continue
		var g: Dictionary = gates[i]
		var other: int = e[1 - here]
		var half: float = g["w"] * 0.5
		out.append({"index": i, "centre": g["mid"], "a": g["mid"] - g["across"] * half, "b": g["mid"] + g["across"] * half,
			"vers": map.rooms[other]["id"] if other >= 0 else "", "ouvert": open(i)})
	return out


# --- Pas de jeu ---

func _physics_process(delta: float) -> void:
	if not active():
		if map != null and not is_instance_valid(map):
			detach()
		return
	if not manual:
		_follow_clock(delta)
	advance(0.0)
	_grow(delta)


## Avance l'horloge de la loi de dt secondes (tests : manual = true, puis advance(dt)).
func advance(dt: float) -> void:
	if not active():
		return
	beats += dt / BEAT
	_step_state(false)


## Cale les temps sur l'horloge de la musique (Music.clock, boucle de MusicSynth.LOOP s) : avance
## d'autant que la musique, sans jamais revenir en arrière.
func _follow_clock(delta: float) -> void:
	var loop_beats := MusicSynth.LOOP / BEAT
	var music = get_node_or_null("/root/Music")
	if music == null:
		beats += delta / BEAT
		return
	var want := float(music.clock) / BEAT
	var diff := fposmod(want - fposmod(beats, loop_beats), loop_beats)
	if diff < loop_beats * 0.5:
		beats += diff
	# Sinon la musique a été recalée en arrière (une couche relancée) : on attend qu'elle rattrape.


func _step_state(force: bool) -> void:
	var m := floori(beats / temps)
	if m != measure or force:
		var first := measure < 0 or force
		measure = m
		var s := state_at(m)
		closed = _with_holds(s[0], m)
		hedge_up = s[1]
		var nx := state_at(m + 1)
		next_closed = _with_holds(nx[0], m + 1)
		next_hedge_up = nx[1]
		if first:
			k_gate.resize(gates.size())
			k_hedge.resize(hedges.size())
			for i in gates.size():
				k_gate[i] = 1.0 if closed[i] else 0.0
			for i in hedges.size():
				k_hedge[i] = 1.0 if hedge_up[i] else 0.0
		changed.emit(measure)
	# Annonce : ANNONCE temps avant la mesure suivante, une fois.
	if phase() >= temps - annonce and _announced != measure:
		_announced = measure
		_announce()


func _grow(delta: float) -> void:
	_solids_ok = false
	var step := delta / (BEAT * GROW)
	for i in gates.size():
		k_gate[i] = move_toward(k_gate[i], 1.0 if closed[i] else 0.0, step)
	for i in hedges.size():
		k_hedge[i] = move_toward(k_hedge[i], 1.0 if hedge_up[i] else 0.0, step)


## Pousse les portes et haies à leur état (tests : sans attendre le demi-temps).
func settle() -> void:
	_solids_ok = false
	for i in gates.size():
		k_gate[i] = 1.0 if closed[i] else 0.0
	for i in hedges.size():
		k_hedge[i] = 1.0 if hedge_up[i] else 0.0


## Temps dans la mesure (0 → temps).
func phase() -> float:
	return fposmod(beats, float(temps))


func _announce() -> void:
	var main = map.main if map != null else null
	if main == null or main.player == null:
		return
	# Le son part de la porte qui change la plus proche du héros.
	var best := Vector2.INF
	var p: Vector2 = main.player.position
	for i in gates.size():
		if closed[i] != next_closed[i] and (best == Vector2.INF or p.distance_squared_to(gates[i]["mid"]) < p.distance_squared_to(best)):
			best = gates[i]["mid"]
	if best == Vector2.INF:
		return
	# Point d'accroche son : « murs_ferment » (racines qui frémissent avant de pousser).
	Sfx.play("murs_ferment", best)


# --- Lecture ---

## Le couloir i est-il ouvert (passable) ? Hors de la loi, toujours.
func open(i: int) -> bool:
	if not active() or i < 0 or i >= gates.size():
		return true
	return k_gate[i] < SOLID


## Frémissement d'annonce de la porte i (0 → 1 pendant les ANNONCE derniers temps, si elle va changer).
func warning(i: int) -> float:
	if not active() or i < 0 or i >= gates.size() or closed[i] == next_closed[i]:
		return 0.0
	return clampf((phase() - (temps - annonce)) / annonce, 0.0, 1.0)


func hedge_warning(i: int) -> float:
	if not active() or i < 0 or i >= hedges.size() or hedge_up[i] == next_hedge_up[i]:
		return 0.0
	return clampf((phase() - (temps - annonce)) / annonce, 0.0, 1.0)


## Segments solides en ce moment : [{a, b, half}] (porte en travers du couloir, haie le long de son rayon).
func solids() -> Array:
	var f := Engine.get_physics_frames()
	if f == _solids_frame and _solids_ok:
		return _solids
	_solids = _compute_solids()
	_solids_frame = f
	_solids_ok = true
	return _solids


var _solids: Array = []
var _solids_frame := -1
var _solids_ok := false


func _compute_solids() -> Array:
	var out: Array = []
	if not active():
		return out
	for i in gates.size():
		if k_gate[i] >= SOLID:
			out.append(_gate_seg(i))
	for i in hedges.size():
		if k_hedge[i] >= SOLID:
			out.append({"a": hedges[i]["a"], "b": hedges[i]["b"], "half": HALF * 0.8})
	return out


func _gate_seg(i: int) -> Dictionary:
	var g: Dictionary = gates[i]
	var reach: float = g["w"] * 0.5 + 40.0
	return {"a": g["mid"] - g["across"] * reach, "b": g["mid"] + g["across"] * reach, "half": HALF}


## Le trajet droit a → b traverse-t-il une porte fermée ou une haie levée ?
func blocked(a: Vector2, b: Vector2) -> bool:
	for s in solids():
		if _seg_dist(a, b, s["a"], s["b"]) < s["half"]:
			return true
	return false


## Ramène un acteur (rayon r) hors des portes fermées et des haies levées, du côté le plus proche.
func keep_out(pos: Vector2, r := 0.0) -> Vector2:
	if not active():
		return pos
	for s in solids():
		var q := Geometry2D.get_closest_point_to_segment(pos, s["a"], s["b"])
		var lim: float = s["half"] + r
		var d := pos.distance_to(q)
		if d >= lim:
			continue
		var n: Vector2 = (pos - q) / d if d > 0.01 else (s["b"] - s["a"]).normalized().orthogonal()
		pos = q + n * (lim + 0.5)
	return pos


## Chemin ouvert de from à to : points de passage (centres des salles traversées), le dernier = to.
## Ligne droite libre et dans les salles (ou hors de la loi) : [to]. Pas de chemin (to dans un bout de couloir fermé) : vers
## le point atteignable le plus proche.
func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if not active() or (not blocked(from, to) and _walkable(from, to)):
		return PackedVector2Array([to])
	var starts := _nodes_of(from)
	var goals := _nodes_of(to)
	if starts.is_empty() or goals.is_empty():
		return PackedVector2Array([to])
	# Dijkstra sur les salles, par les couloirs ouverts.
	var rooms: Array = map.rooms
	var dist := {}
	var prev := {}
	var todo: Array = []
	for s in starts:
		dist[s] = from.distance_to(rooms[s]["pos"])
		prev[s] = -1
		todo.append(s)
	while not todo.is_empty():
		var best := 0
		for j in todo.size():
			if dist[todo[j]] < dist[todo[best]]:
				best = j
		var at: int = todo.pop_at(best)
		for i in ends.size():
			if not open(i):
				continue
			var e: Array = ends[i]
			var other: int = e[1] if e[0] == at else (e[0] if e[1] == at else -1)
			if other < 0:
				continue
			var nd: float = dist[at] + rooms[at]["pos"].distance_to(rooms[other]["pos"])
			if not dist.has(other) or nd < dist[other]:
				dist[other] = nd
				prev[other] = at
				if not todo.has(other):
					todo.append(other)
	var goal := -1
	var gd := INF
	for g in goals:
		if dist.has(g):
			var d: float = dist[g] + rooms[g]["pos"].distance_to(to)
			if d < gd:
				gd = d
				goal = g
	if goal < 0:
		return PackedVector2Array([to])
	var chain: Array = []
	var at := goal
	while at >= 0:
		chain.push_front(rooms[at]["pos"])
		at = prev[at]
	var pts := PackedVector2Array()
	for c in chain:
		pts.append(c)
	pts.append(to)
	return _smooth(from, pts)


## Premier point vers lequel marcher pour aller de from à to (path, raccourci).
func steer(from: Vector2, to: Vector2) -> Vector2:
	var pts := path(from, to)
	var p := pts[pts.size() - 1]
	for q in pts:
		if q.distance_to(from) > 16.0:
			p = q
			break
	# Haie levée entre le héros et le point : passer par le bout intérieur de la haie.
	for i in hedges.size():
		if k_hedge[i] < SOLID:
			continue
		var h: Dictionary = hedges[i]
		if _seg_dist(from, p, h["a"], h["b"]) < HALF:
			var c: Vector2 = map.rooms[h["room"]]["pos"]
			var tip: Vector2 = h["b"] + (c - h["b"]).normalized() * (HALF + 40.0)
			if tip.distance_to(c) < 1.0:
				tip = c
			return tip
	return p


## Salles d'où l'on peut partir depuis pos : la salle qui le contient, ou les bouts ouverts de son couloir.
func _nodes_of(pos: Vector2) -> Array:
	var out: Array = []
	var rooms: Array = map.rooms
	for i in rooms.size():
		if pos.distance_to(rooms[i]["pos"]) <= rooms[i]["r"] + 4.0:
			out.append(i)
	if not out.is_empty():
		return out
	var best := -1
	var bd := INF
	for i in gates.size():
		var g: Dictionary = gates[i]
		var q := Geometry2D.get_closest_point_to_segment(pos, g["a"], g["b"])
		var d := pos.distance_to(q)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return out
	var e: Array = ends[best]
	if open(best):
		return e.duplicate()
	# Porte fermée : seul le bout du côté de pos.
	var side: float = (pos - gates[best]["mid"]).dot(gates[best]["dir"])
	out.append(e[1] if side > 0.0 else e[0])
	return out


## Raccourcit un chemin : saute un point quand le suivant se voit sans porte ni haie entre deux.
func _smooth(from: Vector2, pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var at := from
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and (blocked(at, pts[j]) or not _walkable(at, pts[j])):
			j -= 1
		out.append(pts[j])
		at = pts[j]
		i = j + 1
	return out


## Le trajet droit reste-t-il dans les salles et couloirs (échantillons tous les 40 px) ?
func _walkable(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 40.0))
	for s in n + 1:
		var p := a.lerp(b, float(s) / n)
		if map._keep_in(p, 0.0).distance_squared_to(p) > 4.0:
			return false
	return true


static func _seg_dist(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	var pts := Geometry2D.get_closest_points_between_segments(a, b, c, d)
	return pts[0].distance_to(pts[1])
