## Le Buveur de nappe, vraie forme du Saule exsangue, gardien de l'étage III « La nappe » (jalon 15, V3) :
## le Saule descendu jusqu'à l'eau, aux racines basses et nombreuses qui pompent la nappe.
##
## La marée est son souffle : pendant le combat, il prend la main sur la loi de l'étage (Maree.hold) ;
## quand il boit, l'eau baisse dans toute la chambre, quand il recrache, elle monte d'un coup. Dans l'eau,
## tout le monde est ralenti (etage_maree.gd) ; ses coups d'eau ne touchent que dans l'eau : les îlots
## et les racines qui affleurent sont les abris, sauf quand il a tout bu.
##
## Cinq phases (100–80–60–40–20–0 % de sa vie). Chaque geste se joue en trois temps (charte § 7) :
## l'annonce (Art.telegraph, le corps se ramasse), la frappe sur un temps de la musique (loop_snap), le
## retour (le corps se relâche). Ses attaques :
##   - boire    : un grand cercle autour de lui, il aspire : la marée baisse, ce qui est dans l'eau du
##                cercle est tiré vers le tronc et bu (sur un îlot, on ne craint rien) ;
##   - crachat  : il recrache la nappe : la marée monte d'un coup et une vague part du tronc, qui ne
##                frappe que dans l'eau (monter sur un îlot, ou l'esquiver) ; deux vagues dès la phase 3 ;
##   - racines  : ses racines basses filent sous l'eau en éventail puis jaillissent (entre deux couloirs) ;
##   - pluie    : ses branches recrachent l'eau en gouttes lourdes autour du joueur ;
##   - liane    (siphon exalté du Saule repris) : une liane-sangsue vise le joueur, s'accroche s'il reste
##                dans le couloir et boit tant qu'il ne s'en éloigne pas ;
##   - craque   (phase 5) : il a tout bu, le sol de la chambre craque : des failles la traversent sur les
##                temps.
## Par-dessus, les percussions de la musique (tom, caisse, grosse caisse) font tomber des gouttes des
## racines du plafond, de plus en plus serrées à chaque phase. Phase 5 : il assèche tout (marée à zéro,
## tronc gonflé, veines d'eau qui luisent) et le sol craque.
## Sa mort : le tronc se fend et rend la nappe, la marée revient à la musique (Maree.release).
##
## Pas d'équilibrage (jalon 15) : vie liée au niveau comme les exaltés (level_hp_mult), écarts à noter.
## Le socle (vie, phases, états, mort, interface d'ennemi) est dans boss_base.gd.
extends BossBase

