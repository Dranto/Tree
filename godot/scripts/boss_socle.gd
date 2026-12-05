## Le Socle, vraie forme de l'Ancien pétrifié, gardien de l'étage III « La nappe » (jalon 15, V3) : la
## roche-mère elle-même, dont on ne voit que le visage immense au fond de la chambre et deux grandes mains.
##
## Le visage affleure au nord de la chambre (c'est lui qu'on frappe) ; les mains de pierre sortent de la
## dalle et frappent. Ses épaules affleurent dès la phase 3 : deux îlots de roche (Maree.raise), seuls
## abris quand la marée est haute et que son séisme court dans l'eau.
##
## Cinq phases (100–80–60–40–20–0 % de sa vie). Chaque geste en trois temps (charte § 7) : l'annonce
## (Art.telegraph, la main se lève), la frappe sur un temps de la musique (loop_snap), le retour (la
## main retombe, la poussière). Ses attaques :
##   - poings   (la foulée exaltée de l'Ancien) : les mains frappent tour à tour en cercles, chacune sous
##                le joueur, sur les temps de la musique (trois coups, jusqu'à six en phase 5) ;
##   - balayage : une main balaie le devant de la chambre (cône depuis son épaule) ;
##   - eboulis  : la voûte lâche des pierres dans des cercles autour du joueur ;
##   - saisie   (dès la phase 2) : une main ouverte plane au-dessus du joueur, le suit, puis se referme ;
##   - seisme   (dès la phase 3) : les deux poings frappent la dalle, l'onde court dans l'eau : tout ce
##                qui est dans l'eau est touché (monter sur un îlot, sur ses épaules, ou l'esquiver) ;
##   - dalle    (dès la phase 4) : la dalle se soulève en lames de pierre du visage vers le joueur ;
##   - fente    (phase 5) : il se lève, l'étage se fend : des failles traversent la chambre, une par temps.
## Par-dessus, les percussions de la musique font tomber des gravats de la voûte, de plus en plus serrés.
## Sa mort : le visage se fend, les mains retombent et s'enfoncent ; à sa place, une source sur la roche.
##
## Pas d'équilibrage (jalon 15) : vie liée au niveau comme les exaltés (level_hp_mult), écarts à noter.
## Le socle (vie, phases, états, mort, interface d'ennemi) est dans boss_base.gd.
extends BossBase

