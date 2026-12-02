## La Nymphe, vraie forme de la Phalène de verre et gardienne de l'étage I « L'humus » (jalon 15) : une chrysalide de verre qui éclot ; ses ailes renvoient la lumière du héros, plus il frappe, plus elle le voit.
##
## Cinq phases (80, 60, 40, 20 %), chacune plus serrée (SCORE, sur la boucle de la musique) :
##   1-2 la chrysalide, plantée dans la soie (fendue en phase 2) :
##     - eclats   : un éventail d'éclats de verre vers le joueur (cône au sol) ;
##     - rayons   : la coque brise la lumière en rayons qui partent d'elle en étoile (couloirs) ;
##   3   l'éclosion (entre les phases 2 et 3) : la coque vole en éclats en un anneau à brèches ; la
##       nymphe sort, ailes froissées qui s'ouvrent :
##     - balayage : un rayon de lumière balaie un grand arc (l'attaque exaltée de la Phalène reprise),
##                  aller puis retour dès la phase 4 ;
##   5   elle plane au-dessus de la coque vide, quatre ailes de verre :
##     - extinction : elle éteint le masque du héros quelques temps (Nuit.dim_mask) ; dans le noir,
##                  seuls les reflets de ses éclats (et les annonces) montrent où frapper ;
##     - pluie    : des colonnes de verre tombent autour du joueur (cercles), repérées par leurs reflets.
## Regard (« seen », 0 → 1) : chaque coup reçu le fait monter, et la proximité (ou, masque éteint, la
## lumière où se tient le héros : Nuit.light_at) ; il retombe quand le héros reste loin sans frapper. Peu vue, elle vise mal (ses
## coups visés partent vers la dernière place où elle l'a vu) ; pleinement vue, elle renvoie la lumière
## en un reflet droit sur lui (ligne, ébloui), puis son regard retombe un peu.
## La batterie : chaque coup fait tomber un rai de lumière près du joueur, un temps plus tard ; la
## phase 5 bat aussi les contretemps. Chaque coup est annoncé (Art.telegraph) et tombe sur son temps.
extends VraieForme