const Art_ = preload("res://scripts/creature_art/descente/_buveur.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const BodyCache = preload("res://scripts/boss_body_cache.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

const PHASE_LIMITS := [0.8, 0.6, 0.4, 0.2]
const BASE_HP := 900.0
const HP_PER_LEVEL := 260.0
## Par phase : pause entre deux attaques, ordre, ampleur, percussions qui jouent (DRUMS).
const PHASES := {
	1: {"gap": 1.2, "order": ["racines", "crachat", "pluie", "boire"], "roots": 5, "drops": 4, "waves": 1, "drums": []},
	2: {"gap": 1.05, "order": ["boire", "liane", "racines", "crachat", "pluie"], "roots": 6, "drops": 5, "waves": 1, "drums": ["tom"]},
	3: {"gap": 0.95, "order": ["crachat", "liane", "racines", "boire", "pluie", "liane"], "roots": 7, "drops": 6, "waves": 2, "drums": ["tom", "caisse"]},
	4: {"gap": 0.85, "order": ["boire", "liane", "crachat", "racines", "pluie", "crachat", "liane"], "roots": 8, "drops": 7, "waves": 2, "drums": ["tom", "caisse", "kick"], "pull": 2.0},
	5: {"gap": 0.75, "order": ["craque", "liane", "pluie", "racines", "craque", "liane", "pluie"], "roots": 9, "drops": 8, "waves": 2, "drums": ["tom", "caisse", "kick"], "pull": 2.0, "cracks": 3},
}
## Annonces (s, ramenées au temps suivant par loop_snap ; « grid » : 1 = la noire, 2 = la blanche).
const ANNOUNCE := {"boire": [2.2, 2.0], "crachat": [2.0, 2.0], "racines": [1.5, 1.0], "pluie": [1.2, 1.0], "liane": [1.3, 1.0], "craque": [2.2, 2.0]}
## Retour (s) après chaque frappe : le corps se relâche avant la pause.
const RECOVER := 0.45
## Marée tenue : basse quand il a bu, haute quand il recrache ; vitesse de l'eau (niveau par seconde).
const TIDE := {"low": 0.04, "high": 1.0, "drink_rate": 0.42, "spit_rate": 1.6, "rest": 0.5, "rest_rate": 0.08}
const SIPHON := {"radius": 330.0, "duration": 3.0, "tick": 0.5, "dps": 16.0, "pull": 55.0}
const WAVE := {"speed": 380.0, "width": 34.0, "damage": 22.0, "between": 1.5}
const ROOTS := {"width": 44.0, "length": 580.0, "spread": 0.36, "damage": 20.0}
const RAIN := {"radius": 54.0, "spread": 210.0, "damage": 15.0}
const VINE := {"width": 46.0, "range": 470.0, "break": 520.0, "duration": 3.0, "tick": 0.4, "dps": 11.0}
const CRACK := {"width": 52.0, "damage": 24.0, "linger": 2.5}
## Gouttes des percussions : rayon, mèche (en temps), dégâts, au plus « max » à la fois.
const DROP := {"radius": 32.0, "fuse_beats": 2.0, "damage": 6.0, "near": 40.0, "far": 200.0, "max": 10}
## Motifs des percussions de la couche « boss » du code (music_synth.gd), en doubles croches.
const DRUMS := {"kick": "x..x..x.x..x..x.", "caisse": "....x.......x..x", "tom": "...........x.xx."}
const FLASH := 0.35

var attack := ""
## "annonce", "frappe" (attaques qui durent : boire, liane), "retour" ; "" pendant la pause.
var stage := ""
var timer := 0.0
var stage_time := 1.0
var gap := 1.4
var cycle := 0
var aim := Vector2.DOWN
var lines: Array = []
var circles: Array = []
## Vagues en cours : {r, hit}.
var waves: Array = []
var _waves_left := 0
var _wave_timer := 0.0
## Failles de la phase 5 : {a, b} (annonce) puis {a, b, age} (ouvertes).
var cracks: Array = []
var open_cracks: Array = []
## Gouttes des percussions : {pos, fuse, total}.
var drops: Array = []
var _drum_step := -1
var _rng := RandomNumberGenerator.new()
var _siphon_tick := 0.0
var vine_on := false
var _vine_tick := 0.0
var strike_flash := -1.0
var flash_kind := ""
var flash_lines: Array = []
var flash_circles: Array = []
## Marée tenue (0 → 1) et sa cible.
var tide := 0.5
var tide_to := 0.5
var _tide_rate := 0.1
var _holding := false
## Fois où il a bu et recraché (lu par les tests).
var drinks := 0
var spits := 0


func _setup() -> void:
	body_radius = 100.0
	cover = Vector2(2.2, 3.4)
	intro_time = 1.6
	death_time = 2.4
	base_hp = BASE_HP
	hp_per_level = HP_PER_LEVEL
	damage_per_level = 0.03
	contact_damage = 18.0
	phase_limits = PHASE_LIMITS
	color = Color("2c3a36")
	_rng.seed = 7303


## Le saule se tient au nord de sa chambre : l'eau s'étend devant lui.
const BACK := 0.25


func _ready() -> void:
	position = arena.center + Vector2(0, -arena.radius * BACK)
	super._ready()


func _exit_tree() -> void:
	if main != null and main.get("moments") != null and is_instance_valid(main.moments):
		main.moments.frame_bias = Vector2.ZERO
	_let_go()
	super._exit_tree()


## Rend la marée à la musique (mort, arène quittée).
func _let_go() -> void:
	if _holding:
		_holding = false
		Maree.release()


func _exalt_color() -> Color:
	return D.c(3, "veine")


func _charge_color() -> Color:
	return D.c(3, "eau_reflet")


# --- Pas de jeu ---

func _projectiles_step(delta: float) -> void:
	if strike_flash >= 0.0:
		strike_flash += delta
		if strike_flash > FLASH:
			strike_flash = -1.0
			flash_kind = ""
	_tide_step(delta)
	_waves_step(delta)
	_drops_step(delta)
	for c in open_cracks:
		c["age"] += delta
	open_cracks = open_cracks.filter(func(c): return c["age"] < CRACK["linger"])


## La marée suit son souffle : il la tient dès que le combat commence.
func _tide_step(delta: float) -> void:
	if dead:
		return
	if not _holding:
		if intro > 0.0:
			return
		_holding = true
		tide = Maree.level()
		tide_to = tide
	if phase >= 5:
		tide_to = 0.0
		_tide_rate = TIDE["drink_rate"]
	elif attack == "" and absf(tide - TIDE["rest"]) > 0.01 and stage == "":
		# Entre deux souffles, l'eau revient doucement à mi-hauteur.
		tide_to = TIDE["rest"]
		_tide_rate = TIDE["rest_rate"]
	tide = move_toward(tide, tide_to, _tide_rate * delta)
	Maree.hold(tide)


func _fight_step(delta: float) -> void:
	var cad := cadence()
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
			if attack == "liane" and timer > stage_time * 0.45:
				_aim_at_player()
			if timer <= 0.0:
				_strike()
		"frappe":
			_hold_step(delta)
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


## Vrai si pos est dans l'eau (sans étage III monté : partout, pour que ses coups restent des coups).
func wet(pos: Vector2) -> bool:
	return Maree.law() == null or Maree.flooded(pos)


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
	match kind:
		"racines":
			lines = []
			var n := int(cfg["roots"])
			for i in n:
				lines.append(Vector2.from_angle(aim.angle() + (i - (n - 1) / 2.0) * ROOTS["spread"]))
		"pluie":
			circles = [_in_arena(p, RAIN["radius"] * 0.5)]
			var n := int(cfg["drops"])
			for i in n - 1:
				var at := p + Vector2.from_angle(TAU * i / float(n - 1) + _rng.randf() * 0.6) * _rng.randf_range(0.55, 1.0) * RAIN["spread"]
				circles.append(_in_arena(at, RAIN["radius"] * 0.5))
		"craque":
			cracks = []
			var n := int(cfg.get("cracks", 3))
			for i in n:
				# Une faille d'un bord à l'autre de la chambre, la première passe par le joueur.
				var through: Vector2 = p if i == 0 else arena.center + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, arena.radius * 0.7)
				var dir := Vector2.from_angle(_rng.randf() * PI)
				cracks.append(_chord(through, dir))