const Art_ = preload("res://scripts/creature_art/descente/_socle.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const BodyCache = preload("res://scripts/boss_body_cache.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

const PHASE_LIMITS := [0.8, 0.6, 0.4, 0.2]
const BASE_HP := 980.0
const HP_PER_LEVEL := 280.0
const PHASES := {
	1: {"gap": 1.2, "order": ["poings", "eboulis", "balayage", "poings"], "steps": 3, "stones": 4, "drums": []},
	2: {"gap": 1.05, "order": ["saisie", "poings", "eboulis", "balayage", "poings"], "steps": 4, "stones": 5, "drums": ["tom"]},
	3: {"gap": 0.95, "order": ["seisme", "poings", "saisie", "balayage", "eboulis", "poings"], "steps": 4, "stones": 6, "drums": ["tom", "caisse"]},
	4: {"gap": 0.85, "order": ["dalle", "poings", "seisme", "saisie", "balayage", "dalle", "poings"], "steps": 5, "stones": 6, "drums": ["tom", "caisse", "kick"], "blades": 3},
	5: {"gap": 0.75, "order": ["fente", "poings", "dalle", "seisme", "saisie", "fente", "poings"], "steps": 6, "stones": 7, "drums": ["tom", "caisse", "kick"], "blades": 5, "rifts": 3},
}
const ANNOUNCE := {"poings": [1.4, 2.0], "balayage": [1.3, 1.0], "eboulis": [1.2, 1.0], "saisie": [1.5, 1.0], "seisme": [2.2, 2.0], "dalle": [1.4, 1.0], "fente": [1.8, 2.0]}
const RECOVER := 0.5
const FIST := {"radius": 96.0, "damage": 22.0, "next": 0.7}
const SWEEP := {"radius": 560.0, "opening": 1.7, "damage": 20.0}
const STONES := {"radius": 56.0, "spread": 200.0, "damage": 16.0}
const GRAB := {"radius": 92.0, "damage": 26.0, "follow": 0.6, "speed": 260.0}
const QUAKE := {"damage": 20.0}
const BLADE := {"width": 58.0, "length": 640.0, "spread": 0.32, "damage": 22.0}
const RIFT := {"width": 56.0, "damage": 24.0, "linger": 2.2, "between": 1.0}
const PEBBLE := {"radius": 30.0, "fuse_beats": 2.0, "damage": 6.0, "near": 40.0, "far": 210.0, "max": 10}
const DRUMS := {"kick": "x..x..x.x..x..x.", "caisse": "....x.......x..x", "tom": "...........x.xx."}
const FLASH := 0.35
## Le visage est au fond de la chambre : à cette part du rayon, au nord du centre.
const FACE_BACK := 0.42
## Mains au repos et épaules (îlots dès la phase 3), en px autour du visage.
const HAND_HOME := Vector2(360.0, 90.0)
const SHOULDER := Vector2(205.0, 175.0)
const SHOULDER_R := 70.0

var attack := ""
var stage := ""
var timer := 0.0
var stage_time := 1.0
var gap := 1.4
var cycle := 0
var aim := Vector2.DOWN
var circles: Array = []
var lines: Array = []
## Main qui frappe (0 gauche, 1 droite) ; pas qui restent (poings) ; failles à ouvrir (fente).
var hand_i := 0
var steps_left := 0
## Mains : {pos, lift, fist} ; « pos » en coordonnées monde (poignet au sol).
var hands: Array = []
var rifts: Array = []
var open_rifts: Array = []
var _rifts_left := 0
var _rift_timer := 0.0
var pebbles: Array = []
var _drum_step := -1
var _rng := RandomNumberGenerator.new()
var strike_flash := -1.0
var flash_kind := ""
var flash_lines: Array = []
var flash_circles: Array = []
var flash_cone := {}
var shoulders_up := false
## Montée du visage en phase 5 (0 → 1).
var rise := 0.0
## Coups de poing portés (lu par les tests).
var fists := 0
var quakes := 0
var no_root := true


func _setup() -> void:
	body_radius = 110.0
	cover = Vector2(1.6, 1.6)
	intro_time = 1.8
	death_time = 2.6
	base_hp = BASE_HP
	hp_per_level = HP_PER_LEVEL
	damage_per_level = 0.03
	contact_damage = 18.0
	phase_limits = PHASE_LIMITS
	color = Color("3a4246")
	_rng.seed = 7331


func _ready() -> void:
	# Le visage au fond de la chambre, pas au centre.
	position = arena.center + Vector2(0, -arena.radius * FACE_BACK)
	super._ready()
	for s in [-1.0, 1.0]:
		hands.append({"pos": home(s), "lift": 0.0, "fist": false, "from": home(s)})


func _exit_tree() -> void:
	if main != null and main.get("moments") != null and is_instance_valid(main.moments):
		main.moments.frame_bias = Vector2.ZERO
	_lower_shoulders()
	super._exit_tree()


func home(side: float) -> Vector2:
	return anchor + Vector2(side * HAND_HOME.x, HAND_HOME.y)


func shoulder(side: float) -> Vector2:
	return anchor + Vector2(side * SHOULDER.x, SHOULDER.y)


func _raise_shoulders() -> void:
	if shoulders_up:
		return
	shoulders_up = true
	Maree.raise("socle_g", shoulder(-1.0), SHOULDER_R)
	Maree.raise("socle_d", shoulder(1.0), SHOULDER_R)
	main.fx.shake(6.0)
	for s in [-1.0, 1.0]:
		main.fx.ring(shoulder(s), 20.0, SHOULDER_R * 1.6, 0.6, Color(D.c(3, "roche_reflet"), 0.9), 6.0)
		Maree.ripple(shoulder(s), 1.4)


func _lower_shoulders() -> void:
	if shoulders_up:
		shoulders_up = false
		Maree.drop("socle_g")
		Maree.drop("socle_d")


func _exalt_color() -> Color:
	return Art.bc("braise")


func _charge_color() -> Color:
	return D.c(3, "roche_reflet")


## Vrai si pos est dans l'eau (sans étage III monté : partout).
func wet(pos: Vector2) -> bool:
	return Maree.law() == null or Maree.flooded(pos)


# --- Pas de jeu ---

func _projectiles_step(delta: float) -> void:
	if strike_flash >= 0.0:
		strike_flash += delta
		if strike_flash > FLASH:
			strike_flash = -1.0
			flash_kind = ""
	_hands_step(delta)
	_rifts_step(delta)
	_pebbles_step(delta)
	if phase >= 5:
		rise = minf(1.0, rise + delta / 1.5)


## Les mains vont vers leur cible pendant l'annonce, retombent au retour, reviennent au repos ensuite.
func _hands_step(delta: float) -> void:
	for i in hands.size():
		var h: Dictionary = hands[i]
		var side := -1.0 if i == 0 else 1.0
		var want: Vector2 = home(side)
		var lift := 0.0
		var fist := false
		var active := attack != "" and _hand_of_attack() == i
		if active:
			match attack:
				"poings":
					want = circles[0] if not circles.is_empty() else want
					lift = 0.75 * Anim.ease_out(_announce_k()) if stage == "annonce" else 0.0
					fist = true
				"saisie":
					want = circles[0] if not circles.is_empty() else want
					lift = 0.8 if stage == "annonce" else 0.0
				"balayage":
					var a := aim.angle() + side * SWEEP["opening"] * 0.5 * (1.0 - 2.0 * _announce_k()) if stage == "annonce" else aim.angle() - side * SWEEP["opening"] * 0.5
					want = anchor + Vector2.from_angle(a) * 300.0
					lift = 0.3
		if attack == "seisme" or attack == "fente":
			lift = Anim.ease_out(_announce_k()) * 1.1 if stage == "annonce" else 0.0
			fist = true
		if phase >= 5 and attack == "":
			lift = 0.3 + 0.1 * sin(t * 2.0 + i)
			fist = true
		var speed := 900.0 if active and attack == "poings" else 520.0
		if active and attack == "saisie" and stage == "annonce":
			speed = GRAB["speed"] * 2.0
		h["pos"] = (h["pos"] as Vector2).move_toward(want, speed * delta)
		h["lift"] = move_toward(float(h["lift"]), lift, delta * (6.0 if lift < float(h["lift"]) else 2.5))
		h["fist"] = fist


## Main qui porte l'attaque en cours (-1 : les deux).
func _hand_of_attack() -> int:
	match attack:
		"poings", "saisie", "balayage":
			return hand_i
	return -1


func _fight_step(delta: float) -> void:
	var cad := cadence()
	if phase >= 3:
		_raise_shoulders()
	if attack == "":
		var wanted := phase_for(hp / max_hp)
		if wanted > phase:
			_enter_phase(wanted)
			return
		gap -= delta * cad
		if gap <= 0.0:
			var order: Array = PHASES[phase]["order"]
			_begin(order[cycle % order.size()])
			cycle += 1
		return
	timer -= delta * cad
	match stage:
		"annonce":
			if attack == "saisie" and timer > stage_time * (1.0 - GRAB["follow"]) and not circles.is_empty():
				# La main ouverte suit le joueur, puis se verrouille.
				circles[0] = _in_arena((circles[0] as Vector2).move_toward(main.player.position, GRAB["speed"] * delta), GRAB["radius"] * 0.4)
			if attack == "balayage" and timer > stage_time * 0.5:
				_aim_at_player()
			if timer <= 0.0:
				_strike()
		"retour":
			if timer <= 0.0:
				_end_attack()


func _aim_at_player() -> void:
	var to: Vector2 = main.player.position - anchor
	if to.length() > 1.0:
		aim = to.normalized()


func _hurt_player(amount: float) -> void:
	var p = main.player
	if p.invuln > 0.0 or p.hp <= 0.0:
		return
	p.take_hit(amount, self)


func _set_timer(v: float) -> void:
	timer = v
	stage_time = v


func _in_arena(p: Vector2, margin: float) -> Vector2:
	var to: Vector2 = p - arena.center
	return arena.center + to.limit_length(maxf(40.0, arena.radius - margin))


## Durée d'un temps : celui du morceau du gardien (boss_sync.gd) quand il joue, sinon la boucle de 0,75 s.
func beat_s() -> float:
	return beat_len() if sync != null and sync.running else LOOP_BEAT


## Temps écoulés (fractionnaire) sur la même grille que beat_s() : les gouttes des percussions et le
## test des poings s'y calent.
func beat_pos() -> float:
	return beats_now() if sync != null and sync.running else loop_time() / LOOP_BEAT


# --- Attaques ---

func _begin(kind: String) -> void:
	var cfg: Dictionary = PHASES[phase]
	attack = kind
	stage = "annonce"
	_aim_at_player()
	Sfx.play("annonce", anchor)
	var ann: Array = ANNOUNCE[kind]
	_set_timer(loop_snap(float(ann[0]), float(ann[1])))
	var p: Vector2 = main.player.position
	hand_i = 0 if p.x < anchor.x else 1
	match kind:
		"poings":
			exalted_attacks += 1
			steps_left = int(cfg["steps"])
			circles = [_in_arena(p, FIST["radius"] * 0.4)]
		"saisie":
			circles = [_in_arena(p, GRAB["radius"] * 0.4)]
		"eboulis":
			circles = [_in_arena(p, STONES["radius"] * 0.5)]
			var n := int(cfg["stones"])
			for i in n - 1:
				var at := p + Vector2.from_angle(TAU * i / float(n - 1) + _rng.randf() * 0.5) * _rng.randf_range(0.6, 1.0) * STONES["spread"]
				circles.append(_in_arena(at, STONES["radius"] * 0.5))
		"dalle":
			lines = []
			var n := int(cfg.get("blades", 3))
			for i in n:
				lines.append(Vector2.from_angle(aim.angle() + (i - (n - 1) / 2.0) * BLADE["spread"]))
		"fente":
			rifts = []
			for i in int(cfg.get("rifts", 3)):
				var through: Vector2 = p if i == 0 else arena.center + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, arena.radius * 0.6)
				rifts.append(_chord(through, Vector2.from_angle(_rng.randf_range(0.2, PI - 0.2))))


