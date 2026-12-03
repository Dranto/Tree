## Le Mycélium, vraie forme de l'Amanite-Mère et gardien de l'étage I « L'humus » (jalon 15) : l'arène est son corps, un réseau de fils dont les chapeaux s'allument sur les temps.
##
## Le cœur fructifère est au centre, sous l'humus : frappé de face, il ne prend qu'une part des coups
## (HEART_ARMOR). Ses fils courent dans toute la chambre jusqu'à des nœuds ; sur les coups de batterie,
## un chapeau pousse sur un nœud (un temps), puis s'allume : sa lumière perce la nuit (Nuit), il est
## frappable (boss_part.gd) et prend les coups en entier. Un chapeau allumé qu'on brise coupe le fil qui
## le relie : le cœur, à découvert, prend tous les coups pendant EXPOSE_BEATS temps. Un chapeau laissé
## allumé finit par crever en nuage de spores.
##
## Cinq phases (80, 60, 40, 20 %), chacune plus serrée (SCORE, sur la boucle de la musique) :
##   - fils    : des fils du réseau se tendent, du cœur vers le joueur (lignes au sol), puis claquent ;
##   - ronds   : ronds de sorcière à brèche (l'attaque exaltée de l'Amanite reprise), un par temps ;
##   - saisie  (dès la phase 2) : des mains de fils sortent de terre sous le joueur (cercles) ;
##   - spores  : tous les chapeaux allumés crèvent ensemble en nuages (cercles), qui restent un temps ;
##   - reseau  (phase 5) : tout le réseau s'allume en ronds concentriques, une bande sur deux, puis
##               l'autre, sur trois temps : rester dans la bande éteinte. Tous les chapeaux s'allument.
## La batterie : chaque coup fait pousser un ou plusieurs chapeaux ; dès la phase 3, une petite vesse
## crève aussi près du joueur un temps plus tard ; la phase 5 bat aussi les contretemps.
## Chaque coup est annoncé (Art.telegraph) et tombe sur son temps : annonce (le cœur se dresse),
## frappe, retombée. Mort : le cœur s'affaisse, les fils s'éteignent un à un.
extends VraieForme