## Corde de la chambre passant par « through » dans la direction « dir ».
func _chord(through: Vector2, dir: Vector2) -> Dictionary:
	var r: float = arena.radius
	var o: Vector2 = through - arena.center
	var b := o.dot(dir)
	var cc := o.dot(o) - r * r
	var disc := maxf(0.0, b * b - cc)
	var s := sqrt(disc)
	return {"a": through + dir * (-b - s), "b": through + dir * (-b + s)}


func _strike() -> void:
	var p = main.player
	var hit_r: float = p.radius * 0.5
	flash_kind = attack
	flash_lines = lines.duplicate()
	flash_circles = circles.duplicate()
	strike_flash = 0.0
	match attack:
		"boire":
			drinks += 1
			tide_to = TIDE["low"]
			_tide_rate = TIDE["drink_rate"]
			_siphon_tick = 0.0
			stage = "frappe"
			_set_timer(SIPHON["duration"])
			main.fx.ring(anchor, SIPHON["radius"], radius, 0.6, Color(D.c(3, "eau_reflet"), 0.8), 5.0)
			return
		"crachat":
			spits += 1
			tide_to = TIDE["high"]
			_tide_rate = TIDE["spit_rate"]
			_waves_left = int(PHASES[phase]["waves"])
			_wave_timer = 0.0
			main.fx.shake(5.0)
			main.fx.ring(anchor, radius, radius * 3.0, 0.5, Color(D.c(3, "eau_reflet"), 0.9), 8.0)
		"racines":
			for d in lines:
				if in_line(p.position, anchor, d, ROOTS["width"], ROOTS["length"], hit_r):
					_hurt_player(ROOTS["damage"] * damage_scale)
					break
			for d in lines:
				Maree.ripple(anchor + d * ROOTS["length"] * 0.6, 1.0)
			main.fx.shake(3.5)
		"pluie":
			for c in circles:
				if p.position.distance_to(c) < RAIN["radius"] + hit_r:
					_hurt_player(RAIN["damage"] * damage_scale)
					break
			for c in circles:
				Maree.ripple(c, 0.9)
				main.fx.ring(c, 6.0, RAIN["radius"], 0.3, Color(D.c(3, "eau_reflet"), 0.85), 3.0)
			main.fx.shake(2.5)
		"liane":
			exalted_attacks += 1
			if in_line(p.position, anchor, aim, VINE["width"], VINE["range"], hit_r):
				vine_on = true
				_vine_tick = 0.0
				stage = "frappe"
				_set_timer(VINE["duration"])
				return
		"craque":
			for c in cracks:
				if in_seg(p.position, c["a"], c["b"], CRACK["width"], hit_r):
					_hurt_player(CRACK["damage"] * damage_scale)
					break
			for c in cracks:
				open_cracks.append({"a": c["a"], "b": c["b"], "age": 0.0})
			main.fx.shake(6.0)
	_recover()