func _chord(through: Vector2, dir: Vector2) -> Dictionary:
	var r: float = arena.radius
	var o: Vector2 = through - arena.center
	var b := o.dot(dir)
	var s := sqrt(maxf(0.0, b * b - (o.dot(o) - r * r)))
	return {"a": through + dir * (-b - s), "b": through + dir * (-b + s)}


func _strike() -> void:
	var p = main.player
	var hit_r: float = p.radius * 0.5
	flash_kind = attack
	flash_lines = lines.duplicate()
	flash_circles = circles.duplicate()
	strike_flash = 0.0
	match attack:
		"poings":
			_fist_step(p, hit_r)
			return
		"saisie":
			var c: Vector2 = circles[0]
			if p.position.distance_to(c) < GRAB["radius"] + hit_r:
				_hurt_player(GRAB["damage"] * damage_scale)
			main.fx.ring(c, GRAB["radius"], 10.0, 0.3, Color(D.c(3, "roche_reflet"), 0.9), 5.0)
			main.fx.shake(4.0)
		"balayage":
			flash_cone = _cone()
			var to: Vector2 = p.position - anchor
			if to.length() < SWEEP["radius"] + hit_r and absf(angle_difference(aim.angle(), to.angle())) < SWEEP["opening"] * 0.5:
				_hurt_player(SWEEP["damage"] * damage_scale)
			main.fx.shake(4.0)
		"eboulis":
			for c in circles:
				if p.position.distance_to(c) < STONES["radius"] + hit_r:
					_hurt_player(STONES["damage"] * damage_scale)
					break
			for c in circles:
				Maree.ripple(c, 0.8)
				main.fx.ring(c, 8.0, STONES["radius"], 0.3, Color(D.c(3, "roche_reflet"), 0.8), 4.0)
			main.fx.shake(3.0)
		"seisme":
			quakes += 1
			if wet(p.position):
				_hurt_player(QUAKE["damage"] * damage_scale)
			for s in [-1.0, 1.0]:
				Maree.ripple(home(s), 2.0)
			Maree.ripple(p.position, 1.5)
			main.fx.ring(anchor, radius, arena.radius * 2.0, 0.9, Color(D.c(3, "eau_reflet"), 0.8), 10.0)
			main.fx.shake(10.0)
		"dalle":
			for d in lines:
				if _in_line(p.position, anchor, d, BLADE["width"], BLADE["length"], hit_r):
					_hurt_player(BLADE["damage"] * damage_scale)
					break
			main.fx.shake(5.0)
		"fente":
			_rifts_left = rifts.size()
			_rift_timer = 0.0
			main.fx.shake(6.0)
	_recover()