const Art_ = preload("res://scripts/creature_art/descente/_nymphe.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const BodyCache = preload("res://scripts/boss_body_cache.gd")

const SCORE := {
	1: {"len": 16, "coups": [[2, "eclats"], [6, "rayons"], [10, "eclats"], [14, "rayons"]], "batterie": [0, 8]},
	2: {"len": 16, "coups": [[2, "rayons"], [6, "eclats"], [10, "rayons"], [13, "eclats"]], "batterie": [0, 4, 8, 12]},
	3: {"len": 16, "coups": [[1, "balayage"], [6, "eclats"], [9, "rayons"], [13, "balayage"]], "batterie": [0, 4, 8, 12]},
	4: {"len": 16, "coups": [[1, "balayage"], [6, "rayons"], [9, "eclats"], [12, "balayage"]], "batterie": [0, 2, 4, 6, 8, 10, 12, 14]},
	5: {"len": 16, "coups": [[2, "extinction"], [6, "pluie"], [9, "balayage"], [13, "pluie"]], "batterie": [0, 2, 4, 6, 8, 10, 12, 14], "deluge": true},
}
const ANNOUNCE := {"eclats": 2, "rayons": 2, "balayage": 2, "reflet": 2, "extinction": 2, "pluie": 2}
## Par phase : éclats par éventail, rayons par salve, salves, passages du balayage, colonnes de pluie.
const POWER := {
	1: {"shards": 7, "rays": 5, "salvos": 1, "passes": 1, "pillars": 0},
	2: {"shards": 9, "rays": 6, "salvos": 1, "passes": 1, "pillars": 0},
	3: {"shards": 9, "rays": 6, "salvos": 1, "passes": 1, "pillars": 0},
	4: {"shards": 11, "rays": 7, "salvos": 2, "passes": 2, "pillars": 0},
	5: {"shards": 11, "rays": 7, "salvos": 2, "passes": 2, "pillars": 5},
}
const SHARD := {"speed": 320.0, "radius": 9.0, "damage": 12.0, "spread": 0.16}
const RAY := {"length": 440.0, "width": 30.0, "damage": 16.0}
const SWEEP := {"arc": 2.2, "width": 32.0, "damage": 16.0}
const REFLECT := {"width": 42.0, "damage": 22.0, "dazzle": 1.2}
const PILLAR := {"radius": 46.0, "spread": 150.0, "damage": 16.0}
const RAI := {"radius": 28.0, "damage": 5.0, "near": 30.0, "far": 120.0}
## Éclosion : anneau d'éclats de la coque, brèches, vitesse, largeur, dégâts.
const HATCH := {"gaps": 3, "gap": 1.0, "speed": 300.0, "width": 26.0, "damage": 14.0}
## Regard : par coup reçu, par seconde au plus près (ou en pleine lumière, masque éteint), perte par seconde.
const SEEN := {"per_hit": 0.06, "light": 0.2, "decay": 0.08, "after_reflect": 0.3}
## Extinction : temps de noir.
const DARK_BEATS := 5.0

var seen := 0.0
## Dernière place où elle a vu le héros (ses coups visés y partent quand elle le voit mal).
var seen_at := Vector2.ZERO
var aim := Vector2.DOWN
var shards: Array = []
## Rayons de la salve en cours (directions), salves restantes, horloge.
var rays: Array = []
var salvos_left := 0
var salvo_clock := 0.0
var strike_flash := -1.0
## Balayage : angles de départ et d'arrivée, passage en cours, avancée (0 → 1).
var sweep_from := 0.0
var sweep_to := 0.0
var sweep_pass := 0
var sweep_k := 0.0
var _sweep_hit := false
## Reflet : extrémités de la ligne.
var reflect_line: Array = []
## Colonnes de pluie (positions) ; rais de la batterie {"pos", "beat", "burst"}.
var pillars: Array = []
var rais: Array = []
## Anneau d'éclats de l'éclosion {"r", "gaps", "hit"}.
var hatch: Array = []
## Coque éclose (phase 3 et après).
var hatched := false
## Fin du noir (horloge des temps).
var dark_until := -1.0
var reflects := 0
var _rng := RandomNumberGenerator.new()
var _cache
var face_left := false


func _setup() -> void:
	body_radius = 62.0
	intro_time = 1.6
	death_time = 2.4
	base_hp = 880.0
	hp_per_level = 255.0
	damage_per_level = 0.035
	contact_damage = 16.0
	phase_limits = PHASE_LIMITS_5
	color = Color("4c6b7a")
	cover = Vector2(1.2, 3.0)
	score_5 = SCORE
	announce_beats = ANNOUNCE
	_rng.seed = 7313


func _ready() -> void:
	super._ready()
	seen_at = anchor + Vector2(0, 200)


# --- Regard ---

func take_damage(amount: float, crit: bool, dot := false) -> void:
	if not dot and not dead:
		seen = minf(1.0, seen + SEEN["per_hit"])
		seen_at = main.player.position
	super.take_damage(amount, crit, dot)


func _projectiles_step(delta: float) -> void:
	var p = main.player
	# Le masque éclaire toujours le héros : c'est la lumière d'ailleurs (coups, champignons, rais) qui
	# compte, et la proximité ; sans coup ni lumière, son regard retombe.
	var near := 1.0 - clampf((p.position.distance_to(anchor) - radius) / 220.0, 0.0, 1.0)
	var light := 0.0
	if Nuit.active() and Nuit.mask_factor() < 0.5:
		light = night_light_at(p.position)
	seen = clampf(seen + (SEEN["light"] * maxf(near, light) - SEEN["decay"]) * delta, 0.0, 1.0)
	if near > 0.3 or light > 0.5 or seen > 0.6:
		seen_at = seen_at.lerp(p.position, minf(1.0, delta * (1.0 + 4.0 * seen)))
	if strike_flash >= 0.0:
		strike_flash += delta
		if strike_flash > 0.3:
			strike_flash = -1.0
			if attack == "":
				rays = []
				reflect_line = []
				pillars = []
	_update_shards(delta)
	_update_hatch(delta)
	if not rais.is_empty():
		for r in rais:
			if r["burst"] >= 0.0:
				r["burst"] += delta
		rais = rais.filter(func(r): return r["burst"] < 0.3)


## Où elle vise : le héros s'il est vu, sinon la dernière place où elle l'a vu (mélange selon seen).
func target() -> Vector2:
	return seen_at.lerp(main.player.position, seen)


func _aim_at(pos: Vector2) -> Vector2:
	var to := pos - anchor
	return to.normalized() if to.length() > 1.0 else Vector2.DOWN


# --- Partition ---

func _on_beat(b: int) -> void:
	for r in rais:
		if r["burst"] < 0.0 and float(b) >= float(r["beat"]) - 0.01:
			r["burst"] = 0.0
			if main.player.position.distance_to(r["pos"]) < RAI["radius"] + main.player.radius * 0.4:
				hurt(RAI["damage"])
			night_flash(r["pos"], 90.0, 0.9, 0.4)
	# Pleinement vue : le reflet passe avant la partition.
	if attack == "" and seen >= 0.95 and phase >= 2:
		_start("reflet", float(b + ANNOUNCE["reflet"]))
		if attack != "":
			return
	super._on_beat(b)


func _drum(b: int, _off: bool) -> void:
	if rais.size() >= 10:
		return
	var a := _rng.randf() * TAU
	var at := in_arena(target() + Vector2.from_angle(a) * _rng.randf_range(RAI["near"], RAI["far"]), RAI["radius"])
	rais.append({"pos": at, "beat": float(b + 1), "burst": -1.0})


# --- Attaques ---

func _begin_attack(kind: String) -> int:
	var pw: Dictionary = POWER[phase]
	aim = _aim_at(target())
	match kind:
		"eclats", "rayons":
			rays = []
			if kind == "rayons":
				var n: int = pw["rays"]
				var off := aim.angle() + PI / n
				for i in n:
					rays.append(Vector2.from_angle(off + TAU * i / n))
		"balayage":
			if phase < 3:
				return -1
			var side := 1.0 if cycle % 2 == 0 else -1.0
			sweep_from = aim.angle() - side * SWEEP["arc"] * 0.5
			sweep_to = aim.angle() + side * SWEEP["arc"] * 0.5
			sweep_pass = 0
			sweep_k = 0.0
		"reflet":
			aim = _aim_at(main.player.position)
			reflect_line = [anchor + aim * radius * 0.6, anchor + aim * RAY["length"]]
		"extinction":
			pass
		"pluie":
			pillars = []
			var c := target()
			pillars.append(in_arena(c, PILLAR["radius"]))
			for i in int(pw["pillars"]) - 1:
				var a := TAU * i / maxf(1.0, pw["pillars"] - 1.0) + _rng.randf() * 0.5
				pillars.append(in_arena(c + Vector2.from_angle(a) * PILLAR["spread"] * _rng.randf_range(0.55, 1.0), PILLAR["radius"]))
	return int(ANNOUNCE.get(kind, 2))


## Pendant l'annonce, le reflet suit le joueur puis se verrouille ; l'éventail aussi.
func _announce_step(_delta: float) -> void:
	if attack in ["reflet", "eclats"] and announce_k() < 0.6:
		aim = _aim_at(main.player.position if attack == "reflet" else target())
		if attack == "reflet":
			reflect_line = [anchor + aim * radius * 0.6, anchor + aim * RAY["length"]]


func _strike() -> void:
	var p = main.player
	var pw: Dictionary = POWER[phase]
	match attack:
		"eclats":
			for d in shard_dirs():
				shards.append({"pos": anchor + d * radius * 0.7 + Vector2(0, -40), "vel": d * SHARD["speed"]})
			Sfx.play("impact", anchor)
			_end_attack()
		"rayons":
			salvos_left = int(pw["salvos"]) - 1
			salvo_clock = beat_s()
			_ray_hit()
			timer = beat_s() * float(salvos_left) + 0.02
		"balayage":
			sweep_pass = 0
			sweep_k = 0.0
			_sweep_hit = false
			timer = beat_s() * float(pw["passes"])
		"reflet":
			if _on_line(p.position, reflect_line[0], reflect_line[1], REFLECT["width"] * 0.5 + p.radius * 0.5):
				hurt(REFLECT["damage"])
				if p.has_method("apply_dazzle"):
					p.apply_dazzle(REFLECT["dazzle"])
			seen = SEEN["after_reflect"]
			reflects += 1
			strike_flash = 0.0
			night_flash(anchor, 260.0, 1.0, 0.5)
			main.fx.shake(4.0)
			_end_attack()
		"extinction":
			dark_until = beat_clock() + DARK_BEATS
			night_mask(0.0, DARK_BEATS * beat_s())
			main.fx.ring(anchor, radius, 380.0, 0.6, Color(D.c(1, "or"), 0.8), 6.0)
			Sfx.play("annonce", anchor)
			_end_attack()
		"pluie":
			for c in pillars:
				if p.position.distance_to(c) < PILLAR["radius"] + p.radius * 0.5:
					hurt(PILLAR["damage"])
					break
			for c in pillars:
				main.fx.ring(c, 6.0, PILLAR["radius"] * 1.2, 0.3, Color(D.c(1, "verre"), 0.9), 4.0)
				night_flash(c, 110.0, 1.0, 0.4)
			strike_flash = 0.0
			main.fx.shake(3.0)
			_end_attack()


func _strike_step(delta: float) -> void:
	match attack:
		"rayons":
			salvo_clock -= delta
			if salvos_left > 0 and salvo_clock <= 0.0:
				salvos_left -= 1
				salvo_clock += beat_s()
				var n := rays.size()
				for i in n:
					rays[i] = rays[i].rotated(PI / n)
				_ray_hit()
		"balayage":
			sweep_k += delta / beat_s()
			if sweep_k >= 1.0 and sweep_pass < int(POWER[phase]["passes"]) - 1:
				sweep_k -= 1.0
				sweep_pass += 1
				_sweep_hit = false
			var a := sweep_angle()
			night_flash(anchor + Vector2.from_angle(a) * 200.0, 120.0, 0.8, 0.2)
			var p = main.player
			if not _sweep_hit and _on_line(p.position, anchor, anchor + Vector2.from_angle(a) * RAY["length"], SWEEP["width"] * 0.5 + p.radius * 0.5):
				_sweep_hit = true
				hurt(SWEEP["damage"])


func sweep_angle() -> float:
	var k := clampf(sweep_k, 0.0, 1.0)
	return lerpf(sweep_from, sweep_to, k) if sweep_pass % 2 == 0 else lerpf(sweep_to, sweep_from, k)


func _ray_hit() -> void:
	var p = main.player
	for d in rays:
		if _on_line(p.position, anchor + d * radius * 0.6, anchor + d * RAY["length"], RAY["width"] * 0.5 + p.radius * 0.5):
			hurt(RAY["damage"])
			break
	for d in rays:
		night_flash(anchor + d * 220.0, 140.0, 0.9, 0.35)
	strike_flash = 0.0
	Sfx.play("impact", anchor)


func shard_dirs() -> Array:
	var n: int = POWER[phase]["shards"]
	var out: Array = []
	for i in n:
		out.append(Vector2.from_angle(aim.angle() + (i - (n - 1) / 2.0) * SHARD["spread"]))
	return out


func _on_line(pos: Vector2, a: Vector2, b: Vector2, margin: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(pos, a, b).distance_to(pos) < margin


func _update_shards(delta: float) -> void:
	if shards.is_empty():
		return
	var p = main.player
	var kept: Array = []
	for s in shards:
		s["pos"] += s["vel"] * delta
		if s["pos"].distance_to(p.position) < SHARD["radius"] + p.radius * 0.6 and p.invuln <= 0.0:
			hurt(SHARD["damage"])
			continue
		if s["pos"].distance_to(arena.center) < arena.radius + 40.0:
			kept.append(s)
	shards = kept


func _update_hatch(delta: float) -> void:
	if hatch.is_empty():
		return
	var p = main.player
	var kept: Array = []
	for g in hatch:
		g["r"] += HATCH["speed"] * delta
		var to: Vector2 = p.position - anchor
		if not g["hit"] and absf(to.length() - g["r"]) < HATCH["width"] * 0.5 + p.radius * 0.5 and not _in_gap(g, to.angle()) and p.invuln <= 0.0:
			g["hit"] = true
			hurt(HATCH["damage"])
		if g["r"] < arena.radius + 40.0:
			kept.append(g)
	hatch = kept


func _in_gap(g: Dictionary, a: float) -> bool:
	for ga in g["gaps"]:
		if absf(wrapf(a - float(ga), -PI, PI)) < HATCH["gap"] * 0.5:
			return true
	return false


func _enter_phase_fx(n: int) -> void:
	main.fx.ring(anchor, radius, 400.0, 0.7, Color(D.c(1, "verre"), 0.9), 8.0)
	if n == 3 and not hatched:
		# L'éclosion : la coque vole en éclats, un anneau à brèches part d'elle.
		hatched = true
		var base := _aim_at(main.player.position).angle()
		var gaps: Array = []
		for i in HATCH["gaps"]:
			gaps.append(base + TAU * i / HATCH["gaps"])
		hatch.append({"r": radius * 0.8, "gaps": gaps, "hit": false})
		main.fx.shake(8.0)
		night_flash(anchor, 420.0, 1.0, 1.0)
		for i in 18:
			var d := Vector2.from_angle(TAU * i / 18.0 + 0.1)
			main.fx.mote(anchor + d * radius * 0.6 + Vector2(0, -60), d * 420.0, 0.7, 4.0, Color(D.c(1, "verre"), 0.95))
	if n == 5:
		night_flash(anchor, 420.0, 1.0, 1.0)


func _clear_attacks() -> void:
	attack = ""
	stage = ""
	shards = []
	rays = []
	pillars = []
	rais = []
	reflect_line = []


func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best := INF
	var to := pos - anchor
	var d := to.length()
	for s in shards:
		var v: Vector2 = s["vel"]
		var u := clampf((pos - s["pos"]).dot(v) / v.length_squared(), 0.0, 1.5)
		if (s["pos"] + v * u).distance_to(pos) < SHARD["radius"] + margin:
			best = minf(best, u)
	for g in hatch:
		var ahead: float = d - float(g["r"])
		if ahead > -HATCH["width"] and not _in_gap(g, to.angle()):
			best = minf(best, maxf(0.0, ahead) / HATCH["speed"])
	for r in rais:
		if r["burst"] < 0.0 and pos.distance_to(r["pos"]) < RAI["radius"] + margin:
			best = minf(best, maxf(0.0, (float(r["beat"]) - beat_clock()) * beat_s()))
	var wait := timer if stage == "annonce" else 0.0
	match attack:
		"eclats":
			if stage == "annonce":
				for dir in shard_dirs():
					if to.dot(dir) > 0.0 and absf(to.dot(dir.orthogonal())) < SHARD["radius"] + margin:
						best = minf(best, wait + to.dot(dir) / SHARD["speed"])
		"rayons":
			for dd in rays:
				if _on_line(pos, anchor, anchor + dd * RAY["length"], RAY["width"] * 0.5 + margin):
					best = minf(best, wait)
		"balayage":
			if d < RAY["length"]:
				var a := wrapf(to.angle() - (sweep_from + sweep_to) * 0.5, -PI, PI)
				if absf(a) < SWEEP["arc"] * 0.5 + 0.2:
					best = minf(best, wait)
		"reflet":
			if not reflect_line.is_empty() and _on_line(pos, reflect_line[0], reflect_line[1], REFLECT["width"] * 0.5 + margin):
				best = minf(best, wait)
		"pluie":
			for c in pillars:
				if pos.distance_to(c) < PILLAR["radius"] + margin:
					best = minf(best, wait)
	if d < radius + margin + 20.0:
		best = 0.0
	return best


func bot_ring(arena_radius: float) -> float:
	return minf(220.0, arena_radius - 60.0)


# --- Dessin ---

func _pose_n() -> int:
	if phase >= 5:
		return 2
	if hatched:
		return 1
	return 0


func _draw() -> void:
	var h := Art_.HEIGHT * 1.05
	if _cache == null:
		_cache = BodyCache.new(self, Rect2(Vector2(-1.35, -2.45) * h, Vector2(2.7, 2.65) * h), func(ci, p): Art_.draw(ci, Vector2.ZERO, h, p))
	var die := clampf(dying / death_time, 0.0, 1.0) if dead else 0.0
	if absf(aim.x) > 0.25:
		face_left = aim.x < 0.0
	var b := sin(t * TAU / 2.6) * (0.0 if dead else 1.0)
	var swell := 0.06 * charge_energy() * charge_pulse() + 0.05 * Anim.ease_out(announce_k())
	var drop := Vector2(0, 30.0 * Anim.ease_in(die)) if _pose_n() == 2 else Vector2.ZERO
	var xf := Transform2D(0.0, Vector2(1.0 + 0.015 * b, 1.0 - 0.015 * b) * (1.0 + swell) * (1.0 - 0.3 * die), 0.0, charge_jitter() + drop)
	var pose := {"t": t, "pose": _pose_n(), "flip": face_left and _pose_n() > 0, "hit": 1.0 if hit_flash > 0.0 else 0.0, "poison": poison_time > 0.0}
	_cache.paint(self, Art_, h, Vector2(0, radius * 0.3), pose, xf, frozen or BodyCache.headless())
	var core := Vector2(0, -h * (0.42 if _pose_n() == 0 else 0.7))
	# Phase 2 : la coque se fend (fêlures de lumière par-dessus le verre).
	if phase == 2 and not hatched and not dead:
		for i in 4:
			var a := -PI * 0.5 + (i - 1.5) * 0.5
			var pts := PackedVector2Array([core + Vector2(0, -h * 0.25), core + Vector2(cos(a) * 18.0, -h * 0.25 + sin(a) * -10.0 + 20.0), core + Vector2(cos(a) * 30.0, 10.0 + i * 8.0)])
			draw_polyline(pts, Color(D.c(1, "or"), 0.8), 2.0, true)
	# Regard : ses ailes renvoient la lumière ; plus elle le voit, plus elles brillent.
	if not dead and seen > 0.05:
		Ink.halo(self, core, radius * (0.8 + 1.2 * seen), D.c(1, "or"), 0.4 + 1.2 * seen)
	if charge >= 0.0 and not dead:
		Ink.halo(self, core, radius * (0.4 + 0.9 * charge_energy()), D.c(1, "verre"), 0.6 + 1.6 * charge_energy())


func draw_marks(c: CanvasItem) -> void:
	var k := maxf(announce_k(), 0.03)
	var fl := strike_flash / 0.3 if strike_flash >= 0.0 else -1.0
	match attack:
		"eclats":
			if stage == "annonce":
				var n: int = POWER[phase]["shards"]
				Art.telegraph(c, {"type": "cone", "centre": anchor, "direction": aim.angle(), "ouverture": SHARD["spread"] * n, "rayon": 380.0}, k, -1.0, t)
		"rayons":
			for d in rays:
				Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.6, "a": anchor + d * RAY["length"], "largeur": RAY["width"]}, k if stage == "annonce" else 1.0, fl if stage != "annonce" else -1.0, t)
			# Seconde salve : annoncée pendant la première.
			if stage == "frappe" and salvos_left > 0:
				var n := rays.size()
				for d in rays:
					var d2: Vector2 = d.rotated(PI / n)
					Art.telegraph(c, {"type": "ligne", "de": anchor + d2 * radius * 0.6, "a": anchor + d2 * RAY["length"], "largeur": RAY["width"]}, 1.0 - clampf(salvo_clock / beat_s(), 0.0, 1.0), -1.0, t)
		"balayage":
			if stage == "annonce":
				var mid := (sweep_from + sweep_to) * 0.5
				Art.telegraph(c, {"type": "cone", "centre": anchor, "direction": mid, "ouverture": SWEEP["arc"], "rayon": RAY["length"]}, k, -1.0, t)
		"reflet":
			if not reflect_line.is_empty():
				Art.telegraph(c, {"type": "ligne", "de": reflect_line[0], "a": reflect_line[1], "largeur": REFLECT["width"]}, k, -1.0, t)
		"pluie":
			for p in pillars:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": PILLAR["radius"]}, k, -1.0, t)
	if strike_flash >= 0.0 and attack == "":
		for d in rays:
			Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.6, "a": anchor + d * RAY["length"], "largeur": RAY["width"]}, 1.0, fl, t)
		for p in pillars:
			Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": PILLAR["radius"]}, 1.0, fl, t)
		if not reflect_line.is_empty():
			Art.telegraph(c, {"type": "ligne", "de": reflect_line[0], "a": reflect_line[1], "largeur": REFLECT["width"]}, 1.0, fl, t)
	for r in rais:
		if r["burst"] < 0.0:
			var u := maxf(1.0 - clampf(float(r["beat"]) - beat_clock(), 0.0, 1.0), 0.08)
			Art.telegraph(c, {"type": "cercle", "centre": r["pos"], "rayon": RAI["radius"]}, u, -1.0, t)
	# Dans le noir : les reflets de ses éclats marquent où tomberont la pluie et les rais.
	if dark_until > beat_clock() and not dead:
		for p in pillars:
			_glint(c, p, 1.0)
		for r in rais:
			if r["burst"] < 0.0:
				_glint(c, r["pos"], 0.7)


