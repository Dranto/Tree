## Le Rhizome, vraie forme de la Mère-Ronce, gardien de l'étage II « Les galeries » : un corps de ronce sans fin qui perce la terre ; il ressort toujours par un autre trou que celui où il est entré.
##
## Le combat traverse trois chambres (phases 1-2 dans la sienne, 3 et 4 dans les deux suivantes de
## l'anneau), puis le puits central où son cœur est à découvert (phase 5). Seuils : 80, 60, 40, 20 %.
## Chaque coup en trois temps sur la grille de la musique (forme_galeries.gd) :
##   - percee : la règle du combat. Des trous s'ouvrent dans le sol de la chambre ; celui où la tête
##              vient de plonger est marqué d'un anneau sombre : elle n'en ressortira pas. Le trou de
##              sortie gonfle (1), se fend, la ligne de la morsure se dessine vers le joueur (2), la
##              tête jaillit et mord (3) ; elle reste dehors deux temps (on peut la frapper), puis plonge
##              dans le trou le plus proche, qui devient le trou d'entrée. Chaque traversée laisse une
##              arche de corps entre le trou d'entrée et celui de sortie : les arches ferment des passages
##              (on ne les traverse pas) jusqu'à ce que le corps glisse plus loin ;
##   - tetes  : des têtes percent le mur de racines de l'arène et mordent vers le centre ;
##   - fouet  : une arche se dresse et s'abat de tout son long ;
##   - etreinte (dès la phase 2) : l'étreinte exaltée de la Mère-Ronce : le corps s'enroule autour du
##              joueur, une brèche à l'opposé de la tête.
## Il ferme aussi les galeries (Murs.hold) : dans chaque chambre, les portes de ses couloirs restent
## fermées, sauf celle vers la chambre suivante, qui s'ouvre quand il y part.
## Phase 5 : le cœur du rhizome, à découvert au centre du puits, toujours frappable (plus de dégâts) ;
## deux têtes à la fois, toutes les attaques.
## Batterie : grosses caisses = épines autour des trous ouverts (annoncées deux temps avant) ; caisses
## claires = volée d'épines depuis la tête ou le cœur ; charlestons = aiguilles depuis les arches ;
## caisses douces (phase 4+) = racines qui percent sous le joueur.
## Dessin : creature_art/descente/_rhizome.gd (planche D) ; le corps (arches) est cuit (live_bake.gd).
extends FormeGaleries