## Un coup de poing : la main tombe dans le cercle ; s'il en reste, l'autre main vise le joueur et
## tombe sur le temps suivant.
func _fist_step(p, hit_r: float) -> void:
	var c: Vector2 = circles[0]
	fists += 1
	if p.position.distance_to(c) < FIST["radius"] + hit_r:
		_hurt_player(FIST["damage"] * damage_scale)
	hands[hand_i]["pos"] = c
	hands[hand_i]["lift"] = 0.0
	Maree.ripple(c, 1.3)
	main.fx.ring(c, 14.0, FIST["radius"] * 1.2, 0.35, Color(D.c(3, "roche_reflet"), 0.85), 6.0)
	main.fx.shake(5.0)
	steps_left -= 1
	if steps_left > 0:
		hand_i = 1 - hand_i
		circles = [_in_arena(p.position, FIST["radius"] * 0.4)]
		_set_timer(loop_snap(FIST["next"]))
		return
	_recover()


func _recover() -> void:
	stage = "retour"
	_set_timer(RECOVER)


func _end_attack() -> void:
	attack = ""
	stage = ""
	circles = []
	lines = []
	steps_left = 0
	gap = PHASES[phase]["gap"]


func _enter_phase(n: int) -> void:
	phase = n
	transition = loop_snap(1.4, 4.0)
	cycle = 0
	gap = 0.3
	main.fx.ring(anchor, radius, 560.0, 0.8, Color(D.c(3, "roche_reflet"), 0.9), 8.0)
	main.fx.shake(6.0 if n < 5 else 11.0)
	if n >= 3:
		_raise_shoulders()


