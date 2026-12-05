## Le Harfang terré, vraie forme du Harfang de cendre, gardien de l'étage II « Les galeries » : il ne vole plus, il court et souffle sa cendre le long des couloirs ; en phase 5 il reprend son envol dans le puits.
##
## Cinq phases (80, 60, 40, 20 % de sa vie), chaque coup en trois temps sur la grille de la musique
## (forme_galeries.gd : annonce, geste, frappe) :
##   - souffle   : il se dresse, gonfle la poitrine (braise), souffle un cône de cendre vers le joueur ;
##   - griffes   : il martèle le sol de ses serres, cercle autour de lui qui repousse ;
##   - ruee      : la rasante exaltée du Harfang devenue course au sol : une ligne traverse l'arène sous
##                 le joueur (elle le suit, puis se fige au geste), il la parcourt sur le temps ; une à
##                 trois passes selon la phase, chaque passe laisse une traînée de cendre brûlante ;
##   - couloir   (dès la phase 2) : la cendre suit le chemin ouvert des galeries jusqu'au joueur
##                 (Murs.path) : les haies de racines levées l'arrêtent, celles qui s'ouvrent la laissent
##                 passer ; se cacher derrière une haie qui va tomber ne protège pas ;
##   - terrier   (dès la phase 3) : il plonge dans la terre (hors d'atteinte), un sillon file vers le
##                 joueur, se fige, il jaillit dessous ;
##   - phase 5, envol : il fuit vers le puits central et y reprend son envol ; l'arène suit (on le
##                 rejoint par le couloir) ; là, il plane dans la colonne de lumière (hors d'atteinte), plonge
##                 (piqué : posé quelques temps, il prend plus de dégâts) et rase le puits en lignes.
## Batterie : grosses caisses = bouffées de cendre autour de lui ; caisses claires = plumes brûlées en
## éventail ; charlestons = braises ; caisses douces (dès la phase 4) = plumes qui tombent du ciel autour
## du joueur. Chaque phase en joue plus.
## Dessin : creature_art/descente/_harfang_terre.gd (planche D), cuit en direct (live_bake.gd).
extends FormeGaleries