const Art_ = preload("res://scripts/creature_art/descente/_mycelium.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const BodyCache = preload("res://scripts/boss_body_cache.gd")

## Partition (vraie_forme.gd › score_5) : une phrase de 16 temps par phase.
const SCORE := {
	1: {"len": 16, "coups": [[2, "fils"], [6, "ronds"], [10, "fils"], [14, "spores"]], "batterie": [0, 8]},
	2: {"len": 16, "coups": [[2, "saisie"], [6, "ronds"], [10, "fils"], [14, "spores"]], "batterie": [0, 4, 8, 12]},
	3: {"len": 16, "coups": [[1, "fils"], [5, "saisie"], [9, "ronds"], [13, "spores"]], "batterie": [0, 4, 8, 10, 12]},
	4: {"len": 16, "coups": [[1, "ronds"], [5, "fils"], [8, "saisie"], [11, "spores"], [14, "saisie"]], "batterie": [0, 2, 4, 6, 8, 10, 12, 14]},
	5: {"len": 16, "coups": [[1, "reseau"], [6, "ronds"], [11, "saisie"], [14, "fils"]], "batterie": [0, 2, 4, 6, 8, 10, 12, 14], "deluge": true},
}
const ANNOUNCE := {"fils": 2, "ronds": 2, "saisie": 2, "spores": 2, "reseau": 3}
## Par phase : chapeaux qui poussent par coup de batterie, vesses (phase 3+), fils tendus, mains, ronds.
const POWER := {
	1: {"caps": 1, "vesse": 0, "fils": 2, "mains": 1, "ronds": 2},
	2: {"caps": 1, "vesse": 0, "fils": 3, "mains": 2, "ronds": 2},
	3: {"caps": 1, "vesse": 1, "fils": 3, "mains": 2, "ronds": 3},
	4: {"caps": 2, "vesse": 1, "fils": 4, "mains": 3, "ronds": 3},
	5: {"caps": 2, "vesse": 2, "fils": 4, "mains": 3, "ronds": 4},
}
## Le cœur frappé de face (sans fil coupé) ne prend que cette part des coups.
const HEART_ARMOR := 0.35
## Fil coupé : le cœur à découvert prend tout, pendant ce nombre de temps.
const EXPOSE_BEATS := 6.0
## Chapeau : rayon frappable, part de la vie du boss qu'il encaisse avant de se briser, temps allumé
## avant de crever, temps avant de repousser une fois brisé.
## Échelle du dessin d'un chapeau du réseau (Art_.cap) : bien visible à côté du cœur.
const CAP_DRAW := 1.7
const CAP := {"radius": 32.0, "hp": 0.035, "lit_beats": 6, "regrow_beats": 6}
const LINE := {"width": 34.0, "damage": 16.0}
const RING := {"speed": 230.0, "width": 30.0, "gap": 1.05, "turn": 0.75, "damage": 15.0}
const GRIP := {"radius": 52.0, "spread": 120.0, "damage": 18.0}
const CLOUD := {"radius": 74.0, "beats": 3.0, "dps": 14.0, "tick": 0.5}
const PRICK := {"radius": 30.0, "damage": 5.0, "near": 40.0, "far": 120.0}
## Ronds concentriques de la phase 5 : largeur d'une bande, trois frappes alternées.
const NET := {"band": 58.0, "strikes": 3, "damage": 20.0}

## Nœuds du réseau : {"pos", "state" (dormant, pousse, allume, brise), "beats" (temps restants), "part", "from" (nœud parent, -1 : le cœur), "sz"}.
var nodes: Array = []
## Fils : [i, j] (i = -1 : le cœur).
var edges: Array = []
## Le cœur est à découvert jusqu'à ce temps de l'horloge des temps.
var exposed_until := -1.0
var _part_hit := false
## Fils tendus de l'attaque « fils » : [[a, b]…] (positions monde) ; éclair après la frappe.
var lines: Array = []
var strike_flash := -1.0
## Ronds de sorcière en vol {"r", "gap", "hit"}, brèches à venir.
var rings: Array = []
var ring_gaps: Array = []
var ring_clock := 0.0
## Mains de la saisie (positions).
var grips: Array = []
## Nuages {"pos", "life"} ; vesses {"pos", "beat" (temps où elle crève), "burst"}.
var clouds: Array = []
var _cloud_tick := 0.0
var pricks: Array = []
## Phase 5 : bandes concentriques, frappe en cours (0..), parité de la frappe suivante.
var net_strike := 0
var net_clock := 0.0
## Chapeaux brisés (lu par les tests).
var caps_broken := 0
var _rng := RandomNumberGenerator.new()
var _cache
## Tracé ondulé de chaque fil (calculé une fois).
var _edge_pts: Array = []


func _setup() -> void:
	body_radius = 66.0
	intro_time = 1.6
	death_time = 2.4
	base_hp = 900.0
	hp_per_level = 260.0
	damage_per_level = 0.035
	contact_damage = 18.0
	phase_limits = PHASE_LIMITS_5
	color = Color("3a2152")
	cover = Vector2(1.3, 2.6)
	score_5 = SCORE
	announce_beats = ANNOUNCE
	_rng.seed = 7151


func _ready() -> void:
	super._ready()
	_build_network()


## Le réseau : quatre nœuds proches, six au bord, reliés au cœur, entre eux et en anneau.
func _build_network() -> void:
	nodes = []
	edges = []
	var c: Vector2 = anchor
	var R: float = arena.radius if arena != null else 340.0
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		nodes.append(_node(c + Vector2.from_angle(a) * R * 0.42, -1, i))
	for i in 6:
		var a := TAU * i / 6.0 + 0.1
		var near := int(round(fposmod(a - 0.4, TAU) / (TAU / 4.0))) % 4
		nodes.append(_node(c + Vector2.from_angle(a) * R * 0.76, near, 4 + i))
	for i in 4:
		edges.append([-1, i])
	for i in 6:
		edges.append([int(nodes[4 + i]["from"]), 4 + i])
		edges.append([4 + i, 4 + (i + 1) % 6])


func _node(p: Vector2, from: int, i: int) -> Dictionary:
	return {"pos": p, "state": "dormant", "beats": 0, "part": null, "from": from, "sz": 1.0 + 0.25 * fposmod(i * 0.43, 1.0), "glow": 0.0}


func _node_pos(i: int) -> Vector2:
	return anchor if i < 0 else nodes[i]["pos"]


func heart_exposed() -> bool:
	return exposed_until > beat_clock()


# --- Dégâts : le cœur cuirassé, les chapeaux allumés ---

func take_damage(amount: float, crit: bool, dot := false) -> void:
	if not _part_hit and not dot and not heart_exposed():
		amount *= HEART_ARMOR
	super.take_damage(amount, crit, dot)


func on_part_hit(p, amount: float, crit: bool) -> void:
	_part_hit = true
	take_damage(amount, crit)
	_part_hit = false
	if dead:
		return
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		if n["part"] == p and p.taken >= max_hp * CAP["hp"]:
			_break_cap(i)
			break


## Un chapeau brisé : son fil se coupe, le cœur est à découvert.
func _break_cap(i: int) -> void:
	var n: Dictionary = nodes[i]
	if n["part"] != null:
		remove_part(n["part"])
	n["part"] = null
	n["state"] = "brise"
	n["beats"] = CAP["regrow_beats"]
	caps_broken += 1
	exposed_until = maxf(exposed_until, beat_clock()) + EXPOSE_BEATS
	main.fx.ring(n["pos"], 6.0, 70.0, 0.35, Color(D.c(1, "or"), 0.9), 4.0)
	main.fx.ring(anchor, radius * 0.6, radius * 2.2, 0.5, Color(D.c(1, "fil"), 0.8), 5.0)
	main.fx.shake(3.0)
	Sfx.play("critique", n["pos"])
	night_flash(n["pos"], 180.0, 1.0, 0.6)


# --- Partition ---

func _on_beat(b: int) -> void:
	_grow_caps_step()
	super._on_beat(b)
	# Pendant les ronds concentriques, rien d'autre (sauf la batterie).


## Chaque temps : les chapeaux avancent (pousse → allumé → crève ; brisé → repousse).
func _grow_caps_step() -> void:
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		match n["state"]:
			"pousse":
				n["beats"] -= 1
				if n["beats"] <= 0:
					_light(i)
			"allume":
				n["beats"] -= 1
				night_flash(n["pos"], 150.0, 0.9, beat_s() * 1.2)
				if n["beats"] <= 0:
					_burst_cap(i)
			"brise":
				n["beats"] -= 1
				if n["beats"] <= 0:
					n["state"] = "dormant"
	for pr in pricks:
		if pr["burst"] < 0.0 and beat_clock() >= float(pr["beat"]) - 0.01:
			pr["burst"] = 0.0
			if main.player.position.distance_to(pr["pos"]) < PRICK["radius"] + main.player.radius * 0.4:
				hurt(PRICK["damage"])


func _light(i: int) -> void:
	var n: Dictionary = nodes[i]
	n["state"] = "allume"
	n["beats"] = CAP["lit_beats"]
	n["part"] = add_part(n["pos"] + Vector2(0, -24.0), CAP["radius"], 1.0, "chapeau")
	night_flash(n["pos"], 150.0, 1.0, beat_s() * 1.2)


## Un chapeau laissé allumé crève en nuage de spores.
func _burst_cap(i: int) -> void:
	var n: Dictionary = nodes[i]
	if n["part"] != null:
		remove_part(n["part"])
	n["part"] = null
	n["state"] = "dormant"
	clouds.append({"pos": n["pos"], "life": CLOUD["beats"] * beat_s()})
	main.fx.ring(n["pos"], 10.0, CLOUD["radius"], 0.3, Color(D.c(1, "brume"), 0.8), 4.0)


## Un chapeau pousse sur un nœud dormant (le plus proche du joueur d'abord, un sur deux au hasard).
func _sprout(count: int) -> void:
	var free: Array = []
	for i in nodes.size():
		if nodes[i]["state"] == "dormant":
			free.append(i)
	if free.is_empty():
		return
	var pp: Vector2 = main.player.position
	free.sort_custom(func(a, b): return nodes[a]["pos"].distance_squared_to(pp) < nodes[b]["pos"].distance_squared_to(pp))
	for k in mini(count, free.size()):
		var i: int = free[k if _rng.randf() < 0.5 else (free.size() - 1 - k)]
		if nodes[i]["state"] != "dormant":
			continue
		nodes[i]["state"] = "pousse"
		nodes[i]["beats"] = 1


func _drum(b: int, off: bool) -> void:
	var pw: Dictionary = POWER[phase]
	if not off:
		_sprout(int(pw["caps"]))
	for k in int(pw["vesse"]):
		if pricks.size() >= 10:
			break
		var a := _rng.randf() * TAU
		var at := in_arena(main.player.position + Vector2.from_angle(a) * _rng.randf_range(PRICK["near"], PRICK["far"]), PRICK["radius"])
		pricks.append({"pos": at, "beat": float(b + 1), "burst": -1.0})


# --- Attaques ---

func _begin_attack(kind: String) -> int:
	var pw: Dictionary = POWER[phase]
	var pp: Vector2 = main.player.position
	match kind:
		"fils":
			# Les fils du réseau les plus proches de la direction du joueur, plus un droit vers lui.
			lines = []
			var to := (pp - anchor).normalized() if pp.distance_to(anchor) > 1.0 else Vector2.DOWN
			var scored: Array = []
			for e in edges:
				var a := _node_pos(e[0])
				var b := _node_pos(e[1])
				var mid := (a + b) * 0.5
				scored.append([mid.distance_to(pp), a, b])
			scored.sort_custom(func(x, y): return x[0] < y[0])
			lines.append([anchor + to * radius * 0.6, in_arena(anchor + to * arena.radius, 10.0)])
			for k in mini(int(pw["fils"]) - 1, scored.size()):
				lines.append([scored[k][1], scored[k][2]])
		"ronds":
			ring_gaps = []
			var a := (pp - anchor).angle()
			var side := 1.0 if cycle % 2 == 0 else -1.0
			for i in int(pw["ronds"]):
				ring_gaps.append(a)
				a += side * RING["turn"] * (1.0 if i % 2 == 0 else 0.6)
		"saisie":
			grips = [in_arena(pp, GRIP["radius"])]
			for i in int(pw["mains"]) - 1:
				var a := _rng.randf() * TAU
				grips.append(in_arena(pp + Vector2.from_angle(a) * GRIP["spread"] * _rng.randf_range(0.6, 1.0), GRIP["radius"]))
		"spores":
			var lit := 0
			for n in nodes:
				if n["state"] == "allume":
					lit += 1
			if lit == 0:
				return -1
		"reseau":
			net_strike = 0
			for i in nodes.size():
				if nodes[i]["state"] in ["dormant", "brise", "pousse"]:
					nodes[i]["state"] = "pousse"
					nodes[i]["beats"] = 1
	return int(ANNOUNCE.get(kind, 2))


func _strike() -> void:
	var p = main.player
	match attack:
		"fils":
			for l in lines:
				if _on_segment(p.position, l[0], l[1], LINE["width"] * 0.5 + p.radius * 0.5):
					hurt(LINE["damage"])
					break
			strike_flash = 0.0
			main.fx.shake(4.0)
			Sfx.play("impact", anchor)
			_end_attack()
		"ronds":
			ring_clock = 0.0
			timer = beat_s() * float(ring_gaps.size() - 1) + 0.02
		"saisie":
			for g in grips:
				if p.position.distance_to(g) < GRIP["radius"] + p.radius * 0.5:
					hurt(GRIP["damage"])
					break
			for g in grips:
				main.fx.ring(g, 8.0, GRIP["radius"] * 1.2, 0.3, Color(D.c(1, "fil"), 0.9), 4.0)
			strike_flash = 0.0
			main.fx.shake(3.0)
			_end_attack()
		"spores":
			for i in nodes.size():
				if nodes[i]["state"] == "allume":
					_burst_cap(i)
			Sfx.play("nuage", anchor)
			_end_attack()
		"reseau":
			net_strike = 0
			net_clock = 0.0
			_net_hit()
			timer = beat_s() * float(NET["strikes"] - 1) + 0.02


func _strike_step(delta: float) -> void:
	match attack:
		"ronds":
			ring_clock -= delta
			if not ring_gaps.is_empty() and ring_clock <= 0.0:
				ring_clock += beat_s()
				rings.append({"r": radius * 0.9, "gap": ring_gaps.pop_front(), "hit": false})
				Sfx.play("nuage", anchor)
		"reseau":
			net_clock += delta
			if net_clock >= beat_s() and net_strike < NET["strikes"] - 1:
				net_clock -= beat_s()
				net_strike += 1
				_net_hit()


## Une frappe des ronds concentriques : les bandes de parité net_strike % 2 brûlent.
func _net_hit() -> void:
	var p = main.player
	if _in_net_band(p.position, net_strike % 2, p.radius * 0.3):
		hurt(NET["damage"])
	strike_flash = 0.0
	main.fx.shake(3.0)
	night_flash(anchor, arena.radius * 1.2, 1.0, beat_s() * 0.8)
	Sfx.play("impact", anchor)


## Vrai si pos est dans une bande concentrique de parité par (0 : la première autour du cœur).
func _in_net_band(pos: Vector2, par: int, margin := 0.0) -> bool:
	var d := pos.distance_to(anchor) - radius * 0.8
	if d < 0.0:
		return false
	var k := int(floor((d + margin * (1 if par == 0 else -1) * 0.0) / NET["band"]))
	return k % 2 == par


func _on_segment(pos: Vector2, a: Vector2, b: Vector2, margin: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(pos, a, b).distance_to(pos) < margin


func _projectiles_step(delta: float) -> void:
	var p = main.player
	if strike_flash >= 0.0:
		strike_flash += delta
		if strike_flash > 0.3:
			strike_flash = -1.0
			if attack == "":
				lines = []
				grips = []
	# Ronds de sorcière.
	if not rings.is_empty():
		var limit: float = arena.radius + RING["width"]
		var kept: Array = []
		for g in rings:
			g["r"] += RING["speed"] * delta
			if not g["hit"] and _on_ring(g, p.position, p.radius * 0.5) and p.invuln <= 0.0:
				g["hit"] = true
				hurt(RING["damage"])
			if g["r"] < limit:
				kept.append(g)
		rings = kept
	# Nuages.
	if not clouds.is_empty():
		for c in clouds:
			c["life"] -= delta
		clouds = clouds.filter(func(c): return c["life"] > 0.0)
		_cloud_tick -= delta
		if _cloud_tick <= 0.0:
			_cloud_tick = CLOUD["tick"]
			for c in clouds:
				if p.position.distance_to(c["pos"]) < CLOUD["radius"] + p.radius * 0.3:
					hurt(CLOUD["dps"] * CLOUD["tick"])
					break
	# Vesses.
	if not pricks.is_empty():
		for pr in pricks:
			if pr["burst"] >= 0.0:
				pr["burst"] += delta
		pricks = pricks.filter(func(pr): return pr["burst"] < 0.3)
	for n in nodes:
		var want := 1.0 if n["state"] == "allume" else 0.0
		n["glow"] = move_toward(float(n["glow"]), want, delta * 4.0)


func _on_ring(g: Dictionary, pos: Vector2, margin: float) -> bool:
	var to := pos - anchor
	if absf(to.length() - g["r"]) > RING["width"] * 0.5 + margin:
		return false
	return absf(wrapf(to.angle() - g["gap"], -PI, PI)) > RING["gap"] * 0.5


func _enter_phase_fx(n: int) -> void:
	main.fx.ring(anchor, radius, 420.0, 0.7, Color(D.c(1, "fil"), 0.9), 8.0)
	# Chaque phase, le réseau se réveille un peu plus : des chapeaux poussent d'un coup.
	_sprout(n)
	if n == 5:
		main.fx.shake(7.0)
		night_flash(anchor, arena.radius * 1.4, 1.0, 1.2)


func _clear_attacks() -> void:
	attack = ""
	stage = ""
	lines = []
	rings = []
	ring_gaps = []
	grips = []
	pricks = []
	clouds = []


func _die() -> void:
	for n in nodes:
		n["state"] = "dormant"
		n["part"] = null
	super._die()


func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best := INF
	var d := pos.distance_to(anchor)
	for c in clouds:
		if pos.distance_to(c["pos"]) < CLOUD["radius"] + margin:
			best = 0.0
	for pr in pricks:
		if pr["burst"] < 0.0 and pos.distance_to(pr["pos"]) < PRICK["radius"] + margin:
			best = minf(best, maxf(0.0, (float(pr["beat"]) - beat_clock()) * beat_s()))
	for g in rings:
		var ahead: float = d - g["r"]
		if ahead > -RING["width"] and absf(wrapf((pos - anchor).angle() - g["gap"], -PI, PI)) > RING["gap"] * 0.5 - margin / maxf(d, 1.0):
			best = minf(best, maxf(0.0, ahead) / RING["speed"])
	if stage == "annonce":
		match attack:
			"fils":
				for l in lines:
					if _on_segment(pos, l[0], l[1], LINE["width"] * 0.5 + margin):
						best = minf(best, timer)
			"saisie":
				for g in grips:
					if pos.distance_to(g) < GRIP["radius"] + margin:
						best = minf(best, timer)
			"ronds":
				best = minf(best, timer + maxf(0.0, d - radius) / RING["speed"])
			"spores":
				for n in nodes:
					if n["state"] == "allume" and pos.distance_to(n["pos"]) < CLOUD["radius"] + margin:
						best = minf(best, timer)
			"reseau":
				if _in_net_band(pos, 0):
					best = minf(best, timer)
	elif attack == "reseau":
		if _in_net_band(pos, (net_strike + 1) % 2):
			best = minf(best, maxf(0.0, beat_s() - net_clock))
	if d < radius + margin + 20.0:
		best = 0.0
	return best


## Le robot tourne à mi-chemin, près des nœuds (pour frapper les chapeaux).
func bot_ring(arena_radius: float) -> float:
	return minf(arena_radius * 0.6, arena_radius - 60.0)


# --- Dessin ---

func _pose_n() -> int:
	if phase >= 5:
		return 2
	if stage == "annonce" and attack in ["fils", "saisie", "reseau"]:
		return 1
	return 0


func _draw() -> void:
	var h := Art_.HEIGHT * 1.0
	if _cache == null:
		_cache = BodyCache.new(self, Rect2(Vector2(-0.95, -1.75) * h, Vector2(1.9, 1.95) * h), func(ci, p): Art_.draw(ci, Vector2.ZERO, h, p))
	var die := clampf(dying / death_time, 0.0, 1.0) if dead else 0.0
	var b := sin(t * TAU / 3.0) * (0.0 if dead else 1.0)
	var sink := Anim.ease_out(die) * 0.5
	var swell := 0.06 * charge_energy() * charge_pulse() + 0.05 * Anim.ease_out(announce_k())
	var xf := Transform2D(0.0, Vector2(1.0 + 0.02 * b, (1.0 - 0.02 * b) * (1.0 - sink)) * (1.0 + swell), 0.0, charge_jitter())
	var pose := {"t": t, "pose": _pose_n(), "ring": false, "hit": 1.0 if hit_flash > 0.0 else 0.0, "poison": poison_time > 0.0}
	_cache.paint(self, Art_, h, Vector2(0, radius * 0.3), pose, xf, frozen or BodyCache.headless())
	# Cœur à découvert : une lueur d'or qui bat.
	if heart_exposed() and not dead:
		Ink.halo(self, Vector2(0, -h * 0.45), radius * (0.9 + 0.15 * sin(t * 10.0)), D.c(1, "or"), 1.2)
	if charge >= 0.0 and not dead:
		Ink.halo(self, Vector2(0, -h * 0.4), radius * (0.4 + 0.9 * charge_energy()), D.c(1, "fil"), 0.6 + 1.6 * charge_energy())


## Au sol : le réseau (fils, nœuds, chapeaux), puis les annonces.
func draw_marks(c: CanvasItem) -> void:
	var fil := D.c(1, "fil")
	var die := clampf(dying / death_time, 0.0, 1.0) if dead else 0.0
	var alive := 1.0 - die
	var exposed := heart_exposed()
	# Fils au repos : deux appels pour tout le réseau (dessous d'humus, puis le fil) ; les fils
	# allumés ou coupés à part.
	if _edge_pts.size() != edges.size():
		_edge_pts = []
		for e in edges:
			_edge_pts.append(_wavy(_node_pos(e[0]), _node_pos(e[1]), 5.0, float(e[1])))
	var calm := PackedVector2Array()
	for k in edges.size():
		var e: Array = edges[k]
		var nb: Dictionary = nodes[e[1]]
		var pts: PackedVector2Array = _edge_pts[k]
		var lit: float = float(nb["glow"])
		if nb["state"] == "brise":
			# Fil coupé : deux bouts qui pendent, sans lien.
			var half := pts.size() / 2
			c.draw_polyline(pts.slice(0, maxi(2, half - 1)), Color(fil, 0.35 * alive), 2.0, true)
			c.draw_polyline(pts.slice(mini(half + 1, pts.size() - 2)), Color(fil, 0.35 * alive), 2.0, true)
			continue
		if lit > 0.02:
			var col := fil.lerp(D.c(1, "or"), lit * 0.6)
			c.draw_polyline(pts, Color(D.c(1, "tache"), 0.6 * alive), 5.0, true)
			c.draw_polyline(pts, Color(col, (0.55 + 0.4 * lit) * alive), 2.2 + 1.5 * lit, true)
			# Pouls de sève qui court le long du fil vers un chapeau allumé.
			if not dead:
				var u := fposmod(t * 1.3 + e[1] * 0.17, 1.0)
				c.draw_circle(pts[0].lerp(pts[pts.size() - 1], u), 3.0 + 2.0 * lit, Color(D.c(1, "or"), 0.8 * lit))
			continue
		for j in pts.size() - 1:
			calm.append(pts[j])
			calm.append(pts[j + 1])
	if not calm.is_empty():
		c.draw_multiline(calm, Color(D.c(1, "tache"), 0.6 * alive), 5.0, true)
		c.draw_multiline(calm, Color(fil, 0.55 * alive), 2.2, true)
	if exposed and not dead:
		c.draw_arc(anchor, radius * 1.1, 0.0, TAU, 40, Color(D.c(1, "or"), 0.6 + 0.3 * sin(t * 8.0)), Art.TRAIT, true)
	# Nœuds et chapeaux.
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		var p: Vector2 = n["pos"]
		c.draw_colored_polygon(Art.ellipse(p + Vector2(0, 2), 14.0 * n["sz"], 5.0 * n["sz"], 14), Color(D.c(1, "tache"), 0.7))
		match n["state"]:
			"dormant", "brise":
				c.draw_colored_polygon(Art.ellipse(p, 7.0 * n["sz"], 4.0 * n["sz"], 12), Color(D.c(1, "chair_ombre"), alive))
			"pousse":
				Art_.cap(c, Transform2D(0.0, Vector2(1.0, 1.0) * CAP_DRAW * 0.6, 0.0, p), Vector2.ZERO, n["sz"], 0.0, 0, 0.0)
			"allume":
				var g: float = n["glow"]
				Ink.halo(c, p + Vector2(0, -28), 60.0 * (0.8 + 0.2 * sin(t * 6.0 + i)), D.c(1, "or"), 0.7 * g)
				var lean := 0.06 * sin(t * 1.3 + i)
				var bigger := 1.15 + 0.1 * float(n["beats"] <= 1) * sin(t * 20.0)
				Art_.cap(c, Transform2D(0.0, Vector2(1.0, 1.0) * CAP_DRAW * bigger, 0.0, p), Vector2.ZERO, n["sz"], lean, 2 if phase >= 5 else 1, g)
				# Dernier temps avant de crever : bordé de rouge.
				if n["beats"] <= 1:
					Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": CLOUD["radius"]}, 0.6, -1.0, t)
	_draw_announces(c)


func _wavy(a: Vector2, b: Vector2, amp: float, salt: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(4, int(a.distance_to(b) / 26.0))
	var nrm := (b - a).normalized().orthogonal()
	for k in n + 1:
		var u := float(k) / n
		pts.append(a.lerp(b, u) + nrm * sin(u * 9.0 + salt * 1.7) * amp * sin(u * PI))
	return pts


func _draw_announces(c: CanvasItem) -> void:
	var k := maxf(announce_k(), 0.03)
	match attack:
		"fils":
			for l in lines:
				Art.telegraph(c, {"type": "ligne", "de": l[0], "a": l[1], "largeur": LINE["width"]}, k, strike_flash / 0.3 if strike_flash >= 0.0 else -1.0, t)
		"saisie":
			for g in grips:
				Art.telegraph(c, {"type": "cercle", "centre": g, "rayon": GRIP["radius"]}, k, -1.0, t)
				# Les fils remuent la terre avant de sortir.
				for j in 3:
					var a := t * 2.0 + j * 2.1
					c.draw_line(g + Vector2.from_angle(a) * 8.0, g + Vector2.from_angle(a) * (14.0 + 18.0 * k), Color(D.c(1, "fil"), 0.7), 2.0, true)
		"ronds":
			if stage == "annonce" and not ring_gaps.is_empty():
				var half: float = RING["gap"] * 0.5
				var g0: float = ring_gaps[0]
				Art.telegraph(c, {"type": "anneau", "centre": anchor, "interieur": radius * 0.9, "rayon": minf(arena.radius, 420.0), "debut": g0 + half, "fin": g0 + TAU - half}, k, -1.0, t)
		"spores":
			for n in nodes:
				if n["state"] == "allume":
					Art.telegraph(c, {"type": "cercle", "centre": n["pos"], "rayon": CLOUD["radius"]}, k, -1.0, t)
		"reseau":
			var par := 0 if stage == "annonce" else (net_strike + 1) % 2
			var kk := k if stage == "annonce" else clampf(net_clock / beat_s(), 0.0, 1.0)
			if stage == "annonce" or net_strike < NET["strikes"] - 1:
				_draw_bands(c, par, kk)
	if strike_flash >= 0.0 and attack == "":
		for g in grips:
			Art.telegraph(c, {"type": "cercle", "centre": g, "rayon": GRIP["radius"]}, 1.0, strike_flash / 0.3, t)
		for l in lines:
			Art.telegraph(c, {"type": "ligne", "de": l[0], "a": l[1], "largeur": LINE["width"]}, 1.0, strike_flash / 0.3, t)
	for pr in pricks:
		if pr["burst"] < 0.0:
			var u := maxf(1.0 - clampf(float(pr["beat"]) - beat_clock(), 0.0, 1.0), 0.08)
			Art.telegraph(c, {"type": "cercle", "centre": pr["pos"], "rayon": PRICK["radius"]}, u, -1.0, t)


## Bandes concentriques de parité par, annoncées (k : avancée).
func _draw_bands(c: CanvasItem, par: int, k: float) -> void:
	var r0 := radius * 0.8
	var lim: float = arena.radius
	var i := par
	while r0 + i * NET["band"] < lim:
		var a: float = r0 + i * NET["band"]
		var b: float = minf(a + NET["band"], lim)
		if b - a < 10.0:
			break
		Art.telegraph(c, {"type": "anneau", "centre": anchor, "interieur": a, "rayon": b, "debut": 0.0, "fin": TAU}, k, -1.0, t)
		i += 2


## Au-dessus : ronds de sorcière en vol, nuages, vesses qui crèvent.
func draw_overlay(c: CanvasItem) -> void:
	var spore := D.c(1, "chapeau")
	var brume := D.c(1, "brume")
	var danger := Art.c("danger")
	for g in rings:
		var r: float = g["r"]
		var w: float = RING["width"]
		var half: float = RING["gap"] * 0.5
		var a0: float = g["gap"] + half
		var a1: float = g["gap"] + TAU - half
		c.draw_arc(anchor, r, a0, a1, 64, Color(spore, 0.3), w, true)
		c.draw_arc(anchor, r + w * 0.5, a0, a1, 64, Color(danger, 0.8), Art.TRAIT, true)
		# Chapeaux le long du rond (un tous les ~44 px : pas de contour, deux appels chacun).
		var n := maxi(6, int((a1 - a0) * r / 44.0))
		for j in n:
			var a := lerpf(a0, a1, (j + 0.5) / n)
			var q := anchor + Vector2.from_angle(a) * r
			var top := q + Vector2(0, -8.0)
			c.draw_line(q, top, D.c(1, "chair"), 2.0)
			c.draw_colored_polygon(Art.ellipse(top, 6.0 + 2.0 * float(j % 3), 3.6, 8), Art.bc("braise") if j % 5 == 0 else spore)
	for cl in clouds:
		var pos: Vector2 = cl["pos"]
		var fade := clampf(float(cl["life"]) / 0.6, 0.0, 1.0)
		var rr: float = CLOUD["radius"]
		for i in 7:
			var a := TAU * i / 7.0 + t * 0.3
			c.draw_circle(pos + Vector2.from_angle(a) * rr * 0.55, rr * 0.42, Color(brume, 0.16 * fade))
		c.draw_arc(pos, rr, 0.0, TAU, 40, Color(danger, 0.45 * fade), Art.TRAIT_FIN, true)
	for pr in pricks:
		if pr["burst"] >= 0.0:
			var u: float = pr["burst"] / 0.3
			c.draw_arc(pr["pos"], PRICK["radius"] * (0.5 + 0.7 * u), 0.0, TAU, 20, Color(brume, 0.8 * (1.0 - u)), 3.0, true)


## Endormi (arène fermée, avant le combat) : le cœur replié sous l'humus, quelques fils.
static func draw_sleeper(a: Node2D) -> void:
	var c: Vector2 = a.center
	for i in 6:
		var p: Vector2 = c + Vector2.from_angle(TAU * i / 6.0 + 0.1) * 130.0
		a.draw_line(c, p, Color(D.c(1, "fil"), 0.35), 2.0, true)
	Art_.draw(a, c + Vector2(0, 20.0), Art_.HEIGHT * 0.9, {"t": a.t, "pose": 0, "ring": false})


## Vaincu : un cercle de petits chapeaux pâles, sains, et des fils blancs qui ne brillent plus.
static func draw_victory(a: Node2D) -> void:
	var c: Vector2 = a.center
	for i in 9:
		var p: Vector2 = c + Vector2.from_angle(TAU * i / 9.0) * 90.0
		a.draw_line(c, p, Color(D.c(1, "fil"), 0.25), 1.5, true)
		Art_.cap(a, Transform2D.IDENTITY, p, 0.7 + 0.2 * (i % 2), 0.0, 0, 0.0)