func _cone() -> Dictionary:
	return {"type": "cone", "centre": anchor, "rayon": SWEEP["radius"], "ouverture": SWEEP["opening"], "direction": aim.angle()}


# --- Failles, gravats ---

func _rifts_step(delta: float) -> void:
	for r in open_rifts:
		r["age"] += delta
	open_rifts = open_rifts.filter(func(r): return r["age"] < RIFT["linger"])
	if _rifts_left <= 0:
		return
	_rift_timer -= delta
	if _rift_timer > 0.0:
		return
	# Une faille s'ouvre par temps.
	var r: Dictionary = rifts[rifts.size() - _rifts_left]
	_rifts_left -= 1
	_rift_timer = loop_snap(RIFT["between"] * beat_s())
	var p = main.player
	if _in_seg(p.position, r["a"], r["b"], RIFT["width"], p.radius * 0.5):
		_hurt_player(RIFT["damage"] * damage_scale)
	open_rifts.append({"a": r["a"], "b": r["b"], "age": 0.0})
	main.fx.shake(5.0)
	if _rifts_left <= 0:
		rifts = []


func _pebbles_step(delta: float) -> void:
	for d in pebbles:
		d["fuse"] -= delta
		if d["fuse"] <= 0.0 and not d.get("done", false):
			d["done"] = true
			var p = main.player
			if p.position.distance_to(d["pos"]) < PEBBLE["radius"] + p.radius * 0.5:
				_hurt_player(PEBBLE["damage"] * damage_scale)
			Maree.ripple(d["pos"], 0.5)
	pebbles = pebbles.filter(func(d): return d["fuse"] > -0.25)
	if dead or intro > 0.0 or transition > 0.0:
		return
	var kinds: Array = PHASES[phase]["drums"]
	if kinds.is_empty():
		return
	var step := int(floor(beat_pos() * 4.0))
	if step == _drum_step:
		return
	var was := _drum_step
	_drum_step = step
	if was < 0:
		return
	var s := step % 16
	for k in kinds:
		if str(DRUMS[k])[s] == "x" and pebbles.size() < PEBBLE["max"]:
			var at: Vector2 = main.player.position + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(PEBBLE["near"], PEBBLE["far"])
			var fuse := PEBBLE["fuse_beats"] * beat_s()
			pebbles.append({"pos": _in_arena(at, PEBBLE["radius"]), "fuse": fuse, "total": fuse})
			break


static func _in_line(pos: Vector2, from: Vector2, d: Vector2, w: float, len: float, margin: float) -> bool:
	var to := pos - from
	var along := to.dot(d)
	if along < 0.0 or along > len + margin:
		return false
	return absf(to.dot(d.orthogonal())) < w * 0.5 + margin


static func _in_seg(pos: Vector2, a: Vector2, b: Vector2, w: float, margin: float) -> bool:
	var q := Geometry2D.get_closest_point_to_segment(pos, a, b)
	return pos.distance_to(q) < w * 0.5 + margin


func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best := INF
	if stage == "annonce":
		match attack:
			"poings":
				if pos.distance_to(circles[0]) < FIST["radius"] + margin:
					best = timer
			"saisie":
				if pos.distance_to(circles[0]) < GRAB["radius"] + margin + 40.0:
					best = timer
			"eboulis":
				for c in circles:
					if pos.distance_to(c) < STONES["radius"] + margin:
						best = minf(best, timer)
			"balayage":
				var to := pos - anchor
				if to.length() < SWEEP["radius"] + margin and absf(angle_difference(aim.angle(), to.angle())) < SWEEP["opening"] * 0.5 + 0.2:
					best = timer
			"seisme":
				if wet(pos):
					best = timer
			"dalle":
				for d in lines:
					if _in_line(pos, anchor, d, BLADE["width"], BLADE["length"], margin):
						best = minf(best, timer)
			"fente":
				for r in rifts:
					if _in_seg(pos, r["a"], r["b"], RIFT["width"], margin):
						best = minf(best, timer)
	if _rifts_left > 0:
		for i in range(rifts.size() - _rifts_left, rifts.size()):
			var r: Dictionary = rifts[i]
			if _in_seg(pos, r["a"], r["b"], RIFT["width"], margin):
				best = minf(best, _rift_timer)
	for d in pebbles:
		if not d.get("done", false) and pos.distance_to(d["pos"]) < PEBBLE["radius"] + margin:
			best = minf(best, d["fuse"])
	if pos.distance_to(anchor) < radius + margin + 20.0:
		best = 0.0
	return best