## Les attaques qui durent : il boit (siphon), la liane tient.
func _hold_step(delta: float) -> void:
	var p = main.player
	match attack:
		"boire":
			var to: Vector2 = anchor - p.position
			if to.length() < SIPHON["radius"] and wet(p.position):
				var pull: float = SIPHON["pull"] * float(PHASES[phase].get("pull", 1.0))
				if to.length() > radius + p.radius:
					p.position += to.normalized() * pull * delta
				_siphon_tick -= delta
				if _siphon_tick <= 0.0:
					_siphon_tick = SIPHON["tick"]
					_drink(SIPHON["dps"] * SIPHON["tick"] * damage_scale)
		"liane":
			if p.position.distance_to(anchor) > VINE["break"] or p.hp <= 0.0:
				vine_on = false
				main.fx.ring(p.position, 6.0, 40.0, 0.3, Color(D.c(3, "bois_reflet"), 0.9), 3.0)
				timer = 0.0
			else:
				_vine_tick -= delta
				if _vine_tick <= 0.0:
					_vine_tick = VINE["tick"]
					_drink(VINE["dps"] * VINE["tick"] * damage_scale)
	if timer <= 0.0:
		vine_on = false
		_recover()


## Ce qu'il boit lui rend un peu de vie (comme le Saule).
func _drink(amount: float) -> void:
	var p = main.player
	if p.invuln > 0.0 or p.hp <= 0.0:
		return
	var before: float = p.hp
	p.take_hit(amount, self)
	var got := maxf(0.0, before - p.hp)
	if got > 0.0:
		hp = minf(max_hp, hp + got)


func _recover() -> void:
	stage = "retour"
	_set_timer(RECOVER)


func _end_attack() -> void:
	attack = ""
	stage = ""
	lines = []
	circles = []
	cracks = []
	vine_on = false
	gap = PHASES[phase]["gap"]


func _enter_phase(n: int) -> void:
	phase = n
	transition = loop_snap(1.4, 4.0)
	cycle = 0
	gap = 0.3
	main.fx.ring(anchor, radius, 520.0, 0.8, Color(D.c(3, "veine"), 0.9), 8.0)
	main.fx.shake(5.0)
	if n >= 5:
		# Il a tout bu : la marée tombe à zéro et y reste.
		tide_to = 0.0
		_tide_rate = TIDE["drink_rate"]
		main.fx.shake(9.0)


# --- Vagues, gouttes ---

func _waves_step(delta: float) -> void:
	if _waves_left > 0:
		_wave_timer -= delta
		if _wave_timer <= 0.0:
			_waves_left -= 1
			_wave_timer = loop_snap(WAVE["between"])
			waves.append({"r": radius * 0.8, "hit": false})
			Maree.ripple(anchor, 1.4)
	if waves.is_empty():
		return
	var p = main.player
	var far: float = arena.radius * 1.2 + anchor.distance_to(arena.center)
	for w in waves:
		w["r"] += WAVE["speed"] * delta
		if not w["hit"]:
			var d: float = p.position.distance_to(anchor)
			if absf(d - w["r"]) < WAVE["width"] + p.radius * 0.5 and wet(p.position):
				w["hit"] = true
				_hurt_player(WAVE["damage"] * damage_scale)
	waves = waves.filter(func(w): return w["r"] < far)