const Art_ = preload("res://scripts/creature_art/descente/_harfang_terre.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const LiveBake = preload("res://scripts/boss_art/live_bake.gd")
const TINT_SHADER = preload("res://shaders/sprite_tint.gdshader")

const BASE_HP := 820.0
const HP_PER_LEVEL := 250.0
## Taille du dessin en jeu (px) : plus grand que le Harfang de surface, ramassé au sol.
const H := 150.0

## Partition : par phase, des phrases de 16 temps ([temps, attaque]).
const SCORE := {
	1: [[[1, "souffle"], [6, "griffes"], [9, "ruee"]], [[1, "griffes"], [5, "souffle"], [11, "souffle"]]],
	2: [[[1, "souffle"], [7, "couloir"], [13, "griffes"]], [[1, "ruee"], [11, "souffle"]]],
	3: [[[1, "terrier"], [7, "souffle"], [12, "griffes"]], [[1, "ruee"], [12, "couloir"]], [[1, "couloir"], [7, "terrier"], [13, "souffle"]]],
	4: [[[1, "ruee"], [13, "souffle"]], [[1, "terrier"], [6, "couloir"], [12, "griffes"]], [[1, "souffle"], [5, "ruee"]]],
	5: [[[1, "pique"], [9, "rasante"]], [[1, "rasante"], [8, "pique"], [14, "plumes"]]],
}
## [annonce, geste, suite] en temps (la frappe tombe sur son temps).
const GESTE := {
	"souffle": [2.0, 1.0, 1.5], "griffes": [2.0, 1.0, 1.0], "ruee": [2.0, 1.0, 1.0],
	"couloir": [2.0, 1.0, 2.0], "terrier": [2.0, 1.0, 1.5],
	"pique": [2.0, 1.0, 3.0], "rasante": [2.0, 1.0, 1.0], "plumes": [1.0, 1.0, 1.0],
}
## Batterie : doubles croches de la mesure (0-15) par source, par phase.
const DRUMS := {
	1: {"kick": [0, 8], "caisse": [12]},
	2: {"kick": [0, 8], "caisse": [4, 12], "charleston": [2, 10]},
	3: {"kick": [0, 6, 8], "caisse": [4, 12], "charleston": [2, 6, 10, 14]},
	4: {"kick": [0, 6, 8, 14], "caisse": [4, 12], "charleston": [2, 6, 10, 14], "douce": [3, 11]},
	5: {"kick": [0, 8], "caisse": [4, 10, 12], "charleston": [0, 2, 4, 6, 8, 10, 12, 14], "douce": [3, 7, 11, 15]},
}
const SOUFFLE := {"rayon": 460.0, "ouverture": 0.75, "damage": 22.0, "embers": 7}
const GRIFFES := {"rayon": 210.0, "damage": 20.0, "push": 520.0}
const RUEE := {"largeur": 96.0, "damage": 24.0, "passes": {1: 1, 2: 2, 3: 2, 4: 3, 5: 2}, "next": 3.0}
const COULOIR := {"largeur": 84.0, "damage": 18.0, "linger": 1.5}
const TERRIER := {"rayon": 140.0, "damage": 26.0, "speed": 260.0}
const PIQUE := {"rayon": 130.0, "damage": 28.0, "landed_mult": 1.35}
const PLUMES := {"count": 6, "rayon": 46.0, "damage": 10.0}
const DRUM_DAMAGE := {"pouf": 6.0, "plume": 9.0, "braise": 5.0, "pluie": 8.0}

## Altitude du vol (px, phase 5) et son ombre ; position au sol visée (déplacements).
var altitude := 0.0
var goal := Vector2.ZERO
var speed := 0.0
var facing := 1.0
## Sillon du terrier (position), visible pendant qu'il est sous terre.
var furrow := Vector2.ZERO
var burrowed := false
var landed_beats := -1.0
var flight := false
var _fan := 0.0
var _body: Node2D
var _bake
var _pose_key := []


func _setup() -> void:
	body_radius = 64.0
	cover = Vector2(2.2, 3.4)
	intro_time = 2.0
	death_time = 2.2
	base_hp = BASE_HP
	hp_per_level = HP_PER_LEVEL
	contact_damage = 14.0
	phase_limits = [0.8, 0.6, 0.4, 0.2]
	color = D.c(2, "plume")
	_rng.seed = 6131


func _ready() -> void:
	super._ready()
	goal = anchor
	_body = Node2D.new()
	_body.name = "Corps"  # i18n: non
	var mat := ShaderMaterial.new()
	mat.shader = TINT_SHADER
	_body.material = mat
	_body.draw.connect(_draw_body)
	add_child(_body)
	if LiveBake.available():
		_bake = LiveBake.new(self, Rect2(-1.9 * H, -2.1 * H, 3.8 * H, 2.4 * H), func(ci):
			Art_.draw(ci, Vector2.ZERO, H, _art_opts()))
		_bake.rate = 18.0


func hidden() -> bool:
	return burrowed or (flight and landed_beats < 0.0 and altitude > 40.0)


func take_damage(amount: float, crit: bool, dot := false) -> void:
	if landed_beats >= 0.0 and not dot:
		amount *= PIQUE["landed_mult"]
	super.take_damage(amount, crit, dot)


# --- Déplacement ---

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or intro > 0.0:
		return
	if goal.distance_to(anchor) > 2.0 and speed > 0.0:
		var step := minf(speed * delta, goal.distance_to(anchor))
		var dir := (goal - anchor).normalized()
		anchor += dir * step
		if absf(dir.x) > 0.2:
			facing = signf(dir.x)
	position = anchor
	if flight:
		var want := 0.0 if landed_beats >= 0.0 else 170.0
		altitude = move_toward(altitude, want, delta * (900.0 if want < altitude else 320.0))
	if landed_beats >= 0.0 and beats_now() > landed_beats:
		landed_beats = -1.0
	var a = arena
	if a != null and a.get("travelling") == true:
		# Phase 5 : il gagne le puits ; le combat attend que le héros l'y rejoigne.
		goal = a.center
		speed = 420.0
		intro = maxf(intro, 0.0)


func _fight_step(delta: float) -> void:
	if arena.get("travelling") == true:
		return
	super._fight_step(delta)


func _move_to(at: Vector2, beats: float) -> void:
	goal = _inside(at, 70.0)
	speed = anchor.distance_to(goal) / maxf(0.05, beats * beat_len())


func _inside(p: Vector2, margin: float) -> Vector2:
	var to: Vector2 = p - arena.center
	var lim: float = arena.radius - margin
	return arena.center + to.limit_length(lim)


## Ligne qui traverse l'arène par « through », d'un bord à l'autre, dans la direction « dir ».
func _cross_line(through: Vector2, dir: Vector2) -> Array:
	var c: Vector2 = arena.center
	var r: float = arena.radius - 50.0
	var rel := through - c
	var b := rel.dot(dir)
	var cc := rel.length_squared() - r * r
	var disc := maxf(0.0, b * b - cc)
	var s := sqrt(disc)
	return [through + dir * (-b - s), through + dir * (-b + s)]


# --- Attaques ---

func _swap(kind: String) -> String:
	if kind == "couloir" and get_node_or_null("/root/Murs") == null:
		return "souffle"
	return kind


func _announce(kind: String) -> void:
	var p: Vector2 = main.player.position
	var g := _geste(kind)
	var lead := float(g[0]) + float(g[1])
	match kind:
		"souffle":
			var n := 2 if phase >= 4 else 1
			ad["cones"] = []
			for i in n:
				var dir := (p - anchor).angle() + (0.0 if n == 1 else (i - 0.5) * 0.9)
				var f := {"type": "cone", "centre": anchor, "direction": dir, "ouverture": SOUFFLE["ouverture"], "rayon": SOUFFLE["rayon"]}
				ad["cones"].append(hazard(f, strike_at, lead, SOUFFLE["damage"], 0.6))
		"griffes":
			ad["h"] = hazard({"type": "cercle", "centre": anchor, "rayon": GRIFFES["rayon"]}, strike_at, lead, GRIFFES["damage"], 0.3)
		"ruee", "rasante":
			ad["passes"] = int(RUEE["passes"].get(phase, 1))
			_aim_rush(lead)
		"couloir":
			var murs = get_node_or_null("/root/Murs")
			var pts := PackedVector2Array([anchor])
			if murs != null:
				pts.append_array(murs.path(anchor, p))
			else:
				pts.append(p)
			ad["h"] = hazard({"type": "chemin", "points": pts, "largeur": COULOIR["largeur"]}, strike_at, lead, COULOIR["damage"], COULOIR["linger"])
		"terrier":
			furrow = anchor
			ad["h"] = hazard({"type": "cercle", "centre": p, "rayon": TERRIER["rayon"]}, strike_at, lead, TERRIER["damage"], 0.3)
		"pique":
			ad["h"] = hazard({"type": "cercle", "centre": p, "rayon": PIQUE["rayon"]}, strike_at, lead, PIQUE["damage"], 0.3)
		"plumes":
			for i in PLUMES["count"]:
				var at := p + Vector2.from_angle(TAU * i / PLUMES["count"] + _rng.randf() * 0.5) * _rng.randf_range(40.0, 220.0)
				hazard({"type": "cercle", "centre": _inside(at, 30.0), "rayon": PLUMES["rayon"]}, strike_at + i * 0.25, lead + i * 0.25, PLUMES["damage"], 0.2)


## Ruée : la ligne passe sous le joueur ; elle le suit jusqu'au geste.
func _aim_rush(lead: float) -> void:
	var p: Vector2 = main.player.position
	var dir := (p - anchor).normalized() if p.distance_to(anchor) > 10.0 else Vector2.RIGHT
	var ends := _cross_line(p, dir)
	ad["from"] = ends[0]
	ad["to"] = ends[1]
	ad["h"] = hazard({"type": "ligne", "de": ends[0], "a": ends[1], "largeur": RUEE["largeur"]}, strike_at, lead, RUEE["damage"], 0.5)
	# Il se place au départ de la ligne pendant l'annonce.
	_move_to(ends[0], maxf(0.5, lead - 1.0))


func _gesture(kind: String) -> void:
	match kind:
		"terrier":
			burrowed = true
		"pique":
			altitude = 190.0


func _strike(kind: String) -> void:
	var p: Vector2 = main.player.position
	match kind:
		"souffle":
			for h in ad.get("cones", []):
				var f: Dictionary = h["forme"]
				for i in SOUFFLE["embers"]:
					var a: float = f["direction"] + (i / float(SOUFFLE["embers"] - 1) - 0.5) * f["ouverture"]
					shoot(anchor + Vector2.from_angle(a) * 60.0, Vector2.from_angle(a) * 420.0, "braise", DRUM_DAMAGE["braise"], 7.0, 1.0)
			main.fx.shake(0.25)
		"griffes":
			main.fx.ring(anchor, 40.0, GRIFFES["rayon"], 0.4, Color(D.c(2, "cendre"), 0.8), 6.0)
			if p.distance_to(anchor) < GRIFFES["rayon"] + 40.0 and main.player.dash_time <= 0.0:
				var out: Vector2 = (p - anchor).normalized() * 90.0
				main.player.position = _inside(p + out, 30.0)
			main.fx.shake(0.35)
		"ruee", "rasante":
			goal = ad["to"]
			speed = (ad["from"] as Vector2).distance_to(ad["to"]) / maxf(0.05, 0.7 * beat_len())
			if kind == "ruee":
				# Traînée de cendre brûlante le long de la course.
				hazard({"type": "ligne", "de": ad["from"], "a": ad["to"], "largeur": RUEE["largeur"] * 0.5}, beats_now() + 0.7, 0.4, RUEE["damage"] * 0.4, 1.5)
			ad["passes"] = int(ad.get("passes", 1)) - 1
			if ad["passes"] > 0:
				end_at = strike_at + RUEE["next"] + 0.5
			main.fx.shake(0.3)
		"couloir":
			var pts: PackedVector2Array = ad["h"]["forme"]["points"]
			for i in pts.size():
				main.fx.ring(pts[i], 10.0, COULOIR["largeur"], 0.5, Color(D.c(2, "cendre"), 0.7), 4.0)
		"terrier":
			burrowed = false
			anchor = _inside(ad["h"]["forme"]["centre"], 70.0)
			goal = anchor
			main.fx.shake(0.45)
			main.fx.ring(anchor, 30.0, TERRIER["rayon"] * 1.3, 0.5, Color(D.c(2, "argile"), 0.9), 7.0)
		"pique":
			anchor = _inside(ad["h"]["forme"]["centre"], 70.0)
			goal = anchor
			altitude = 0.0
			landed_beats = beats_now() + 2.5
			main.fx.shake(0.5)
			main.fx.ring(anchor, 30.0, PIQUE["rayon"] * 1.4, 0.5, Color(D.c(2, "cendre"), 0.9), 7.0)


func _attack_tick(kind: String, _delta: float, now: float) -> void:
	match kind:
		"ruee", "rasante":
			# Passe suivante : la ligne repart du bout atteint, vers le joueur.
			if stage == "suite" and int(ad.get("passes", 0)) > 0 and now >= strike_at + 0.9 and not ad.get("re", false):
				ad["re"] = true
				var nxt := strike_at + RUEE["next"]
				var p: Vector2 = main.player.position
				var dir := (p - anchor).normalized() if p.distance_to(anchor) > 10.0 else Vector2.LEFT
				var ends := _cross_line(p, dir)
				ad["from"] = ends[0]
				ad["to"] = ends[1]
				ad["h"] = hazard({"type": "ligne", "de": ends[0], "a": ends[1], "largeur": RUEE["largeur"]}, nxt, RUEE["next"] - 0.9, RUEE["damage"], 0.5)
				_move_to(ends[0], 1.0)
				ad["next_at"] = nxt
			if ad.get("re", false) and now >= float(ad.get("next_at", INF)):
				ad["re"] = false
				strike_at = float(ad["next_at"])
				ad["next_at"] = INF
				strikes.append(now)
				_strike(kind)
		"terrier":
			if burrowed:
				var target: Vector2 = ad["h"]["forme"]["centre"]
				furrow = furrow.move_toward(target, TERRIER["speed"] * get_physics_process_delta_time() * 2.0)
			elif stage == "annonce":
				# Le sillon suit le joueur jusqu'au geste.
				ad["h"]["forme"]["centre"] = _inside(main.player.position, 40.0)
		"pique":
			if stage == "annonce":
				ad["h"]["forme"]["centre"] = _inside(main.player.position, 40.0)
	if kind == "souffle" and stage == "annonce":
		for h in ad.get("cones", []):
			h["forme"]["centre"] = anchor


func _attack_end(_kind: String) -> void:
	burrowed = false
	if not flight:
		# Il revient vers le centre entre deux coups, sans jamais coller au joueur.
		var p: Vector2 = main.player.position
		var away: Vector2 = (arena.center - p)
		_move_to(arena.center + away.limit_length(120.0), 2.0)


func _on_phase(n: int) -> void:
	if n == 5:
		flight = true
		var map = main.etage_map
		var well: Dictionary = map.room("puits")
		if arena.has_method("travel") and not well.is_empty():
			arena.travel(well["pos"], float(well["r"]) - 40.0)
		goal = arena.center
		speed = 420.0
		rage = 0.0


# --- Batterie ---

func _drum(src: String, _beat: float) -> void:
	if hidden() and src != "douce":
		return
	var p: Vector2 = main.player.position
	match src:
		"kick":
			main.fx.ring(anchor, 30.0, 150.0, 0.35, Color(D.c(2, "cendre"), 0.6), 4.0)
			if p.distance_to(anchor) < 150.0 and main.player.dash_time <= 0.0:
				hurt(DRUM_DAMAGE["pouf"])
		"caisse":
			var n := 3 if phase < 3 else 5
			var base := (p - anchor).angle()
			for i in n:
				var a := base + (i - (n - 1) * 0.5) * 0.22
				shoot(anchor + Vector2.from_angle(a) * 50.0, Vector2.from_angle(a) * 380.0, "plume", DRUM_DAMAGE["plume"], 8.0, 2.0)
		"charleston":
			_fan += 0.7
			shoot(anchor, Vector2.from_angle(_fan) * 260.0, "braise", DRUM_DAMAGE["braise"], 5.0, 1.6)
		"douce":
			var at := p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(50.0, 140.0)
			hazard({"type": "cercle", "centre": _inside(at, 30.0), "rayon": 34.0}, beats_now() + 2.0, 2.0, DRUM_DAMAGE["pluie"], 0.2)


# --- Robots ---

func bot_ring(arena_radius: float) -> float:
	return minf(300.0, arena_radius - 80.0)


# --- Dessin ---

func redraw() -> void:
	super.redraw()
	if is_instance_valid(_body):
		_body.queue_redraw()


func _pose() -> int:
	if phase >= 5 or rage > 0.5:
		return 2
	if stage == "geste" or stage == "frappe" or (attack != "" and stage == "annonce" and attack in ["souffle", "griffes"]):
		return 1
	return 0


func _draw() -> void:
	# Ombre au sol (vol, terrier) ; le corps est dans le nœud « Corps ».
	if flight and altitude > 1.0:
		draw_circle(Vector2.ZERO, 70.0 * (1.0 - altitude / 600.0), Color(0, 0, 0, 0.25))
	if rage > 0.0:
		draw_circle(Vector2(0, -H * 0.4 - altitude), H * 0.55, Color(Art.bc("braise"), 0.07 * rage))


func _tint() -> Color:
	if dead:
		return Color(FletriArt.ash_color(), 1.0 - 0.72 * Anim.ease_out(clampf(dying / death_time * 1.4, 0.0, 1.0)))
	if hit_flash > 0.0:
		return Color(Art.c("danger_eclair"), 0.4)
	if poison_time > 0.0:
		return Color(Art.ec("poison"), 0.7)
	return Color.WHITE


func _draw_body() -> void:
	if burrowed:
		return
	var lift := Vector2(0, -altitude)
	var bob := sin(loop_clock * 6.0) * 3.0 if speed > 0.0 and goal.distance_to(anchor) > 4.0 else 0.0
	var key := [_pose(), facing < 0.0, flight and altitude > 20.0]
	if key != _pose_key:
		_pose_key = key
	if _bake != null:
		_bake.update(key, loop_clock)
		if _bake.ready:
			_bake.draw(_body, lift + Vector2(0, bob), _tint())
			return
	Art_.draw(_body, lift + Vector2(0, bob), H, _art_opts())


func _art_opts() -> Dictionary:
	return {"t": loop_clock, "pose": _pose(), "flip": facing < 0.0, "terrier": not (flight and altitude > 20.0)}


## Signe brûlé du Harfang (descente_traces.gd) : sur le plastron, qui suit le vol ; caché sous terre.
func brand_point() -> Vector2:
	if burrowed:
		return Vector2.INF
	return Vector2(0, -H * 0.36 - altitude)


func draw_marks(c: CanvasItem) -> void:
	draw_hazards(c)
	if burrowed:
		# Sillon : la terre se soulève là où il passe.
		var col := D.c(2, "argile")
		for i in 5:
			var off := Vector2.from_angle(i * 1.3 + loop_clock * 3.0) * 14.0
			c.draw_circle(furrow + off, 10.0 - i, col.darkened(0.2 * i))
		c.draw_arc(furrow, 28.0, 0.0, TAU, 20, Color(Art.c("contour"), 0.6), 2.0, true)
	if flight:
		# Colonne de lumière du puits : il y plane.
		c.draw_circle(arena.center, 90.0, Color(Art.etc("galeries", "lueur") if Art.ETAGES.has("galeries") else Color("ffd9a0"), 0.06))


func draw_overlay(c: CanvasItem) -> void:
	draw_shots(c)


static func draw_sleeper(a: Node2D) -> void:
	# Il couve dans son terrier : on ne voit que le dos de cendre et deux yeux de braise mi-clos.
	Art_.draw(a, a.center, H, {"t": a.t, "pose": 0})


static func draw_victory(a: Node2D) -> void:
	# Le terrier vide : plumes grises et une braise éteinte.
	var col := D.c(2, "cendre")
	for i in 9:
		var p: Vector2 = a.center + Vector2.from_angle(i * 0.7) * (30.0 + 9.0 * i)
		a.draw_line(p, p + Vector2.from_angle(i * 1.9) * 16.0, col, 2.0, true)
	a.draw_circle(a.center, 8.0, Art.bc("braise").darkened(0.5))