func _clear_attacks() -> void:
	attack = ""
	stage = ""
	circles = []
	lines = []
	rifts = []
	pebbles = []
	_rifts_left = 0
	steps_left = 0
	strike_flash = -1.0
	_lower_shoulders()


## Le robot se tient devant le visage, à distance moyenne.
func bot_ring(arena_radius: float) -> float:
	return minf(260.0, arena_radius - 80.0)


# --- Dessin ---

## Le cadre se lève quand le héros est devant lui (au sud) : sa cime (ou son visage) reste à l'écran.
## Dessin seul : la caméra suit toujours le héros.
const FRAME_LIFT := 150.0


func _process(delta: float) -> void:
	super._process(delta)
	if main == null or main.get("moments") == null or main.player == null:
		return
	var u := clampf((main.player.position.y - anchor.y) / 420.0, 0.0, 1.0)
	if dead:
		u *= 1.0 - clampf(dying / maxf(death_time, 0.01), 0.0, 1.0)
	main.moments.frame_bias = Vector2(0, -FRAME_LIFT * u)

#
# Dessin de la planche D (creature_art/descente/_socle.gd), plus grand qu'en planche : la dalle et le
# visage cuits par pose (boss_body_cache.gd), les mains dessinées en direct là où elles sont (elles
# bougent sans cesse), les épaules en îlots de roche. Gestes en trois temps : la main se lève pendant
# l'annonce, tombe sur la frappe (poussière, rides), retombe à plat au retour.

const ART_H := 200.0

var _cache


func _announce_k() -> float:
	if stage != "annonce" or stage_time <= 0.0:
		return 0.0
	return clampf(1.0 - timer / stage_time, 0.0, 1.0)


func art_pose() -> int:
	if phase >= 5:
		return 2
	if stage != "" or hit_flash > 0.0:
		return 1
	return 0


func _draw() -> void:
	var die := clampf(dying / death_time, 0.0, 1.0) if dead else 0.0
	modulate.a = 1.0 - Anim.ease_in(clampf((die - 0.7) / 0.3, 0.0, 1.0))
	var wake := 1.0 - clampf(intro / intro_time, 0.0, 1.0) if intro_time > 0.0 else 1.0
	var sink := (1.0 - Anim.ease_out(wake)) * 60.0 + die * 50.0
	var feet := Vector2(0, radius * 0.4 + sink - rise * 40.0)
	var b := sin(t * TAU / 5.0) * (0.0 if dead else 1.0)
	var swell := 0.04 * charge_energy() * charge_pulse() + 0.07 * charge_overflow()
	var squat := 0.0
	if attack in ["seisme", "fente"] and stage == "annonce":
		squat = 0.05 * Anim.ease_in(_announce_k())
	var xf := Transform2D(0.0, Vector2(1.0 + 0.006 * b + squat, 1.0 + 0.01 * b - squat + 0.06 * rise) * (1.0 + swell), 0.0, charge_jitter())
	draw_exalt_aura(self, feet + Vector2(0, -ART_H * 0.5), ART_H * 0.9)
	if shoulders_up:
		for s in [-1.0, 1.0]:
			_draw_shoulder(shoulder(s) - anchor, s)
	if _cache == null:
		_cache = BodyCache.new(self, Rect2(Vector2(-1.75, -1.3) * ART_H, Vector2(3.5, 1.6) * ART_H), func(ci, p): Art_.draw(ci, Vector2.ZERO, ART_H, p))
	var pose := {"t": t, "pose": art_pose(), "hands": false, "hit": 1.0 if hit_flash > 0.0 else 0.0, "poison": poison_time > 0.0}
	_cache.paint(self, Art_, ART_H, feet, pose, xf, frozen or BodyCache.headless())
	_sink = sink
	if _hands_layer == null:
		_hands_layer = HandsLayer.new()
		_hands_layer.boss = self
		add_child(_hands_layer)
	_hands_layer.queue_redraw()
	if rise > 0.0 and not dead:
		# Phase 5 : il se lève, les éclats de la dalle flottent autour du visage.
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var fxf := Ink.frame(feet, ART_H, false)
		for k in 10:
			var p := Vector2(rng.randf_range(-150, 150), rng.randf_range(-170, -100) * rise)
			D.rock(self, fxf, p + Vector2(0, 3.0 * sin(t * 1.5 + k)), rng.randf_range(3, 8), rng.randf_range(3, 6), k, Art_.stone(1.0), 1.2)


## Signe brûlé de l'Ancien (descente_traces.gd) : au front du visage de pierre.
func brand_point() -> Vector2:
	return Vector2(0, radius * 0.4 + _sink - rise * 40.0 - ART_H * 0.78)