func _drops_step(delta: float) -> void:
	for d in drops:
		d["fuse"] -= delta
		if d["fuse"] <= 0.0 and not d.get("done", false):
			d["done"] = true
			var p = main.player
			if p.position.distance_to(d["pos"]) < DROP["radius"] + p.radius * 0.5:
				_hurt_player(DROP["damage"] * damage_scale)
			Maree.ripple(d["pos"], 0.6)
	drops = drops.filter(func(d): return d["fuse"] > -0.25)
	if dead or intro > 0.0 or transition > 0.0:
		return
	var kinds: Array = PHASES[phase]["drums"]
	if kinds.is_empty():
		return
	# Doubles croches de la boucle (4 par temps) : une goutte sur chaque coup des percussions qui jouent.
	var step := int(floor(beat_pos() * 4.0))
	if step == _drum_step:
		return
	var was := _drum_step
	_drum_step = step
	if was < 0:
		return
	var s := step % 16
	for k in kinds:
		if str(DRUMS[k])[s] == "x" and drops.size() < DROP["max"]:
			var at: Vector2 = main.player.position + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(DROP["near"], DROP["far"])
			var fuse := DROP["fuse_beats"] * beat_s()
			drops.append({"pos": _in_arena(at, DROP["radius"]), "fuse": fuse, "total": fuse})
			break


# --- Géométrie ---

## Vrai si pos est dans le couloir parti de « from » dans la direction d (largeur w, longueur len).
static func in_line(pos: Vector2, from: Vector2, d: Vector2, w: float, len: float, margin: float) -> bool:
	var to := pos - from
	var along := to.dot(d)
	if along < 0.0 or along > len + margin:
		return false
	return absf(to.dot(d.orthogonal())) < w * 0.5 + margin


static func in_seg(pos: Vector2, a: Vector2, b: Vector2, w: float, margin: float) -> bool:
	var q := Geometry2D.get_closest_point_to_segment(pos, a, b)
	return pos.distance_to(q) < w * 0.5 + margin


func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best := INF
	if stage == "annonce":
		match attack:
			"boire":
				if pos.distance_to(anchor) < SIPHON["radius"] + margin and wet(pos):
					best = timer
			"crachat":
				if wet(pos):
					best = timer + pos.distance_to(anchor) / WAVE["speed"]
			"racines":
				for d in lines:
					if in_line(pos, anchor, d, ROOTS["width"], ROOTS["length"], margin):
						best = minf(best, timer)
			"pluie":
				for c in circles:
					if pos.distance_to(c) < RAIN["radius"] + margin:
						best = minf(best, timer)
			"liane":
				if in_line(pos, anchor, aim, VINE["width"], VINE["range"], margin):
					best = minf(best, timer)
			"craque":
				for c in cracks:
					if in_seg(pos, c["a"], c["b"], CRACK["width"], margin):
						best = minf(best, timer)
	elif stage == "frappe" and attack == "boire":
		if pos.distance_to(anchor) < SIPHON["radius"] + margin and wet(pos):
			best = 0.0
	for w in waves:
		if not w["hit"] and wet(pos):
			var gap_r: float = pos.distance_to(anchor) - float(w["r"])
			if gap_r > -WAVE["width"]:
				best = minf(best, maxf(0.0, gap_r) / WAVE["speed"])
	for d in drops:
		if not d.get("done", false) and pos.distance_to(d["pos"]) < DROP["radius"] + margin:
			best = minf(best, d["fuse"])
	if pos.distance_to(anchor) < radius + margin + 20.0:
		best = 0.0
	return best


func _clear_attacks() -> void:
	attack = ""
	stage = ""
	lines = []
	circles = []
	cracks = []
	waves = []
	drops = []
	_waves_left = 0
	vine_on = false
	strike_flash = -1.0
	_let_go()


func bot_ring(arena_radius: float) -> float:
	return minf(300.0, arena_radius - 70.0)


# --- Dessin ---

## Le cadre se lève quand le héros est devant lui (au sud) : sa cime (ou son visage) reste à l'écran.
## Dessin seul : la caméra suit toujours le héros.
const FRAME_LIFT := 170.0


func _process(delta: float) -> void:
	super._process(delta)
	if main == null or main.get("moments") == null or main.player == null:
		return
	var u := clampf((main.player.position.y - anchor.y) / 420.0, 0.0, 1.0)
	if dead:
		u *= 1.0 - clampf(dying / maxf(death_time, 0.01), 0.0, 1.0)
	main.moments.frame_bias = Vector2(0, -FRAME_LIFT * u)