const Art_ = preload("res://scripts/creature_art/descente/_rhizome.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const LiveBake = preload("res://scripts/boss_art/live_bake.gd")

const BASE_HP := 900.0
const HP_PER_LEVEL := 260.0
## Échelle du dessin de la planche (unités de la planche → px).
const S := 2.0

const SCORE := {
	1: [[[1, "percee"], [7, "percee"], [12, "tetes"]], [[1, "percee"], [7, "fouet"], [11, "percee"]]],
	2: [[[1, "percee"], [7, "etreinte"], [13, "percee"]], [[1, "tetes"], [6, "percee"], [12, "fouet"]]],
	3: [[[1, "percee"], [6, "tetes"], [11, "percee"]], [[1, "etreinte"], [7, "percee"], [12, "fouet"]], [[1, "percee"], [5, "percee"], [11, "tetes"]]],
	4: [[[1, "percee"], [5, "percee"], [10, "etreinte"]], [[1, "tetes"], [6, "percee"], [10, "fouet"], [14, "percee"]], [[1, "percee"], [6, "tetes"], [11, "percee"]]],
	5: [[[1, "percee"], [6, "etreinte"], [11, "percee"]], [[1, "tetes"], [5, "percee"], [10, "fouet"], [14, "percee"]]],
}
const GESTE := {"percee": [2.0, 1.0, 2.0], "tetes": [2.0, 1.0, 1.0], "fouet": [2.0, 1.0, 1.0], "etreinte": [2.0, 1.0, 2.0]}
const DRUMS := {
	1: {"kick": [0, 8], "caisse": [12]},
	2: {"kick": [0, 8], "caisse": [4, 12], "charleston": [6, 14]},
	3: {"kick": [0, 8], "caisse": [4, 12], "charleston": [2, 6, 10, 14]},
	4: {"kick": [0, 8], "caisse": [4, 12], "charleston": [2, 6, 10, 14], "douce": [3, 11]},
	5: {"kick": [0, 4, 8, 12], "caisse": [4, 10, 12], "charleston": [0, 2, 4, 6, 8, 10, 12, 14], "douce": [3, 7, 11, 15]},
}
const PERCEE := {"trou": 74.0, "eruption": 18.0, "longueur": 380.0, "largeur": 74.0, "morsure": 24.0}
const TETES := {"longueur": 430.0, "largeur": 62.0, "damage": 20.0, "count": {1: 2, 2: 2, 3: 3, 4: 4, 5: 5}}
const FOUET := {"largeur": 96.0, "damage": 22.0}
const ETREINTE := {"interieur": 70.0, "rayon": 150.0, "breche": 1.2, "damage": 22.0}
## Arches : épaisseur au sol (le joueur ne passe pas), au plus tant d'arches selon la phase.
const ARCHE := {"demi": 26.0, "max": {1: 2, 2: 3, 3: 3, 4: 4, 5: 4}}
const DRUM_DAMAGE := {"epines": 7.0, "volee": 9.0, "aiguille": 4.0, "racine": 8.0}
const HEART_MULT := 1.3
const TROUS := 8

## Trous de la chambre en cours (positions), trou d'entrée (où la tête a plongé), trou de sortie.
var holes: Array = []
var entry := -1
var exit_hole := -1
## Tête : dehors ou sous terre, position et direction du museau.
var head_out := false
var head_pos := Vector2.ZERO
var head_dir := Vector2.RIGHT
## Arches du corps : {a, b (positions), born (temps)}.
var arches: Array = []
## Têtes qui percent le mur : {from, to, at (temps de la frappe), until}.
var wall_heads: Array = []
## Chambres traversées (ids) et chambre en cours.
var rooms_path: Array = []
var room_i := 0
var heart := false
var _body: Node2D
var _bake
var _body_key := ""


func _setup() -> void:
	body_radius = 46.0
	cover = Vector2(1.6, 2.2)
	intro_time = 2.0
	death_time = 2.4
	base_hp = BASE_HP
	hp_per_level = HP_PER_LEVEL
	contact_damage = 12.0
	phase_limits = [0.8, 0.6, 0.4, 0.2]
	color = D.c(2, "ronce")
	_rng.seed = 4177


func _ready() -> void:
	super._ready()
	_plan_rooms()
	_make_holes()
	head_pos = arena.center
	anchor = arena.center
	_body = Node2D.new()
	_body.name = "CorpsDuRhizome"  # i18n: non
	_body.draw.connect(_draw_arches)
	arena.props.add_child(_body)
	if LiveBake.available():
		var r: float = arena.max_radius + 60.0
		_bake = LiveBake.new(_body, Rect2(-r, -r - 60.0, 2.0 * r, 2.0 * r + 60.0), func(ci): _paint_arches(ci, Vector2.ZERO))
		_bake.rate = 12.0
	_close_galleries()


func _exit_tree() -> void:
	var murs = get_node_or_null("/root/Murs")
	if murs != null and murs.has_method("release_all"):
		murs.release_all()
	super._exit_tree()


## Les trois chambres du combat : la sienne, puis les deux suivantes de l'anneau (sens des angles).
func _plan_rooms() -> void:
	var map = main.etage_map
	var home: Dictionary = map.room(str(arena.room_id))
	rooms_path = [str(arena.room_id)]
	if home.is_empty():
		return
	var ring: Array = map.rooms.filter(func(r): return r["kind"] == "chambre")
	ring.sort_custom(func(x, y): return (x["pos"] - map.ORIGIN).angle() < (y["pos"] - map.ORIGIN).angle())
	var i := ring.find(home)
	for k in [1, 2]:
		if i >= 0 and ring.size() > k:
			rooms_path.append(str(ring[(i + k) % ring.size()]["id"]))


func _make_holes() -> void:
	holes.clear()
	var c: Vector2 = arena.center
	var r: float = arena.radius
	var off := _rng.randf() * TAU
	for i in TROUS:
		var a := off + TAU * i / TROUS + _rng.randf_range(-0.15, 0.15)
		var d := r * (0.42 if i % 2 == 0 else 0.7)
		holes.append(c + Vector2.from_angle(a) * d)
	entry = -1
	exit_hole = -1
	arches.clear()


## Ferme les portes des galeries de la chambre en cours, sauf celle vers la chambre suivante.
func _close_galleries() -> void:
	var murs = get_node_or_null("/root/Murs")
	if murs == null or not murs.has_method("passages") or not murs.active():
		return
	murs.release_all()
	var here: String = rooms_path[mini(room_i, rooms_path.size() - 1)] if not heart else "puits"
	var next: String = rooms_path[room_i + 1] if room_i + 1 < rooms_path.size() and not heart else ""
	for pa in murs.passages(here):
		murs.hold(int(pa["index"]), str(pa["vers"]) != next, 6)


func hidden() -> bool:
	return not heart and not head_out


func take_damage(amount: float, crit: bool, dot := false) -> void:
	if heart and not dot:
		amount *= HEART_MULT
	super.take_damage(amount, crit, dot)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead:
		return
	if heart:
		anchor = arena.center
	elif head_out:
		anchor = head_pos
	position = anchor
	_block_player()
	var now := beats_now()
	wall_heads = wall_heads.filter(func(w): return now < float(w["until"]))


## Les arches du corps ferment le passage : le héros est repoussé hors de leur empreinte au sol.
func _block_player() -> void:
	var p = main.player
	for ar in arches:
		var a: Vector2 = ar["a"]
		var b: Vector2 = ar["b"]
		var q := Geometry2D.get_closest_point_to_segment(p.position, a, b)
		var d: float = p.position.distance_to(q)
		var lim: float = ARCHE["demi"] + p.radius
		if d < lim:
			var out: Vector2 = (p.position - q) / d if d > 0.5 else (b - a).normalized().orthogonal()
			p.position = q + out * lim


func _fight_step(delta: float) -> void:
	if arena.get("travelling") == true:
		return
	super._fight_step(delta)


# --- Choix des trous ---

## Trou de sortie : jamais celui d'entrée (la règle), plutôt près du joueur.
func _pick_exit(avoid: Array) -> int:
	var p: Vector2 = main.player.position
	var best := -1
	var best_d := INF
	for i in holes.size():
		if i == entry or i in avoid:
			continue
		var d: float = (holes[i] as Vector2).distance_to(p) + _rng.randf_range(0.0, 120.0)
		if d < best_d:
			best_d = d
			best = i
	return best


func _nearest_hole(at: Vector2, avoid: int) -> int:
	var best := -1
	var best_d := INF
	for i in holes.size():
		if i == avoid:
			continue
		var d: float = (holes[i] as Vector2).distance_to(at)
		if d < best_d:
			best_d = d
			best = i
	return best


# --- Attaques ---

func _announce(kind: String) -> void:
	var p: Vector2 = main.player.position
	var g := _geste(kind)
	var lead := float(g[0]) + float(g[1])
	match kind:
		"percee":
			var n := 2 if phase >= 5 else 1
			ad["exits"] = []
			for k in n:
				var i := _pick_exit(ad["exits"])
				if i < 0:
					continue
				ad["exits"].append(i)
				hazard({"type": "cercle", "centre": holes[i], "rayon": PERCEE["trou"]}, strike_at, lead, PERCEE["eruption"], 0.3)
			exit_hole = ad["exits"][0] if not ad["exits"].is_empty() else -1
		"tetes":
			var n: int = TETES["count"].get(phase, 2)
			var base: float = (p - arena.center).angle() + PI
			for k in n:
				var a: float = base + (k - (n - 1) * 0.5) * (TAU / maxf(n, 3.0)) * 0.8
				var from: Vector2 = arena.center + Vector2.from_angle(a) * (arena.radius - 10.0)
				var dir := (p - from).normalized()
				var to: Vector2 = _inside(from + dir * TETES["longueur"], 30.0)
				hazard({"type": "ligne", "de": from, "a": to, "largeur": TETES["largeur"]}, strike_at, lead, TETES["damage"], 0.4)
				wall_heads.append({"from": from, "to": to, "at": strike_at, "until": strike_at + 1.5, "crack": beats_now()})
		"fouet":
			var ar = _arch_near(p)
			if ar == null:
				# Pas d'arche encore : le corps se lève entre deux trous, sous le joueur.
				var i := _nearest_hole(p, -1)
				var j := _nearest_hole(p, i)
				ar = _add_arch(holes[i], holes[j])
			ad["arch"] = ar
			hazard({"type": "ligne", "de": ar["a"], "a": ar["b"], "largeur": FOUET["largeur"]}, strike_at, lead, FOUET["damage"], 0.4)
		"etreinte":
			var gap_dir: float = (p - (head_pos if head_out else arena.center)).angle()
			var h := hazard({"type": "anneau", "centre": p, "interieur": ETREINTE["interieur"], "rayon": ETREINTE["rayon"],
				"debut": gap_dir + ETREINTE["breche"] * 0.5, "fin": gap_dir + TAU - ETREINTE["breche"] * 0.5}, strike_at, lead, ETREINTE["damage"], 0.6)
			ad["h"] = h
			exalted_attacks += 1


func _gesture(kind: String) -> void:
	var p: Vector2 = main.player.position
	match kind:
		"percee":
			# La ligne de la morsure se fige vers le joueur.
			ad["lines"] = []
			for i in ad.get("exits", []):
				var from: Vector2 = holes[i]
				var dir := (p - from).normalized() if p.distance_to(from) > 8.0 else Vector2.DOWN
				ad["lines"].append([from, dir])
				hazard({"type": "ligne", "de": from, "a": _inside(from + dir * PERCEE["longueur"], 30.0), "largeur": PERCEE["largeur"]}, strike_at, 1.0, PERCEE["morsure"], 0.4)
		"etreinte":
			pass


func _strike(kind: String) -> void:
	match kind:
		"percee":
			var lines: Array = ad.get("lines", [])
			if lines.is_empty():
				return
			var first: Array = lines[0]
			var b: Vector2 = first[0]
			if entry >= 0:
				_add_arch(holes[entry], b)
			head_out = true
			head_dir = first[1]
			head_pos = _inside(b + head_dir * PERCEE["longueur"] * 0.45, 40.0)
			for l in lines:
				main.fx.ring(l[0], 20.0, PERCEE["trou"] * 1.4, 0.45, Color(D.c(2, "argile"), 0.9), 6.0)
			main.fx.shake(0.3)
		"tetes":
			main.fx.shake(0.35)
		"fouet":
			var ar: Dictionary = ad["arch"]
			main.fx.ring((ar["a"] + ar["b"]) * 0.5, 20.0, 120.0, 0.4, Color(D.c(2, "ronce"), 0.8), 6.0)
			main.fx.shake(0.4)
		"etreinte":
			var f: Dictionary = ad["h"]["forme"]
			main.fx.ring(f["centre"], f["interieur"], f["rayon"], 0.4, Color(D.c(2, "ronce"), 0.9), 7.0)


func _attack_tick(kind: String, _delta: float, _now: float) -> void:
	if kind == "etreinte" and stage == "annonce" and ad.has("h"):
		# L'étreinte suit le joueur jusqu'au geste.
		var f: Dictionary = ad["h"]["forme"]
		var p: Vector2 = main.player.position
		f["centre"] = p
		var gap_dir: float = (p - (head_pos if head_out else arena.center)).angle()
		f["debut"] = gap_dir + ETREINTE["breche"] * 0.5
		f["fin"] = gap_dir + TAU - ETREINTE["breche"] * 0.5


func _attack_end(kind: String) -> void:
	if kind == "percee" and head_out:
		# Elle plonge dans le trou le plus proche de sa tête, qui devient le trou d'entrée.
		var dive := _nearest_hole(head_pos, exit_hole)
		entry = dive
		head_out = false
		head_pos = holes[dive]
		main.fx.ring(holes[dive], 10.0, 70.0, 0.35, Color(D.c(2, "tache"), 0.9), 5.0)


func _add_arch(a: Vector2, b: Vector2) -> Dictionary:
	if a.distance_to(b) < 40.0:
		b = a + (b - a).normalized() * 40.0 if b != a else a + Vector2(60, 0)
	var ar := {"a": a, "b": b, "born": beats_now()}
	arches.append(ar)
	var most: int = ARCHE["max"].get(phase, 3)
	while arches.size() > most:
		arches.pop_front()
	return ar


func _arch_near(p: Vector2):
	var best = null
	var best_d := INF
	for ar in arches:
		var d := Geometry2D.get_closest_point_to_segment(p, ar["a"], ar["b"]).distance_to(p)
		if d < best_d:
			best_d = d
			best = ar
	return best


func _inside(p: Vector2, margin: float) -> Vector2:
	var to: Vector2 = p - arena.center
	return arena.center + to.limit_length(arena.radius - margin)


# --- Phases : trois chambres, puis le cœur ---

func _on_phase(n: int) -> void:
	head_out = false
	var map = main.etage_map
	var to := ""
	if n == 3 or n == 4:
		room_i = n - 2
		if room_i < rooms_path.size():
			to = rooms_path[room_i]
	elif n == 5:
		heart = true
		to = "puits"
	if to == "":
		return
	var rm: Dictionary = map.room(to)
	if rm.is_empty():
		return
	_open_way(to)
	arena.travel(rm["pos"], float(rm["r"]) - 30.0)
	_make_holes()
	head_pos = arena.center
	anchor = arena.center


## Le passage vers la chambre suivante s'ouvre (et reste ouvert) pendant le trajet.
func _open_way(to: String) -> void:
	var murs = get_node_or_null("/root/Murs")
	if murs == null or not murs.has_method("passages") or not murs.active():
		return
	murs.release_all()
	var here: String = rooms_path[maxi(0, room_i - 1)] if to != "puits" else rooms_path[rooms_path.size() - 1]
	for pa in murs.passages(here):
		if str(pa["vers"]) == to:
			murs.hold(int(pa["index"]), false, 4)


func _process(delta: float) -> void:
	super._process(delta)
	# Une fois arrivé, il referme les autres galeries de la nouvelle chambre.
	if arena != null and arena.get("travelling") == false and _body_key == "travel":
		_body_key = ""
		_close_galleries()
	elif arena != null and arena.get("travelling") == true:
		_body_key = "travel"


# --- Batterie ---

func _drum(src: String, beat: float) -> void:
	var p: Vector2 = main.player.position
	var src_pos: Vector2 = arena.center if heart else (head_pos if head_out else Vector2.INF)
	match src:
		"kick":
			# Épines autour des trous ouverts (le trou d'entrée et la sortie), deux temps plus tard.
			for i in [entry, exit_hole]:
				if i >= 0 and i < holes.size():
					hazard({"type": "cercle", "centre": holes[i], "rayon": 86.0}, beat + 2.0, 2.0, DRUM_DAMAGE["epines"], 0.2)
		"caisse":
			if src_pos == Vector2.INF:
				return
			var n := 3 if phase < 4 else 5
			var base := (p - src_pos).angle()
			for k in n:
				var a := base + (k - (n - 1) * 0.5) * 0.24
				shoot(src_pos + Vector2.from_angle(a) * 40.0, Vector2.from_angle(a) * 360.0, "epine", DRUM_DAMAGE["volee"], 8.0, 2.0)
		"charleston":
			if arches.is_empty():
				return
			var ar: Dictionary = arches[_rng.randi() % arches.size()]
			var from: Vector2 = (ar["a"] + ar["b"]) * 0.5
			shoot(from, (p - from).normalized() * 300.0, "epine", DRUM_DAMAGE["aiguille"], 5.0, 1.6)
		"douce":
			var at := p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(30.0, 120.0)
			hazard({"type": "cercle", "centre": _inside(at, 30.0), "rayon": 40.0}, beat + 2.0, 2.0, DRUM_DAMAGE["racine"], 0.2)


func _clear_attacks() -> void:
	super._clear_attacks()
	wall_heads.clear()


func bot_ring(arena_radius: float) -> float:
	return minf(260.0, arena_radius - 70.0)


## Robot : la tête qui va jaillir de la percée (au 45 % de la ligne de morsure, au temps de la frappe)
## blesse au contact : son point de sortie compte comme une zone annoncée.
func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best: float = super.danger_time(pos, margin)
	if attack == "percee" and not head_out and not (ad.get("lines", []) as Array).is_empty():
		var l: Array = ad["lines"][0]
		var at: Vector2 = _inside(l[0] + l[1] * PERCEE["longueur"] * 0.45, 40.0)
		if pos.distance_to(at) < radius + margin + 20.0:
			best = minf(best, maxf(0.0, (strike_at - beats_now()) * beat_len()))
	return best


## Robot (etage_arene.gd › bot_input) : le trajet de « a » à « b » bute sur une arche du corps.
func bot_blocked(a: Vector2, b: Vector2, r: float) -> bool:
	for ar in arches:
		var lim: float = ARCHE["demi"] + r + 4.0
		if Geometry2D.segment_intersects_segment(a, b, ar["a"], ar["b"]) != null:
			return true
		if Geometry2D.get_closest_point_to_segment(b, ar["a"], ar["b"]).distance_to(b) < lim:
			return true
	return false


# --- Dessin ---

func redraw() -> void:
	super.redraw()
	if is_instance_valid(_body):
		_body.queue_redraw()


func _flesh() -> Dictionary:
	return Art_.flesh(rage)


func _thorn() -> Color:
	return D.c(2, "cendre").lerp(Art.bc("ronce", "detail"), 0.4)


## Repère monde → planche : origine en « o », unités de la planche (S px).
func _xf(o: Vector2) -> Transform2D:
	return Transform2D(0.0, Vector2(S, S), 0.0, o)


## Trous et arches, dans le repère de « ci » décalé de « off » (le centre de l'arène est l'origine du
## nœud du corps).
func _paint_arches(ci: CanvasItem, _off: Vector2) -> void:
	var c: Vector2 = arena.center
	var xf := _xf(Vector2.ZERO)
	for i in holes.size():
		D.hole(ci, xf, ((holes[i] as Vector2) - c) / S, 12.0, 6.5)
	for ar in arches:
		var a: Vector2 = (ar["a"] - c) / S
		var b: Vector2 = (ar["b"] - c) / S
		Art_._arch(ci, xf, a, b, -26.0, 11.0, 9.0, _flesh(), _thorn(), loop_clock, rage)


func _draw_arches() -> void:
	if not is_instance_valid(_body) or dead and dying > death_time * 0.7:
		return
	_body.position = arena.center
	var key := "%d|%d|%d|%s" % [holes.size(), arches.size(), int(rage * 4.0), str(holes[0] if not holes.is_empty() else Vector2.ZERO)]
	if _bake != null:
		_bake.update(key, loop_clock)
		if _bake.ready:
			_bake.draw(_body)
			_draw_hole_marks()
			return
	_paint_arches(_body, Vector2.ZERO)
	_draw_hole_marks()


## Marques de lecture : le trou d'entrée cerclé d'un anneau sombre (il n'en ressortira pas), le trou
## de sortie qui gonfle (fissures de braise).
func _draw_hole_marks() -> void:
	var c: Vector2 = arena.center
	if entry >= 0 and entry < holes.size():
		var q: Vector2 = holes[entry] - c
		_body.draw_arc(q, 44.0, 0.0, TAU, 28, Color(Art.c("contour"), 0.85), 4.0, true)
		_body.draw_line(q + Vector2(-20, -20), q + Vector2(20, 20), Color(Art.c("contour"), 0.6), 3.0, true)
		_body.draw_line(q + Vector2(-20, 20), q + Vector2(20, -20), Color(Art.c("contour"), 0.6), 3.0, true)
	if attack == "percee" and stage != "suite":
		for i in ad.get("exits", []):
			var q: Vector2 = holes[i] - c
			var k := clampf(1.0 - (strike_at - beats_now()) / 3.0, 0.0, 1.0)
			for j in 6:
				var a := TAU * j / 6.0 + 0.3
				_body.draw_line(q + Vector2.from_angle(a) * 18.0, q + Vector2.from_angle(a) * (18.0 + 40.0 * k), Color(Art.bc("braise"), 0.5 + 0.5 * k), 3.0, true)


func _draw() -> void:
	if heart:
		_draw_heart()
	if head_out and not heart:
		_draw_head(Vector2.ZERO, head_dir, 1.0)
	elif heart and head_out:
		_draw_head(head_pos - anchor, head_dir, 1.0)
	# Têtes qui percent le mur (repère du boss).
	var now := beats_now()
	for w in wall_heads:
		var at: float = w["at"]
		if now < at:
			continue
		var k := clampf((now - at) / 0.4, 0.0, 1.0)
		var from: Vector2 = w["from"] - position
		var to: Vector2 = w["to"] - position
		var tip := from.lerp(to, 0.8 * Anim.ease_out(k))
		var mid := from.lerp(tip, 0.5) + (tip - from).orthogonal().normalized() * 20.0
		Art_._neck(self, _xf(Vector2.ZERO), [from / S, mid / S, tip / S], 10.0, _flesh(), _thorn())
		Art_._head(self, _xf(Vector2.ZERO), tip / S, (to - from).angle(), 1.0, 1.0, loop_clock, rage)


func _draw_head(at: Vector2, dir: Vector2, s: float) -> void:
	var xf := _xf(Vector2.ZERO)
	var hole_at: Vector2 = (holes[exit_hole] - position) if exit_hole >= 0 and exit_hole < holes.size() else at - dir * 120.0
	var mid := hole_at.lerp(at, 0.5) + Vector2(0, -40.0)
	Art_._neck(self, xf, [hole_at / S, mid / S, at / S], 13.0, _flesh(), _thorn())
	Art_._head(self, xf, at / S, dir.angle(), 0.6 + 0.4 * (1.0 if stage == "frappe" or stage == "suite" else 0.0), 1.25 * s, loop_clock, rage)


## Le cœur du rhizome : une galle énorme de ronces nouées, qui bat sur les temps, braise dans les fentes.
func _draw_heart() -> void:
	var xf := _xf(Vector2.ZERO)
	var beat := pow(1.0 - fposmod(beats_now(), 1.0), 3.0)
	var r := 30.0 + 2.5 * beat
	var fp := _flesh()
	Ink.halo(self, Vector2(0, -r * S * 0.6), r * S * 1.4, Art.bc("braise"), 0.4 + 0.3 * beat)
	Ink.part(self, xf, Ink.lumpy(Vector2(0, -r * 0.6), r, r * 0.9, 34, 0.18, 11.0), fp, 2.6)
	for k in 9:
		var a := TAU * k / 9.0 + 0.2
		var p := Vector2(0, -r * 0.6) + Vector2.from_angle(a) * r * 0.85
		Ink.part(self, xf, Ink.thorn(p, a, 12.0, 6.0, 0.2), {"clair": _thorn().lightened(0.2), "ombre": _thorn().darkened(0.4)}, 1.2, 0.8, 0.0)
	for k in 5:
		var a := TAU * k / 5.0
		var p0 := Vector2(0, -r * 0.6) + Vector2.from_angle(a) * r * 0.2
		D.crack(self, xf, PackedVector2Array([p0, p0 + Vector2.from_angle(a + 0.2) * r * 0.6]), 1.8, 0.6 + 0.4 * beat)
	# Les racines du corps partent du cœur vers les trous.
	for h in holes:
		var q: Vector2 = ((h as Vector2) - position) / S
		D.coil(self, xf, PackedVector2Array([Vector2(0, -r * 0.3), Vector2(0, -r * 0.3).lerp(q, 0.5) + Vector2(0, -8), q]), 7.0, 5.0, fp, _thorn())


## Signe brûlé de la Mère-Ronce (descente_traces.gd) : sur la galle du cœur quand il affleure, sinon sur
## la tête sortie, ou sur la dernière tête qui perce le mur ; caché quand tout est sous terre.
func brand_point() -> Vector2:
	if heart:
		return Vector2(0, -30.0 * S * 0.6)
	if head_out:
		return Vector2(0, -6)
	var now := beats_now()
	var at := Vector2.INF
	for w in wall_heads:
		if now < float(w["at"]):
			continue
		var k := clampf((now - float(w["at"])) / 0.4, 0.0, 1.0)
		var from: Vector2 = w["from"] - position
		at = from.lerp(w["to"] - position, 0.8 * Anim.ease_out(k)) + Vector2(0, -8)
	return at


func draw_marks(c: CanvasItem) -> void:
	draw_hazards(c)


func draw_overlay(c: CanvasItem) -> void:
	draw_shots(c)


static func draw_sleeper(a: Node2D) -> void:
	# Une arche du corps qui dort, à demi enfouie, et deux trous.
	var xf := Transform2D(0.0, Vector2(S, S), 0.0, a.center)
	D.hole(a, xf, Vector2(-60, 10), 17.0, 9.0)
	D.hole(a, xf, Vector2(60, 16), 17.0, 9.0)
	Art_._arch(a, xf, Vector2(-60, 10), Vector2(60, 16), -30.0, 11.0, 9.0, Art_.flesh(0.0), D.c(2, "cendre"), a.t, 0.0)


static func draw_victory(a: Node2D) -> void:
	# Les trous refermés : des mottes, et une ronce qui fleurit.
	var xf := Transform2D(0.0, Vector2(S, S), 0.0, a.center)
	for k in 5:
		D.rock(a, xf, Vector2(-40 + k * 20.0, 6.0 + 3.0 * sin(k)), 6.0, 4.0, k * 0.7, D.pal(2, "argile"), 1.4)
	a.draw_circle(a.center + Vector2(0, -20), 7.0, Art.bc("ronce", "clair"))