func brand_size() -> float:
	return 15.0


var _sink := 0.0
var _hands_layer


## Les mains, sur leur propre calque : une main levée au-dessus du héros devient transparente pour qu'il
## reste visible dessous (le cercle annoncé aussi).
class HandsLayer extends Node2D:
	var boss

	func _draw() -> void:
		boss.draw_hands(self)


func draw_hands(c: CanvasItem) -> void:
	var rage := 1.0 if phase >= 5 else 0.0
	var p: Vector2 = main.player.position if main != null and main.player != null else Vector2.INF
	var veil := 0.0
	for i in hands.size():
		var h: Dictionary = hands[i]
		if float(h["lift"]) > 0.2 and p.distance_to(h["pos"]) < 150.0:
			veil = maxf(veil, float(h["lift"]))
	c.modulate.a = lerpf(1.0, 0.5, clampf(veil, 0.0, 1.0))
	for i in hands.size():
		var h: Dictionary = hands[i]
		var at: Vector2 = (h["pos"] as Vector2) - anchor + Vector2(0, _sink)
		Art_.hand(c, at, ART_H, -1.0 if i == 0 else 1.0, float(h["lift"]), bool(h["fist"]), rage, t + i)


## Épaule affleurante (îlot de roche), en coordonnées locales.
func _draw_shoulder(at: Vector2, side: float) -> void:
	var xf := Ink.frame(at, ART_H, side < 0.0)
	var st := Art_.stone(1.0 if phase >= 5 else 0.0)
	var r := SHOULDER_R / (ART_H / 100.0)
	D.rock(self, xf, Vector2(0, 0), r * 1.1, r * 0.55, 0.3 * side, st, 2.4)
	D.rock(self, xf, Vector2(-r * 0.3, -r * 0.18), r * 0.6, r * 0.32, 1.1, st, 1.6)
	Ink.brush(self, xf, PackedVector2Array([Vector2(-r * 0.7, -r * 0.1), Vector2(0, -r * 0.3), Vector2(r * 0.6, -r * 0.05)]), 1.4, D.c(3, "roche_reflet"))


func draw_marks(c: CanvasItem) -> void:
	var k := _announce_k()
	if stage == "annonce":
		match attack:
			"poings":
				for p in circles:
					Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": FIST["radius"]}, k, -1.0, t)
					c.draw_colored_polygon(Art.ellipse(p, FIST["radius"] * 0.55 * k + 1.0, FIST["radius"] * 0.3 * k + 1.0, 16), Color(Art.c("ombre"), 0.55))
			"saisie":
				for p in circles:
					Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": GRAB["radius"]}, k, -1.0, t)
			"balayage":
				Art.telegraph(c, _cone(), k, -1.0, t)
			"eboulis":
				for p in circles:
					Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": STONES["radius"]}, k, -1.0, t)
			"seisme":
				# Tout ce qui est dans l'eau tremble : la chambre entière, le contour bat.
				Art.telegraph(c, {"type": "cercle", "centre": arena.center, "rayon": arena.radius}, k * 0.35, -1.0, t)
				for s in [-1.0, 1.0]:
					if shoulders_up:
						c.draw_arc(shoulder(s), SHOULDER_R + 6.0, 0.0, TAU, 32, Color(D.c(3, "roche_reflet"), 0.4 + 0.5 * k), 3.0, true)
			"dalle":
				for d in lines:
					Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.7, "a": anchor + d * BLADE["length"], "largeur": BLADE["width"]}, k, -1.0, t)
			"fente":
				for r in rifts:
					Art.telegraph(c, {"type": "ligne", "de": r["a"], "a": r["b"], "largeur": RIFT["width"]}, k, -1.0, t)
	if _rifts_left > 0:
		for i in range(rifts.size() - _rifts_left, rifts.size()):
			var r: Dictionary = rifts[i]
			Art.telegraph(c, {"type": "ligne", "de": r["a"], "a": r["b"], "largeur": RIFT["width"]}, 0.85, -1.0, t)
	for d in pebbles:
		if d.get("done", false):
			Art.telegraph(c, {"type": "cercle", "centre": d["pos"], "rayon": PEBBLE["radius"]}, 1.0, clampf(-d["fuse"] / 0.25, 0.0, 1.0), t)
		else:
			Art.telegraph(c, {"type": "cercle", "centre": d["pos"], "rayon": PEBBLE["radius"]}, maxf(0.08, 1.0 - d["fuse"] / d["total"]), -1.0, t)
	for r in open_rifts:
		_draw_rift(c, r["a"], r["b"], 1.0 - r["age"] / RIFT["linger"])
	if strike_flash < 0.0:
		return
	var f := strike_flash / FLASH
	var rock := D.c(3, "roche")
	match flash_kind:
		"poings", "saisie":
			for p in flash_circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": FIST["radius"] if flash_kind == "poings" else GRAB["radius"]}, 1.0, f, t)
		"eboulis":
			for p in flash_circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": STONES["radius"]}, 1.0, f, t)
				Art.volume(c, Art.ellipse(p, 20.0, 14.0, 10), rock.lightened(0.1), 0.6)
		"balayage":
			if not flash_cone.is_empty():
				Art.telegraph(c, flash_cone, 1.0, f, t)
		"seisme":
			Art.telegraph(c, {"type": "cercle", "centre": arena.center, "rayon": arena.radius}, 1.0, 0.5 + 0.5 * f, t)
		"dalle":
			for d in flash_lines:
				Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.7, "a": anchor + d * BLADE["length"], "largeur": BLADE["width"]}, 1.0, f, t)
				for j in 8:
					var at: Vector2 = anchor + d * (radius + 40.0 + j * 70.0)
					var tip: Vector2 = at + Vector2(0, -42.0 * (1.0 - 0.6 * f))
					Art.safe_polygon(c, PackedVector2Array([at + Vector2(-12, 0), tip, at + Vector2(12, 0)]), rock.lightened(0.1 * (j % 2)))