#
# Dessin de la planche D (creature_art/descente/_buveur.gd), plus grand qu'en planche : corps cuit par
# pose (boss_body_cache.gd), ce qui bouge en direct (gorgées dans les racines, jets, yeux). La mare de
# son pied suit la marée qu'il tient. Gestes en trois temps : il se ramasse pendant l'annonce (le tronc
# se tasse, la cime se penche vers la cible), se détend d'un coup sur la frappe, puis se relâche.

## Échelle du dessin (h de Ink.frame : 1,5 px par unité de la planche).
const ART_H := 150.0

var _cache
var face_left := false


func _announce_k() -> float:
	if stage != "annonce" or stage_time <= 0.0:
		return 0.0
	return clampf(1.0 - timer / stage_time, 0.0, 1.0)


## Pose de la planche : 0 repos, 1 geste (annonce avancée, frappe), 2 phase 5.
func art_pose() -> int:
	if phase >= 5:
		return 2
	if stage == "frappe" or stage == "retour" and timer > RECOVER * 0.5:
		return 1
	if stage == "annonce" and _announce_k() > 0.35:
		return 1
	return 0


## Transformation du corps (aux pieds) : respiration, puis les trois temps du geste.
func _body_xf() -> Transform2D:
	var live := 0.0 if dead else 1.0
	var b := sin(t * TAU / 4.2) * live
	var wake := 1.0 - clampf(intro / intro_time, 0.0, 1.0) if intro_time > 0.0 else 1.0
	var sy := 1.0 + 0.012 * b
	var sx := 1.0 + 0.008 * b
	var lean := 0.025 * sin(t * TAU / 6.1) * live
	match stage:
		"annonce":
			# Anticipation : il se tasse et se penche vers la cible.
			var k := Anim.ease_in(_announce_k())
			sy -= 0.07 * k
			sx += 0.05 * k
			lean += 0.06 * k * signf(aim.x)
		"frappe":
			sy += 0.03
			lean -= 0.02 * signf(aim.x)
		"retour":
			# Impact puis retour amorti.
			var u := 1.0 - clampf(timer / RECOVER, 0.0, 1.0)
			var sq := Anim.squash(0.4 + 0.6 * u, 0.6)
			sx *= sq.x
			sy *= sq.y
	var swell := 0.04 * charge_energy() * charge_pulse() + 0.07 * charge_overflow()
	var grow := lerpf(0.55, 1.0, Anim.ease_out(wake))
	return Transform2D(lean, Vector2(sx, sy) * (1.0 + swell) * grow, 0.0, charge_jitter())


func _draw() -> void:
	update_tint_safe()
	var die := clampf(dying / death_time, 0.0, 1.0) if dead else 0.0
	modulate.a = 1.0 - Anim.ease_in(clampf((die - 0.65) / 0.35, 0.0, 1.0))
	if main and main.player and not dead and absf(main.player.position.x - anchor.x) > 40.0:
		face_left = main.player.position.x < anchor.x
	var feet := Vector2(0, radius * 0.3)
	var xf := _body_xf()
	# La mare de son pied, au niveau de la marée qu'il tient.
	var pool_xf := Ink.frame(feet, ART_H, face_left)
	Art_.pool(self, pool_xf, lerpf(0.55, 1.25, tide) if not dead else lerpf(1.0, 1.6, die), t, stage == "frappe" and attack == "boire")
	draw_exalt_aura(self, feet + Vector2(0, -ART_H * 0.9), ART_H * 0.9)
	if _cache == null:
		_cache = BodyCache.new(self, Rect2(Vector2(-1.75, -1.95) * ART_H, Vector2(3.5, 2.6) * ART_H), func(ci, p): Art_.draw(ci, Vector2.ZERO, ART_H, p))
	var pose := {"t": t, "pose": art_pose(), "flip": face_left, "pool": false, "hit": 1.0 if hit_flash > 0.0 else 0.0,
		"poison": poison_time > 0.0, "glow": exalt_glow()}
	_cache.paint(self, Art_, ART_H, feet, pose, xf, frozen or BodyCache.headless())
	if dead and die > 0.2:
		# Le tronc se fend et rend la nappe : jets clairs tout autour.
		for k in 8:
			var a := -PI * 0.5 + (k - 3.5) * 0.4
			D.jet(self, Ink.frame(feet, ART_H, false), Vector2(0, -50), a, 60.0 + 30.0 * die, 2.0, t + k * 0.13, 3, 1.0 - die * 0.5)