## Un reflet de verre qui scintille au sol.
func _glint(c: CanvasItem, p: Vector2, s: float) -> void:
	var g := 0.5 + 0.5 * sin(t * 9.0 + p.x * 0.05)
	var col := Color(D.c(1, "verre_reflet"), 0.6 + 0.4 * g)
	c.draw_line(p + Vector2(-10, 0) * s, p + Vector2(10, 0) * s, col, 2.0, true)
	c.draw_line(p + Vector2(0, -14) * s, p + Vector2(0, 14) * s, col, 2.0, true)
	c.draw_circle(p, 3.0 * s * (1.0 + g), col)


func draw_overlay(c: CanvasItem) -> void:
	var verre := D.c(1, "verre")
	var or_ := D.c(1, "or")
	for s in shards:
		var p: Vector2 = s["pos"]
		var a: float = s["vel"].angle()
		var pts := PackedVector2Array([p + Vector2.from_angle(a) * 12.0, p + Vector2.from_angle(a + 2.4) * 6.0, p + Vector2.from_angle(a + PI) * 8.0, p + Vector2.from_angle(a - 2.4) * 6.0])
		c.draw_colored_polygon(pts, Color(verre, 0.9))
		pts.append(pts[0])
		c.draw_polyline(pts, Art.c("contour"), 1.4, true)
	for g in hatch:
		var r: float = g["r"]
		var gaps: Array = g["gaps"].duplicate()
		gaps.sort()
		var half: float = HATCH["gap"] * 0.5
		for i in gaps.size():
			var a0: float = float(gaps[i]) + half
			var a1: float = float(gaps[(i + 1) % gaps.size()]) - half
			if a1 <= a0:
				a1 += TAU
			c.draw_arc(anchor, r, a0, a1, 40, Color(verre, 0.45), HATCH["width"], true)
			c.draw_arc(anchor, r + HATCH["width"] * 0.5, a0, a1, 40, Color(Art.c("danger"), 0.8), Art.TRAIT, true)
	if attack == "balayage" and stage == "frappe":
		var a := sweep_angle()
		var from := anchor + Vector2(0, -60)
		var to := anchor + Vector2.from_angle(a) * RAY["length"]
		c.draw_line(from, to, Color(or_, 0.35), SWEEP["width"] * 1.8, true)
		c.draw_line(from, to, Color(or_.lightened(0.4), 0.85), SWEEP["width"] * 0.6, true)
	for r in rais:
		if r["burst"] >= 0.0:
			var u: float = r["burst"] / 0.3
			c.draw_line(r["pos"] + Vector2(0, -160.0 * (1.0 - u)), r["pos"], Color(or_, 0.7 * (1.0 - u)), 8.0, true)
	if strike_flash >= 0.0:
		var u := strike_flash / 0.3
		for p in pillars:
			c.draw_rect(Rect2(p + Vector2(-PILLAR["radius"] * 0.5, -220.0), Vector2(PILLAR["radius"], 220.0)), Color(verre, 0.5 * (1.0 - u)))


## Endormie : la chrysalide entière, dans la soie.
static func draw_sleeper(a: Node2D) -> void:
	Art_.draw(a, a.center + Vector2(0, 20.0), Art_.HEIGHT * 1.0, {"t": a.t, "pose": 0})


## Vaincue : la coque vide, éclats de verre posés dans la soie.
static func draw_victory(a: Node2D) -> void:
	var c: Vector2 = a.center
	for i in 9:
		var p: Vector2 = c + Vector2.from_angle(TAU * i / 9.0 + 0.3) * (60.0 + 25.0 * (i % 3))
		D.shard(a, Transform2D.IDENTITY, p, 7.0 + 2.0 * (i % 3), i * 1.7, 1, 0.6)