func _draw_rift(c: CanvasItem, a: Vector2, b: Vector2, k: float) -> void:
	var d := b - a
	var n := d.normalized().orthogonal()
	var pts := PackedVector2Array()
	var steps := maxi(4, int(d.length() / 36.0))
	for i in steps + 1:
		var u := float(i) / steps
		pts.append(a.lerp(b, u) + n * 11.0 * sin(u * 41.0 + a.y * 0.01))
	c.draw_polyline(pts, Color(Art.bc("braise"), 0.35 * k), 16.0, true)
	c.draw_polyline(pts, Color(Ink.encre(), 0.95 * k), 7.0, true)
	c.draw_polyline(pts, Color(Art.bc("braise"), 0.85 * k), 2.5, true)


## Gravats qui tombent de la voûte : au-dessus des personnages.
func draw_overlay(c: CanvasItem) -> void:
	var rock := D.c(3, "roche")
	for d in pebbles:
		if d.get("done", false):
			continue
		var u: float = 1.0 - d["fuse"] / d["total"]
		var at: Vector2 = d["pos"] + Vector2(0, -260.0 * (1.0 - u))
		c.draw_circle(at, 4.0 + 4.0 * u, Ink.encre())
		c.draw_circle(at + Vector2(-0.8, -0.8), 2.8 + 3.2 * u, rock)


## Endormi : le visage aux yeux clos, les mains à plat (planche, pose repos), au fond de la chambre.
static func draw_sleeper(a: Node2D) -> void:
	var at: Vector2 = a.center + Vector2(0, -a.radius * FACE_BACK + 110.0 * 0.4)
	var cache = a.get_meta("socle_dort") if a.has_meta("socle_dort") else null
	if cache == null and not BodyCache.headless():
		cache = BodyCache.new(a, Rect2(Vector2(-1.75, -1.3) * ART_H, Vector2(3.5, 1.6) * ART_H), func(ci, p): Art_.draw(ci, Vector2.ZERO, ART_H, p))
		a.set_meta("socle_dort", cache)
	var pose := {"t": 0.0, "pose": 0, "layer": "body"}
	# Endormi, rien ne bouge : le corps cuit seul, sans couche en direct.
	var tex: Texture2D = cache.texture("dort", pose) if cache != null else null
	if tex != null:
		a.draw_set_transform_matrix(Transform2D.IDENTITY)
		cache.draw(a, at, tex)
	elif cache == null:
		a.draw_set_transform_matrix(Transform2D(0.0, at))
		Art_.draw(a, Vector2.ZERO, ART_H, pose)
		a.draw_set_transform_matrix(Transform2D.IDENTITY)


## Vaincu : la roche lavée, une source qui coule de la bouche ouverte.
static func draw_victory(a: Node2D) -> void:
	var c: Vector2 = a.center + Vector2(0, -a.radius * FACE_BACK + 40.0)
	a.draw_colored_polygon(Art.ellipse(c, 160.0, 50.0, 32), Color(D.c(3, "roche_ombre"), 0.8))
	a.draw_colored_polygon(Art.ellipse(c + Vector2(0, 40), 110.0, 34.0, 32), Color(D.c(3, "eau_clair"), 0.7))
	a.draw_arc(c + Vector2(0, 40), 80.0, 0.0, TAU, 32, Color(D.c(3, "eau_reflet"), 0.6), 2.0, true)