## Signe brûlé du Saule (descente_traces.gd) : sur le tronc, sous le visage.
func brand_point() -> Vector2:
	return Vector2(0, radius * 0.3 - ART_H * 0.5)


func brand_size() -> float:
	return 14.0


func update_tint_safe() -> void:
	if material != null:
		update_tint()


## Annonces au sol (coordonnées monde) ; les vagues et la liane par-dessus (draw_overlay).
func draw_marks(c: CanvasItem) -> void:
	var k := _announce_k()
	if stage == "annonce":
		match attack:
			"boire":
				Art.telegraph(c, {"type": "cercle", "centre": anchor, "rayon": SIPHON["radius"]}, k, -1.0, t)
				_swirl(c, anchor, SIPHON["radius"] * (1.0 - 0.3 * k), k)
			"crachat":
				# La vague annoncée : un anneau d'eau qui gonfle au pied du tronc.
				var r: float = radius * (0.9 + 0.5 * k)
				c.draw_arc(anchor, r, 0.0, TAU, 48, Color(Art.c("danger"), 0.5 + 0.4 * k), Art.TRAIT + 2.0 * k, true)
				c.draw_arc(anchor, r + 8.0, 0.0, TAU, 48, Color(D.c(3, "eau_reflet"), 0.6 * k), 2.0, true)
			"racines":
				for d in lines:
					Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.7, "a": anchor + d * ROOTS["length"], "largeur": ROOTS["width"]}, k, -1.0, t)
			"pluie":
				for p in circles:
					Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": RAIN["radius"]}, k, -1.0, t)
			"liane":
				Art.telegraph(c, {"type": "ligne", "de": anchor + aim * radius * 0.6, "a": anchor + aim * VINE["range"], "largeur": VINE["width"]}, k, -1.0, t)
			"craque":
				for cr in cracks:
					Art.telegraph(c, {"type": "ligne", "de": cr["a"], "a": cr["b"], "largeur": CRACK["width"]}, k, -1.0, t)
	elif stage == "frappe" and attack == "boire":
		Art.telegraph(c, {"type": "cercle", "centre": anchor, "rayon": SIPHON["radius"]}, 1.0, 0.6, t)
		_swirl(c, anchor, SIPHON["radius"], 1.0)
	for d in drops:
		if d.get("done", false):
			var f := clampf(-d["fuse"] / 0.25, 0.0, 1.0)
			Art.telegraph(c, {"type": "cercle", "centre": d["pos"], "rayon": DROP["radius"]}, 1.0, f, t)
		else:
			Art.telegraph(c, {"type": "cercle", "centre": d["pos"], "rayon": DROP["radius"]}, maxf(0.08, 1.0 - d["fuse"] / d["total"]), -1.0, t)
	for cr in open_cracks:
		var u: float = cr["age"] / CRACK["linger"]
		_draw_crack(c, cr["a"], cr["b"], 1.0 - u)
	if strike_flash < 0.0:
		return
	var f := strike_flash / FLASH
	match flash_kind:
		"racines":
			for d in flash_lines:
				Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.7, "a": anchor + d * ROOTS["length"], "largeur": ROOTS["width"]}, 1.0, f, t)
				_draw_roots(c, d, f)
		"pluie":
			for p in flash_circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": RAIN["radius"]}, 1.0, f, t)
		"craque":
			pass


## Tourbillon d'aspiration (spirales d'eau claire vers le tronc).
func _swirl(c: CanvasItem, at: Vector2, r: float, k: float) -> void:
	var col := D.c(3, "eau_reflet")
	for j in 4:
		var pts := PackedVector2Array()
		for i in 20:
			var u := i / 19.0
			var a := j * TAU / 4.0 + u * PI * 1.4 - t * 2.2
			pts.append(at + Vector2(cos(a), sin(a) * 0.6) * r * (1.0 - u * 0.7))
		c.draw_polyline(pts, Color(col, 0.45 * k), 2.0, true)


func _draw_roots(c: CanvasItem, d: Vector2, f: float) -> void:
	var bois := D.c(3, "bois")
	var n := d.orthogonal()
	var pts := PackedVector2Array()
	for j in 9:
		var at: Vector2 = anchor + d * (radius * 0.7 + j * 62.0) + n * 7.0 * sin(j * 1.7)
		pts.append(at + Vector2(0, -18.0 * (1.0 - f) * sin(PI * j / 8.0)))
	c.draw_polyline(pts, Ink.encre(), 13.0, true)
	c.draw_polyline(pts, bois, 9.0, true)


func _draw_crack(c: CanvasItem, a: Vector2, b: Vector2, k: float) -> void:
	var d := (b - a)
	var n := d.normalized().orthogonal()
	var pts := PackedVector2Array()
	var steps := maxi(4, int(d.length() / 40.0))
	for i in steps + 1:
		var u := float(i) / steps
		pts.append(a.lerp(b, u) + n * 9.0 * sin(u * 37.0 + a.x * 0.01))
	c.draw_polyline(pts, Color(Art.bc("braise"), 0.35 * k), 12.0, true)
	c.draw_polyline(pts, Color(Ink.encre(), 0.9 * k), 5.0, true)
	c.draw_polyline(pts, Color(Art.bc("braise"), 0.8 * k), 2.0, true)


## Vagues, liane accrochée, gouttes qui tombent : au-dessus des personnages.
func draw_overlay(c: CanvasItem) -> void:
	var refl := D.c(3, "eau_reflet")
	for w in waves:
		var r: float = w["r"]
		c.draw_arc(anchor, r + 10.0, 0.0, TAU, 96, Color(D.c(3, "eau_clair"), 0.45), WAVE["width"], true)
		c.draw_arc(anchor, r, 0.0, TAU, 96, Color(Art.c("danger"), 0.7), Art.TRAIT_FORT, true)
		c.draw_arc(anchor, r - 6.0, 0.0, TAU, 96, Color(refl, 0.9), 3.0, true)
	if attack == "liane" and (stage == "frappe" or stage == "annonce"):
		var to: Vector2 = main.player.position if vine_on else anchor + aim * VINE["range"] * (_announce_k() if stage == "annonce" else 1.0)
		_draw_vine(c, anchor + Vector2(0, -radius * 0.6), to, 1.0 if vine_on else 0.5 + 0.4 * _announce_k())
	for d in drops:
		if d.get("done", false):
			continue
		# La goutte tombe du plafond : elle grossit en descendant.
		var u: float = 1.0 - d["fuse"] / d["total"]
		var at: Vector2 = d["pos"] + Vector2(0, -240.0 * (1.0 - u))
		c.draw_circle(at, 3.0 + 4.0 * u, Color(refl, 0.5 + 0.4 * u))


func _draw_vine(c: CanvasItem, from: Vector2, to: Vector2, a: float) -> void:
	var pts := PackedVector2Array()
	var n := (to - from).normalized().orthogonal()
	for i in 13:
		var u := i / 12.0
		pts.append(from.lerp(to, u) + n * sin(u * TAU * 1.5 + t * 6.0) * 10.0 * sin(PI * u))
	c.draw_polyline(pts, Color(Ink.encre(), a), 9.0, true)
	c.draw_polyline(pts, Color(D.c(3, "bois"), a), 6.0, true)
	c.draw_polyline(pts, Color(D.c(3, "veine"), a * 0.7), 2.0, true)


## Endormi (avant le combat) : le saule au repos, au centre de sa chambre.
static func draw_sleeper(a: Node2D) -> void:
	var at: Vector2 = a.center + Vector2(0, 30 - a.radius * BACK)
	var cache = a.get_meta("buveur_dort") if a.has_meta("buveur_dort") else null
	if cache == null and not BodyCache.headless():
		cache = BodyCache.new(a, Rect2(Vector2(-1.75, -1.95) * ART_H, Vector2(3.5, 2.6) * ART_H), func(ci, p): Art_.draw(ci, Vector2.ZERO, ART_H, p))
		a.set_meta("buveur_dort", cache)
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


## Vaincu : une source claire et un jeune saule.
static func draw_victory(a: Node2D) -> void:
	var c: Vector2 = a.center
	a.draw_colored_polygon(Art.ellipse(c, 120.0, 40.0, 32), Color(D.c(3, "eau_clair"), 0.7))
	a.draw_arc(c, 90.0, 0.0, TAU, 32, Color(D.c(3, "eau_reflet"), 0.6), 2.0, true)
	a.draw_line(c, c + Vector2(0, -70), D.c(3, "bois"), 6.0, true)
	for i in 5:
		var tip := c + Vector2(-40 + i * 20, -40)
		a.draw_line(c + Vector2(0, -66), tip, D.c(3, "feuille"), 2.0, true)
