## La Racine de la Flétrissure, gardienne du fond de la descente (jalon 15 V4) : six bras aux gestes des vraies formes, cinq phases sur son morceau.
##
## Le pivot de la Flétrissure, qui descend du plafond de la dernière grotte et plonge dans le sol ; un
## œil-cœur dans le renflement, et six bras-racines qui portent chacun le geste d'une vraie forme de la
## descente (dessin : boss_art/racine_fletrissure.gd, d'après la planche D). Réglages :
## data/etages.json › etages › "4" › gardiens_cfg › racine (arène : etage_arene.gd).
##
## Cinq phases (100–80–60–40–20–0 % de sa vie). Un bras s'éveille (se déroule et prend sa couleur) quand
## sa phase commence ; les bras endormis restent enroulés autour du pivot. Chaque coup est annoncé
## (Art.telegraph, charte § 6) et le bras qui le porte se lève pendant l'annonce.
##   - rond     (bras de fils, le Mycélium)     : un rond de sorcière de chapeaux se marque autour du
##                héros, puis éclate (rester au milieu, ou sortir avant) ; deux ronds dès la phase 4 ;
##   - poings   (bras de pierre, le Socle)      : des poings frappent en cercles, un par temps, chacun là
##                où se tient le héros un temps et demi plus tôt (ne pas s'arrêter) ;
##   - balayage (bras de verre, la Nymphe)      : un rayon de lumière balaie un secteur en deux temps (se
##                glisser derrière lui) ;
##   - percee   (bras de ronce, le Rhizome)     : la tête plonge dans un trou près du pivot et ressort par
##                un autre, près du héros, puis file droit devant (jamais par le trou où elle est entrée) ;
##   - ruee     (bras de plume, le Harfang terré) : une ruée de cendre traverse l'arène d'un bord à l'autre,
##                le long d'une bande qui passe par le héros ; deux bandes en phase 5 ;
##   - siphon   (bras d'eau, le Buveur)         : elle boit tout ce qui reste près d'elle quatre temps
##                (chaque dégât porté la soigne) et attire le héros vers le pivot ;
##   - choeur   (phase 5)                       : les six bras frappent ensemble, six rayons en étoile
##                (se glisser entre deux).
## Les lois des étages se mêlent au fond, une par phase (fond_law_for) : phase 2 la nuit de l'humus,
## phase 3 les murs des galeries, phase 4 la marée de la nappe, phase 5 les trois (etage_racine_lois.gd).
##
## Au rythme de son morceau (provisoire : variation de breakcore.mp3, assets/music/hand/
## racine_fletrissure.json, 180 BPM) : une partition par phase (SCORE, boss_score.gd), chaque attaque sur
## son temps, et la batterie attaque aussi : grosses caisses → ondes de cendre à brèches, caisses claires
## → spirale d'escarbilles, charlestons → braises en jet, caisses douces → radicelles autour du héros.
## La densité monte à chaque phase jusqu'au déluge de la phase 5. Sans morceau, l'ordre de PHASES.
## Sa mort : les bras retombent en cendre, le pivot se fend et la racine vivante de l'Arbre s'en
## échappe (draw_victory) ; l'arène pose etage4_racine, le fond est fait : la vraie fin s'y joue.
extends BossBase

const BossScore = preload("res://scripts/boss_score.gd")
const RacineArt = preload("res://scripts/boss_art/racine_fletrissure.gd")
const BodyCache = preload("res://scripts/boss_body_cache.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

const PHASE_LIMITS := [0.8, 0.6, 0.4, 0.2]
## Bras (RacineArt.ARMS : fils, verre, ronce, plume, eau, pierre) éveillés à chaque phase.
const AWAKE := {1: [0, 5], 2: [0, 5, 1], 3: [0, 5, 1, 2], 4: [0, 5, 1, 2, 3, 4], 5: [0, 1, 2, 3, 4, 5]}
## Bras qui porte chaque attaque (-1 : tous).
const ARM_OF := {"rond": 0, "balayage": 1, "percee": 2, "ruee": 3, "siphon": 4, "poings": 5, "choeur": -1}
## Couleur du geste de chaque bras (annonce, éclats).
const ARM_TINT := ["e9e1d0", "f2c449", "f093a0", "c9c2b8", "6fe0d0", "d2dcdc"]
## Sans morceau : ordre des attaques et pause entre deux (s), par phase.
const PHASES := {
	1: {"order": ["rond", "poings", "poings", "rond"], "gap": 1.5},
	2: {"order": ["balayage", "rond", "poings", "balayage", "poings"], "gap": 1.3},
	3: {"order": ["percee", "balayage", "rond", "percee", "poings"], "gap": 1.15},
	4: {"order": ["ruee", "siphon", "percee", "rond", "balayage", "ruee", "poings"], "gap": 1.0},
	5: {"order": ["choeur", "ruee", "percee", "siphon", "rond", "choeur", "balayage", "poings"], "gap": 0.85},
}
## Vie : celle de la Flétrissure (data/finale.json › boss) un peu au-dessus, liée au niveau (BossBase).
const BASE_HP := 6400.0
const HP_PER_LEVEL := 2200.0
## Le pivot se tient un peu au nord du centre de l'arène (on entre par le sud).
const OFFSET := Vector2(0.0, -150.0)
const BODY_RADIUS := 100.0
## Hauteur du dessin (unités de la planche × h / 100 : h = HEIGHT × radius / BODY_RADIUS).
const ART_SCALE := 1.5
## Le cadre se lève (jusqu'à FRAME_LIFT px) quand le héros s'éloigne vers le sud : le pivot reste à l'écran.
const FRAME_LIFT := 320.0

const ROND := {"annonce": 1.0, "ring": 125.0, "ring2": 235.0, "count": 8, "radius": 44.0, "damage": 18.0}
const POINGS := {"annonce": 0.8, "lead": 1.5, "radius": 76.0, "damage": 20.0}
const BALAYAGE := {"annonce": 1.0, "arc": 1.9, "beam": 0.34, "reach": 900.0, "damage": 20.0, "time": 0.7}
const PERCEE := {"annonce": 1.0, "hole": 54.0, "side": 150.0, "length": 460.0, "width": 66.0, "damage": 22.0}
const RUEE := {"annonce": 1.0, "width": 96.0, "gap": 150.0, "damage": 22.0}
const SIPHON := {"annonce": 1.0, "radius": 250.0, "duration": 2.0, "tick": 0.4, "dps": 14.0, "pull": 60.0, "drain": 1.5}
const CHOEUR := {"annonce": 1.3, "width": 70.0, "damage": 24.0}
const PHASE_PAUSE := 1.6

# --- Partition (boss_score.gd) : phrases de quatre mesures (16 temps), [temps, attaque] ---
# Une attaque qui dure (poings : 1 + POINGS_MORE poings, le dernier POINGS.lead temps après ; balayage : 2 temps ; siphon : SIPHON_BEATS) finit au
# moins deux temps avant le coup suivant, annonce comprise (sinon il est sauté : tests).
const SCORE := {
	1: {"loop": "boucle_1", "phrases": [
		{"coups": [[2, "rond"], [8, "poings"]]},
		{"coups": [[2, "poings"], [10, "rond"]]},
	]},
	2: {"loop": "boucle_2", "phrases": [
		{"coups": [[1, "balayage"], [7, "rond"], [11, "poings"]]},
		{"coups": [[1, "rond"], [5, "poings"], [11, "balayage"]], "ondes": [0, 2]},
	]},
	3: {"loop": "boucle_3", "phrases": [
		{"coups": [[1, "percee"], [5, "balayage"], [10, "rond"], [14, "percee"]]},
		{"coups": [[2, "poings"], [8, "percee"], [12, "rond"]], "ondes": [0, 2]},
	]},
	4: {"loop": "boucle_4", "phrases": [
		{"coups": [[1, "ruee"], [5, "siphon"], [13, "percee"]]},
		{"coups": [[1, "rond"], [5, "ruee"], [9, "balayage"], [14, "percee"]], "ondes": [0, 1, 2]},
		{"coups": [[2, "siphon"], [9, "poings"], [14, "ruee"]]},
		{"coups": [[2, "balayage"], [6, "percee"], [10, "rond"], [14, "ruee"]], "ondes": [0, 1, 2, 3]},
	]},
	5: {"loop": "boucle_5", "phrases": [
		{"coups": [[1, "choeur"], [5, "ruee"], [9, "percee"], [13, "rond"]]},
		{"coups": [[1, "siphon"], [8, "balayage"], [12, "ruee"]], "ondes": [0, 1, 2, 3]},
		{"coups": [[1, "choeur"], [5, "poings"], [11, "percee"], [15, "rond"]]},
		{"coups": [[3, "ruee"], [7, "balayage"], [11, "choeur"]], "deluge": true},
	]},
}
const DRUMS_POWER := {
	1: {"ondes": [], "pulse": 190.0, "roll": 1, "roll_grid": 4, "spark": 0, "spark_grid": 2, "prick": 0},
	2: {"ondes": [0], "pulse": 220.0, "roll": 1, "roll_grid": 4, "spark": 1, "spark_grid": 2, "prick": 1},
	3: {"ondes": [0], "pulse": 250.0, "roll": 2, "roll_grid": 2, "spark": 1, "spark_grid": 2, "prick": 1},
	4: {"ondes": [0, 2], "pulse": 290.0, "roll": 2, "roll_grid": 1, "spark": 2, "spark_grid": 2, "prick": 2},
	5: {"ondes": [0, 1, 2, 3], "pulse": 330.0, "roll": 3, "roll_grid": 1, "spark": 2, "spark_grid": 1, "prick": 2},
}
const ANNOUNCE_BEATS := {"rond": 3, "poings": 2, "balayage": 3, "percee": 3, "ruee": 3, "siphon": 3, "choeur": 4}
const DRUM_LEAD := {"onde": 2.0, "pouls": 1.0, "piqure": 2.0}
## Durées sur la partition (temps) : poings (le premier frappe sur le coup, puis POINGS_MORE poings
## marqués un par temps qui tombent POINGS.lead temps plus tard ; un de plus en phase 5), balayage, siphon.
const POINGS_MORE := 2
## Part de l'annonce du premier poing restant quand il cesse de suivre le héros (0,45 avant le 5/12 : figé
## 0,36 s pour un rayon de 76 px, on ne pouvait le fuir qu'à l'esquive ; 0,6 : ~0,5 s, assez pour en sortir à pied).
const POINGS_LOCK := 0.6
const BALAYAGE_BEATS := 2.0
const SIPHON_BEATS := 4.0
const SCORE_DAMAGE := 0.6
## Coups de batterie quand le morceau n'en donne pas (une phrase, doubles croches par mesure).
const DRUMS := {"kick": [[0, 6], [8, 14], [0, 6, 12], [0, 4, 8]], "kick_doux": [[10], [2], [10], [12]], "caisse": [[4, 12], [4, 12], [4, 12], [4, 10, 12, 14]],
	"charleston": [[0, 2, 4, 6, 8, 10, 12, 14], [0, 2, 4, 6, 8, 10, 12, 14], [0, 2, 4, 6, 8, 10, 12, 14], [0, 2, 4, 6, 8, 9, 10, 11, 12, 13, 14, 15]], "caisse_douce": [[7], [15], [7, 15], [9]]}
## Onde de cendre (grosses caisses) et frisson (autres) ; escarbilles (caisses claires) ; braises
## (charlestons) ; radicelles (caisses douces).
const DRUM_WAVE := {"speed": 420.0, "width": 24.0, "gaps": 3, "gap": 0.95, "step": 0.3, "damage": 7.0, "max": 8}
const PULSE := {"width": 12.0, "damage": 2.0}
const EMBER := {"spin": 0.5, "speed": 270.0, "radius": 6.0, "damage": 4.0}
const SPARK := {"step": 0.4, "speed": 240.0, "radius": 4.0, "damage": 1.5}
const PRICK := {"radius": 30.0, "damage": 3.5, "near": 50.0, "far": 115.0, "max": 14, "burst": 0.3}

## Attaque en cours ("" : pause), étape ("annonce", "frappe"), temps restant, durée de l'étape.
var attack := ""
var stage := ""
var timer := 0.0
var stage_time := 1.0
var gap := 1.5
var cycle := 0
var aim := Vector2.DOWN
## Rond : centres des chapeaux. Poings : {"pos", "fuse", "total", "hit"} ; poings encore à marquer.
var caps: Array = []
var fists: Array = []
var fist_at := Vector2.ZERO
var fists_left := 0
var _fist_timer := 0.0
## Balayage : sens (+1/-1) et avancée (0 → 1).
var sweep_dir := 1.0
var sweep_k := 0.0
var _sweep_hit := false
## Percée : trou d'entrée, trou de sortie, direction de la course.
var hole_in := Vector2.ZERO
var hole_out := Vector2.ZERO
var run_dir := Vector2.RIGHT
## Ruée : bandes {"a", "b"} (bords de l'arène).
var bands: Array = []
var _siphon_tick := 0.0
## Chœur : angles des six rayons.
var rays: Array = []
## Éclair de la dernière frappe (0 → 0,4 s, -1 : aucun) et ce qu'elle était.
var strike_flash := -1.0
var flash_kind := ""

var score
var _strike_beat := -1.0
## Batterie : ondes {"r", "fuse", "total", "gaps", "hit", "reach", "small", "born"}, projectiles
## {"pos", "vel", "r", "dmg", "kind"}, radicelles {"pos", "fuse", "total", "burst"}.
var waves: Array = []
var shots: Array = []
var pricks: Array = []
var _wave_count := 0
var _roll_spin := 0.0
var _spark_angle := 0.0
var _rng := RandomNumberGenerator.new()
var drum_flash := -1.0
## Lois mêlées du fond (etage_racine_lois.gd), posées par phase.
var laws = null


func _setup() -> void:
	body_radius = BODY_RADIUS
	intro_time = 2.0
	death_time = 2.6
	base_hp = BASE_HP
	hp_per_level = HP_PER_LEVEL
	damage_per_level = 0.035
	contact_damage = 18.0
	phase_limits = PHASE_LIMITS
	color = Color("2a1f1d")
	score = BossScore.new(self, SCORE, DRUMS_POWER, ANNOUNCE_BEATS, DRUM_LEAD, DRUMS)
	_rng.seed = 4404


func _ready() -> void:
	position = arena.center + OFFSET
	super._ready()
	var Lois = load("res://scripts/etage_racine_lois.gd")
	if Lois != null:
		laws = Lois.new()
		laws.boss = self
		add_child(laws)
		laws.set_phase(phase)


func _exit_tree() -> void:
	if laws != null and is_instance_valid(laws):
		laws.clear()
	if main != null and main.get("moments") != null and is_instance_valid(main.moments):
		main.moments.frame_bias = Vector2.ZERO
	super._exit_tree()


func _process(delta: float) -> void:
	super._process(delta)
	_frame_bias()


## Plus le héros est au sud du pivot, plus le cadre se lève vers lui (la caméra suit toujours le héros).
func _frame_bias() -> void:
	if main == null or main.get("moments") == null or main.player == null:
		return
	var gap: float = main.player.position.y - anchor.y
	var u := clampf((gap - 40.0) / 360.0, 0.0, 1.0)
	if dead:
		u *= 1.0 - clampf(dying / maxf(death_time, 0.01), 0.0, 1.0)
	main.moments.frame_bias = Vector2(0, -FRAME_LIFT * u)


## Loi(s) des étages mêlée(s) au fond pour une phase : nuit, murs, marée (liste vide : aucune).
static func fond_law_for(n: int) -> Array:
	match n:
		2:
			return ["nuit"]
		3:
			return ["murs"]
		4:
			return ["maree"]
		5:
			return ["nuit", "murs", "maree"]
	return []


func _charge_color() -> Color:
	return Art.bc("braise")


func _music_resume() -> void:
	super._music_resume()
	if Settings.reduce_effects:
		return
	for i in 30:
		var dir := Vector2.from_angle(TAU * i / 30.0 + 0.1)
		main.fx.mote(anchor + Vector2(0, -radius) + dir * radius * 0.6, dir * 600.0, 0.7, 4.5, Color(D.c(4, "cendre"), 0.95))


func on_music_grid() -> bool:
	return sync != null and sync.running and sync.stage == ""


func _scored() -> bool:
	return _strike_beat >= 0.0 and on_music_grid()


## Bras éveillé ?
func arm_awake(i: int) -> bool:
	return i in AWAKE.get(mini(phase, 5), AWAKE[1])


func _projectiles_step(delta: float) -> void:
	_update_shots(delta)
	_update_waves(delta)
	_update_pricks(delta)
	_update_fists(delta)
	if drum_flash >= 0.0:
		drum_flash += delta * 4.0
		if drum_flash > 1.0:
			drum_flash = -1.0
	if strike_flash >= 0.0:
		strike_flash += delta
		if strike_flash > 0.4:
			strike_flash = -1.0
			if attack == "":
				caps = []
				bands = []
				rays = []


func _fight_step(delta: float) -> void:
	var cad := cadence()
	var scored: bool = score.ready()
	if scored:
		score.drums_step(_drum)
	if attack == "":
		var wanted := phase_for(hp / max_hp)
		if wanted > phase:
			_enter_phase(wanted)
			return
		if scored:
			var nxt: Dictionary = score.step()
			if nxt.has("wait"):
				gap = nxt["wait"]
			elif nxt.has("kind"):
				_begin(nxt["kind"], nxt["at"])
				cycle += 1
			return
		gap -= delta * cad
		if gap <= 0.0:
			var order: Array = PHASES[phase]["order"]
			_begin(order[cycle % order.size()])
			cycle += 1
	elif stage == "annonce":
		if _scored():
			timer = (_strike_beat - beats_now()) * beat_len()
		else:
			timer -= delta * cad
		_announce_step()
		if timer <= 0.0:
			_strike()
	else:
		timer -= delta
		_strike_step(delta)
		if timer <= 0.0:
			_end_attack()


## Sur la partition, les coups des attaques blessent à SCORE_DAMAGE (« exact » : déjà réglé). « drain » :
## part des dégâts portés qu'elle reprend en vie (siphon).
func _hurt_player(amount: float, exact := false, drain := 0.0) -> void:
	if not exact and score.phase == phase and on_music_grid():
		amount *= SCORE_DAMAGE
	var p = main.player
	if p.invuln > 0.0 or p.hp <= 0.0:
		return
	var before: float = p.hp
	p.take_hit(amount, self)
	var dealt: float = maxf(0.0, before - p.hp)
	if drain > 0.0 and dealt > 0.0 and not dead:
		var gain := dealt * drain
		hp = minf(max_hp, hp + gain)
		main.fx.text(anchor + Vector2(0, -radius * 2.6), "+%d" % roundi(gain), Color(ARM_TINT[4]), 16, 0.7)


# --- Attaques ---

func _begin(kind: String, strike_at := -1.0) -> void:
	attack = kind
	stage = "annonce"
	Sfx.play("annonce", anchor)
	var p: Vector2 = main.player.position
	var to: Vector2 = p - anchor
	aim = to.normalized() if to.length() > 1.0 else Vector2.DOWN
	match kind:
		"rond":
			_set_timer(ROND["annonce"])
			caps = []
			var n: int = ROND["count"]
			var a0 := _rng.randf() * TAU
			for i in n:
				caps.append(_in_arena(p + Vector2.from_angle(a0 + TAU * i / n) * ROND["ring"], ROND["radius"] * 0.5))
			if phase >= 4:
				for i in n + 4:
					caps.append(_in_arena(p + Vector2.from_angle(a0 + TAU * (i + 0.5) / (n + 4)) * ROND["ring2"], ROND["radius"] * 0.5))
		"poings":
			_set_timer(POINGS["annonce"])
			fist_at = _in_arena(p, POINGS["radius"] * 0.5)
			fists_left = 0
		"balayage":
			_set_timer(BALAYAGE["annonce"])
			sweep_dir = -sweep_dir
			sweep_k = 0.0
		"percee":
			_set_timer(PERCEE["annonce"])
			hole_in = _in_arena(anchor + aim * (radius + 60.0) + aim.orthogonal() * (radius * 0.6 * (1.0 if cycle % 2 == 0 else -1.0)), PERCEE["hole"])
			# Elle ressort toujours par un autre trou : à côté du héros, jamais celui de l'entrée.
			var side := aim.orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0)
			hole_out = _in_arena(p + side * PERCEE["side"], PERCEE["hole"] + 10.0)
			if hole_out.distance_to(hole_in) < PERCEE["hole"] * 3.0:
				hole_out = _in_arena(p - side * PERCEE["side"], PERCEE["hole"] + 10.0)
			run_dir = (p - hole_out).normalized() if hole_out.distance_to(p) > 1.0 else -side
		"ruee":
			_set_timer(RUEE["annonce"])
			bands = []
			var dir := aim.orthogonal()
			var n := 2 if phase >= 5 else 1
			for i in n:
				var off := (float(i) - (n - 1) * 0.5) * RUEE["gap"] * 2.0
				var through := p + aim * off
				bands.append(_chord(through, dir))
		"siphon":
			_set_timer(SIPHON["annonce"])
		"choeur":
			_set_timer(CHOEUR["annonce"])
			rays = []
			for i in 6:
				rays.append(aim.angle() + PI / 6.0 + TAU * i / 6.0)
	_strike_beat = -1.0
	if strike_at >= 0.0 and on_music_grid():
		_strike_beat = strike_at
		_set_timer(maxf(0.0, (_strike_beat - beats_now()) * beat_len()))


func _set_timer(v: float) -> void:
	timer = v
	stage_time = v


func _in_arena(pt: Vector2, margin: float) -> Vector2:
	var to: Vector2 = pt - arena.center
	return arena.center + to.limit_length(maxf(40.0, arena.radius - margin))


## Corde de l'arène passant par « through », dans la direction « dir » : {"a", "b"}.
func _chord(through: Vector2, dir: Vector2) -> Dictionary:
	var o: Vector2 = through - arena.center
	var r: float = arena.radius
	var b := o.dot(dir)
	var c := o.length_squared() - r * r
	var disc := maxf(0.0, b * b - c)
	var s := sqrt(disc)
	return {"a": through + dir * (-b - s), "b": through + dir * (-b + s)}


## Pendant l'annonce, le balayage et la ruée suivent encore le héros, puis se verrouillent.
func _announce_step() -> void:
	if attack == "poings" and timer > stage_time * POINGS_LOCK:
		fist_at = _in_arena(main.player.position, POINGS["radius"] * 0.5)
	if attack in ["balayage", "choeur"] and timer > stage_time * 0.45:
		var to: Vector2 = main.player.position - anchor
		if to.length() > 1.0:
			aim = to.normalized()
			if attack == "choeur":
				for i in 6:
					rays[i] = aim.angle() + PI / 6.0 + TAU * i / 6.0


func _strike() -> void:
	stage = "frappe"
	var p = main.player
	var col := Color(ARM_TINT[maxi(0, int(ARM_OF[attack]))])
	match attack:
		"rond":
			for c in caps:
				if p.position.distance_to(c) < ROND["radius"] + p.radius * 0.5:
					_hurt_player(ROND["damage"] * damage_scale)
					break
			for c in caps:
				main.fx.ring(c, 6.0, ROND["radius"], 0.3, Color(col, 0.85), 4.0)
			_flash("rond")
			main.fx.shake(3.0)
			_end_attack()
		"poings":
			# Le premier poing tombe sur le coup, là où il s'est marqué ; les suivants guettent le héros.
			_slam(fist_at)
			fists_left = POINGS_MORE + (1 if phase >= 5 else 0)
			_fist_timer = 0.0
			var step := _fist_step()
			_set_timer(step * (fists_left - 1) + step * POINGS["lead"] + 0.05)
		"balayage":
			sweep_k = 0.0
			_sweep_hit = false
			_set_timer(BALAYAGE_BEATS * beat_len() if _scored() else BALAYAGE["time"])
		"percee":
			var hit: bool = p.position.distance_to(hole_out) < PERCEE["hole"] + p.radius * 0.5 or _in_line(p.position, hole_out, hole_out + run_dir * PERCEE["length"], PERCEE["width"], p.radius * 0.5)
			if hit:
				_hurt_player(PERCEE["damage"] * damage_scale)
			main.fx.ring(hole_out, 10.0, PERCEE["hole"] * 1.6, 0.35, Color(col, 0.9), 5.0)
			_flash("percee")
			main.fx.shake(4.0)
			_end_attack()
		"ruee":
			for b in bands:
				if _in_line(p.position, b["a"], b["b"], RUEE["width"], p.radius * 0.5):
					_hurt_player(RUEE["damage"] * damage_scale)
					break
			_flash("ruee")
			main.fx.shake(4.0)
			_end_attack()
		"siphon":
			_siphon_tick = 0.0
			_set_timer(SIPHON_BEATS * beat_len() if _scored() else SIPHON["duration"])
		"choeur":
			for a in rays:
				if _in_line(p.position, anchor, anchor + Vector2.from_angle(float(a)) * (arena.radius * 2.2), CHOEUR["width"], p.radius * 0.5):
					_hurt_player(CHOEUR["damage"] * damage_scale)
					break
			_flash("choeur")
			main.fx.shake(6.0)
			main.fx.ring(anchor, radius, radius * 5.0, 0.5, Color(Art.bc("braise"), 0.9), 7.0)
			_end_attack()


func _flash(kind: String) -> void:
	strike_flash = 0.0
	flash_kind = kind


func _strike_step(delta: float) -> void:
	var p = main.player
	match attack:
		"poings":
			_fist_timer -= delta
			if fists_left > 0 and _fist_timer <= 0.0:
				var step := _fist_step()
				_fist_timer = step
				_mark_fist(p.position, step * POINGS["lead"])
				fists_left -= 1
				timer = maxf(timer, step * POINGS["lead"] + 0.05)
			elif fists_left <= 0 and fists.is_empty():
				timer = 0.0
		"balayage":
			sweep_k = clampf(1.0 - timer / maxf(stage_time, 0.01), 0.0, 1.0)
			if not _sweep_hit and _in_beam(p.position, p.radius * 0.5):
				_sweep_hit = true
				_hurt_player(BALAYAGE["damage"] * damage_scale)
		"siphon":
			_siphon_tick -= delta
			var to: Vector2 = anchor - p.position
			if _siphon_tick <= 0.0:
				_siphon_tick = SIPHON["tick"]
				if to.length() < SIPHON["radius"] + p.radius * 0.3:
					_hurt_player(SIPHON["dps"] * SIPHON["tick"] * damage_scale * 2.0, false, SIPHON["drain"])
			if to.length() > radius + p.radius + 10.0 and to.length() < SIPHON["radius"] * 1.7:
				p.position += to.normalized() * SIPHON["pull"] * delta


## Entre deux poings : un temps sur la partition.
func _fist_step() -> float:
	return beat_len() if _scored() else 0.42


## Un poing de pierre s'écrase en « at ».
func _slam(at: Vector2) -> void:
	var p = main.player
	main.fx.shake(3.0)
	main.fx.ring(at, 10.0, POINGS["radius"] * 1.3, 0.3, Color(ARM_TINT[5], 0.9), 5.0)
	if p.position.distance_to(at) < POINGS["radius"] + p.radius * 0.5:
		_hurt_player(POINGS["damage"] * damage_scale)


## Un poing se marque en « at » et frappe « fuse » s plus tard.
func _mark_fist(at: Vector2, fuse: float) -> void:
	fists.append({"pos": _in_arena(at, POINGS["radius"] * 0.5), "fuse": maxf(0.05, fuse), "total": maxf(0.05, fuse), "hit": -1.0})


func _update_fists(delta: float) -> void:
	if fists.is_empty():
		return
	var kept: Array = []
	for f in fists:
		if f["hit"] < 0.0:
			f["fuse"] -= delta
			if f["fuse"] <= 0.0:
				f["hit"] = 0.0
				_slam(f["pos"])
		else:
			f["hit"] += delta
		if f["hit"] < 0.35:
			kept.append(f)
	fists = kept


## Le rayon du balayage, à son avancée.
func beam_angle() -> float:
	return aim.angle() + sweep_dir * BALAYAGE["arc"] * (sweep_k - 0.5)


func _in_beam(pos: Vector2, margin: float) -> bool:
	var to := pos - anchor
	if to.length() > BALAYAGE["reach"] + margin:
		return false
	return absf(angle_difference(beam_angle(), to.angle())) < BALAYAGE["beam"] * 0.5 + margin / maxf(to.length(), 1.0)


static func _in_line(pos: Vector2, a: Vector2, b: Vector2, width: float, margin: float) -> bool:
	var q := Geometry2D.get_closest_point_to_segment(pos, a, b)
	return pos.distance_to(q) < width * 0.5 + margin


func _end_attack() -> void:
	attack = ""
	stage = ""
	gap = PHASES[phase]["gap"]
	_strike_beat = -1.0


# --- Batterie ---

func _drum(kind: String, fuse: float, flood: bool) -> void:
	var pw: Dictionary = DRUMS_POWER[phase]
	match kind:
		"onde":
			_launch_wave(fuse, flood)
		"pouls":
			_launch_wave(fuse, false, true)
		"roulement":
			_embers(maxi(int(pw["roll"]), 4 if flood else 0))
		"aiguille":
			_spark(int(pw["spark"]) + (1 if flood else 0))
		"piqure":
			_prick(fuse, maxi(int(pw["prick"]), 1))


func _launch_wave(fuse: float, flood: bool, small := false) -> void:
	if waves.size() >= DRUM_WAVE["max"]:
		return
	var to: Vector2 = main.player.position - anchor
	var base := to.angle() if to.length() > 1.0 else PI / 2.0
	if small:
		base = _roll_spin + float(_wave_count) * 0.9
	elif _wave_count % 2 == 1:
		base += (DRUM_WAVE["gap"] * 0.5 + DRUM_WAVE["step"]) * (1.0 if _wave_count % 4 == 1 else -1.0)
	if flood:
		base += 0.35 * sin(float(_wave_count))
	var gaps: Array = []
	for i in DRUM_WAVE["gaps"]:
		gaps.append(base + TAU * i / DRUM_WAVE["gaps"])
	var reach := float(DRUMS_POWER[phase]["pulse"]) if small else INF
	waves.append({"r": radius * 0.9, "fuse": maxf(0.0, fuse), "total": maxf(0.05, fuse), "gaps": gaps, "hit": false, "reach": reach, "small": small, "born": -1.0})
	if not small:
		_wave_count += 1


func _embers(arms: int) -> void:
	if arms <= 0:
		return
	_roll_spin += EMBER["spin"]
	var to: Vector2 = main.player.position - anchor
	var base := (to.angle() if to.length() > 1.0 else 0.0) + _roll_spin
	for i in arms:
		var dir := Vector2.from_angle(base + TAU * i / arms)
		shots.append({"pos": anchor + dir * radius * 0.8 + Vector2(0, -radius * 0.5), "vel": dir * EMBER["speed"], "r": EMBER["radius"], "dmg": EMBER["damage"], "kind": "escarbille"})


func _spark(n: int) -> void:
	if n <= 0:
		return
	_spark_angle += SPARK["step"]
	for i in n:
		var dir := Vector2.from_angle(_spark_angle + TAU * i / n)
		shots.append({"pos": anchor + dir * radius * 0.75 + Vector2(0, -radius * 0.5), "vel": dir * SPARK["speed"], "r": SPARK["radius"], "dmg": SPARK["damage"], "kind": "braise"})


func _prick(fuse: float, n := 1) -> void:
	var p: Vector2 = main.player.position
	var a0 := _rng.randf() * TAU
	for i in n:
		if pricks.size() >= PRICK["max"]:
			return
		var at := p + Vector2.from_angle(a0 + TAU * i / n) * _rng.randf_range(PRICK["near"], PRICK["far"])
		pricks.append({"pos": _in_arena(at, PRICK["radius"]), "fuse": maxf(0.05, fuse), "total": maxf(0.05, fuse), "burst": -1.0})


func _update_shots(delta: float) -> void:
	if shots.is_empty():
		return
	var p = main.player
	var limit: float = arena.radius + 40.0
	var kept: Array = []
	for s in shots:
		s["pos"] += s["vel"] * delta
		var pos: Vector2 = s["pos"]
		if pos.distance_to(p.position) < float(s["r"]) + p.radius and p.invuln <= 0.0:
			_hurt_player(float(s["dmg"]) * damage_scale, true)
			continue
		if pos.distance_squared_to(arena.center) < limit * limit:
			kept.append(s)
	shots = kept


func _update_pricks(delta: float) -> void:
	if pricks.is_empty():
		return
	var p = main.player
	var kept: Array = []
	for r in pricks:
		if r["burst"] < 0.0:
			r["fuse"] -= delta
			if r["fuse"] <= 0.0:
				r["burst"] = 0.0
				if p.position.distance_to(r["pos"]) < PRICK["radius"] + p.radius * 0.5 and p.invuln <= 0.0:
					_hurt_player(PRICK["damage"] * damage_scale, true)
		else:
			r["burst"] += delta
		if r["burst"] < PRICK["burst"]:
			kept.append(r)
	pricks = kept


func _in_wave_gap(wv: Dictionary, pos: Vector2, margin: float) -> bool:
	var to := pos - anchor
	var d := maxf(to.length(), 1.0)
	for g in wv["gaps"]:
		if absf(angle_difference(float(g), to.angle())) < DRUM_WAVE["gap"] * 0.5 - margin / d:
			return true
	return false


func _update_waves(delta: float) -> void:
	if waves.is_empty():
		return
	var p = main.player
	var limit: float = arena.radius + anchor.distance_to(arena.center) + DRUM_WAVE["width"]
	var kept: Array = []
	for wv in waves:
		if wv["fuse"] > 0.0:
			wv["fuse"] -= delta
			if wv["fuse"] <= 0.0:
				drum_flash = 0.0
				wv["born"] = t
				if not wv["small"]:
					main.fx.shake(1.5)
			kept.append(wv)
			continue
		var small: bool = wv["small"]
		var r0: float = wv["r"]
		var r1: float = r0 + DRUM_WAVE["speed"] * delta
		wv["r"] = r1
		var d: float = p.position.distance_to(anchor)
		var half: float = (PULSE["width"] if small else DRUM_WAVE["width"]) * 0.5 + p.radius * 0.6
		if not wv["hit"] and d > r0 - half and d < r1 + half and r0 < float(wv["reach"]) and not _in_wave_gap(wv, p.position, p.radius * 0.5):
			if p.invuln <= 0.0:
				wv["hit"] = true
				_hurt_player((PULSE["damage"] if small else DRUM_WAVE["damage"]) * damage_scale, true)
		if r1 < minf(limit, float(wv["reach"]) + 40.0):
			kept.append(wv)
	waves = kept


func _enter_phase(n: int) -> void:
	phase = n
	score.reset()
	transition = PHASE_PAUSE
	cycle = 0
	gap = 0.3
	main.fx.ring(anchor, radius, 520.0, 0.8, Color(Art.bc("braise"), 0.9), 9.0)
	# Le bras qui s'éveille jette ses éclats de couleur.
	for i in AWAKE[n]:
		if not (i in AWAKE[n - 1]):
			var at := anchor + RacineArt.tip(i, 1) * art_h() / 100.0
			main.fx.ring(at, 8.0, 90.0, 0.6, Color(ARM_TINT[i], 0.95), 5.0)
	if laws != null:
		laws.set_phase(n)
	if n >= 5 and not arena.shrinking and arena.radius >= arena.max_radius:
		arena.start_shrink()


func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best := INF
	for s in shots:
		var v: Vector2 = s["vel"]
		var u := clampf((pos - s["pos"]).dot(v) / v.length_squared(), 0.0, 1.5)
		if (s["pos"] + v * u).distance_to(pos) < float(s["r"]) + margin:
			best = minf(best, u)
	for r in pricks:
		if r["burst"] < 0.0 and pos.distance_to(r["pos"]) < PRICK["radius"] + margin:
			best = minf(best, maxf(0.0, r["fuse"]))
	for f in fists:
		if f["hit"] < 0.0 and pos.distance_to(f["pos"]) < POINGS["radius"] + margin:
			best = minf(best, maxf(0.0, f["fuse"]))
	for wv in waves:
		var dw := pos.distance_to(anchor)
		if dw > float(wv["reach"]) + margin:
			continue
		var ahead: float = dw - float(wv["r"])
		if ahead > -DRUM_WAVE["width"] - margin and not _in_wave_gap(wv, pos, margin):
			best = minf(best, maxf(0.0, wv["fuse"]) + maxf(0.0, ahead - margin) / DRUM_WAVE["speed"])
	var d := pos.distance_to(anchor)
	var wait := timer if stage == "annonce" else 0.0
	match attack:
		"rond":
			for c in caps:
				if pos.distance_to(c) < ROND["radius"] + margin:
					best = minf(best, wait)
		"poings":
			if stage == "annonce" and pos.distance_to(fist_at) < POINGS["radius"] + margin:
				best = minf(best, timer)
			if fists_left > 0 and pos.distance_to(main.player.position) < POINGS["radius"] + margin:
				# Les poings suivants tombent là où l'on se tient : ne pas rester sur place.
				best = minf(best, wait + 0.6)
		"balayage":
			# Le rayon balaie le secteur d'un bord à l'autre : un point est touché quand il y arrive, et
			# plus du tout une fois dépassé (se glisser derrière lui).
			var to := pos - anchor
			var half: float = BALAYAGE["arc"] * 0.5
			var w: float = BALAYAGE["beam"] * 0.5 + margin / maxf(to.length(), 1.0)
			var off := angle_difference(aim.angle(), to.angle())
			if to.length() < BALAYAGE["reach"] + margin and absf(off) < half + w:
				var k_pos: float = off * sweep_dir / BALAYAGE["arc"] + 0.5
				var k_w: float = w / BALAYAGE["arc"]
				var sweeping := stage == "frappe"
				var k_now: float = sweep_k if sweeping else 0.0
				var dur: float = stage_time if sweeping else (BALAYAGE_BEATS * beat_len() if _scored() else BALAYAGE["time"])
				if k_pos + k_w >= k_now:
					best = minf(best, wait + maxf(0.0, k_pos - k_w - k_now) * dur)
		"percee":
			if stage == "annonce" and (pos.distance_to(hole_out) < PERCEE["hole"] + margin or _in_line(pos, hole_out, hole_out + run_dir * PERCEE["length"], PERCEE["width"], margin)):
				best = minf(best, timer)
		"ruee":
			for b in bands:
				if _in_line(pos, b["a"], b["b"], RUEE["width"], margin):
					best = minf(best, wait)
		"siphon":
			if d < SIPHON["radius"] + margin:
				best = minf(best, wait)
		"choeur":
			for a in rays:
				if _in_line(pos, anchor, anchor + Vector2.from_angle(float(a)) * (arena.radius * 2.2), CHOEUR["width"], margin):
					best = minf(best, wait)
	if d < radius + margin + 20.0:
		best = minf(best, 0.0)
	return best


func _clear_attacks() -> void:
	attack = ""
	stage = ""
	caps = []
	fists = []
	bands = []
	rays = []
	shots = []
	waves = []
	pricks = []
	if laws != null:
		laws.clear()


## Robot (etage_arene.gd › bot_input) : sous les poings (chacun tombe là où se tenait le héros un temps
## et demi plus tôt), ne jamais s'arrêter ni revenir sur ses pas : tourner autour d'elle d'un même sens.
func bot_move(p) -> Vector2:
	if attack != "poings":
		return Vector2.ZERO
	# Autour du pivot, à portée de coup (un tour de ~1000 px : le poing tombe loin derrière).
	var rel: Vector2 = p.position - anchor
	var ring := clampf(radius + p.attack_range() * 0.6, radius + 60.0, arena.radius - 60.0)
	var tangent := rel.orthogonal().normalized()
	var radial := -rel.normalized() * clampf((rel.length() - ring) / 80.0, -1.0, 1.0)
	return (tangent + radial).normalized()


## Robot : le premier poing se fige trop tard pour le fuir à pied (0,36 s, rayon 76 px) : l'esquive au
## moment où il tombe.
func bot_dash(p) -> bool:
	return attack == "poings" and stage == "annonce" and timer < 0.1 and p.position.distance_to(fist_at) < POINGS["radius"] + p.radius + 20.0


## Le robot tourne autour d'elle, hors du siphon quand il s'annonce.
func bot_ring(arena_radius: float) -> float:
	var ring := minf(300.0, arena_radius - 70.0)
	if attack == "siphon" and arena_radius - 50.0 > SIPHON["radius"] + 40.0:
		ring = SIPHON["radius"] + 80.0
	return ring


# --- Dessin ---
#
# Le pivot, le sol et chaque bras sont cuits à part (boss_body_cache.gd) ; les bras endormis sont
# assombris (modulés), celui qui porte l'attaque se lève à l'annonce, et tous se lèvent en phase 5. Le
# corps se gonfle sur les grosses caisses et tremble pendant la charge du drop.

var _caches := {}


## Hauteur du dessin (Ink.frame : unités de la planche × h / 100).
func art_h() -> float:
	return RacineArt.HEIGHT * ART_SCALE * radius / BODY_RADIUS


func _cache(key: String, part: String, i := 0) -> BodyCache:
	if not _caches.has(key):
		var h := art_h()
		var b := RacineArt.box(part, i)
		_caches[key] = BodyCache.new(self, Rect2(b.position * h / 100.0, b.size * h / 100.0), func(ci, p): RacineArt.draw(ci, Vector2.ZERO, h, p))
	return _caches[key]


## Pose d'un bras : 0 enroulé (endormi), 1 déployé, 2 levé (son geste annoncé, ou la phase 5).
func arm_pose(i: int) -> int:
	if dead or not arm_awake(i):
		return 0
	if phase >= 5:
		return 2
	if attack != "" and (ARM_OF.get(attack, -2) == i or ARM_OF.get(attack, -2) == -1):
		return 2 if stage == "annonce" else 1
	return 1


func _draw() -> void:
	var h := art_h()
	var live := 0.0 if dead else 1.0
	var die := clampf(dying / death_time, 0.0, 1.0) if dead else 0.0
	var b := sin(t * TAU / 4.2) * live
	var swell := 0.03 * charge_energy() * charge_pulse() + 0.05 * charge_overflow()
	if drum_flash >= 0.0:
		swell += 0.03 * (1.0 - drum_flash)
	var feet := Vector2(0, radius * 0.3)
	var direct := frozen or BodyCache.headless()
	var mod := Color.WHITE
	if hit_flash > 0.0:
		mod = Color(1.9, 1.8, 1.6)
	elif poison_time > 0.0:
		mod = Color(0.88, 0.78, 1.0)
	mod.a = 1.0 - die
	var rage := 1.0 if phase >= 5 and not dead else 0.0
	draw_exalt_aura(self, Vector2(0, -h * 0.9), h * 0.7)
	_paint("sol", {"part": "sol", "rage": rage}, feet, Transform2D.IDENTITY, Color(1, 1, 1, 1.0 - die), direct)
	var body := Transform2D(0.0, Vector2(1.0 + 0.008 * b, 1.0 + 0.01 * b) * (1.0 + swell), 0.0, charge_jitter() + Vector2(0, h * 0.4 * Anim.ease_in(die)))
	for i in [0, 1]:
		_paint_arm(i, feet, body, mod, direct, h)
	var pivot_pose := 0 if intro > intro_time * 0.6 else (2 if rage > 0.0 else 1)
	_paint("pivot%d" % pivot_pose, {"part": "pivot", "pose": pivot_pose}, feet, body, mod, direct)
	for i in range(2, 6):
		_paint_arm(i, feet, body, mod, direct, h)
	if not dead:
		RacineArt.draw(self, feet, h, {"part": "vivant", "t": t, "rage": rage, "n": 24 + 8 * phase})
	if charge >= 0.0 and not dead:
		var e := charge_energy()
		Ink.halo(self, feet + RacineArt.EYE * h / 100.0, radius * (0.35 + 0.9 * e + 0.25 * charge_pulse() + 0.6 * charge_overflow()), Art.bc("braise"), 0.6 + 1.6 * e + 0.8 * charge_pulse())


func _paint_arm(i: int, feet: Vector2, body: Transform2D, mod: Color, direct: bool, h: float) -> void:
	var pose := arm_pose(i)
	var m := mod
	if not arm_awake(i) or dead:
		m = Color(mod.r * 0.5, mod.g * 0.46, mod.b * 0.46, mod.a)
	# Le bras ondule autour de son épaule (la cuisson est immobile).
	var sh: Vector2 = feet + RacineArt.SHOULDERS[i] * h / 100.0
	var sway := 0.04 * sin(t * 1.3 + i * 1.7) * (1.0 if pose > 0 else 0.3)
	if dead:
		sway += 0.25 * Anim.ease_in(clampf(dying / death_time, 0.0, 1.0)) * (1.0 if sh.x > 0.0 else -1.0)
	var xf := body * Transform2D(sway, sh) * Transform2D(0.0, -sh)
	_paint("bras%d_%d" % [i, pose], {"part": "bras", "i": i, "pose": pose}, feet, xf, m, direct, "bras%d" % i, i)


func _paint(key: String, p: Dictionary, feet: Vector2, xf: Transform2D, mod: Color, direct: bool, cache_key := "", i := 0) -> void:
	var part := str(p["part"])
	var ck := cache_key if cache_key != "" else part
	draw_set_transform_matrix(xf)
	if direct:
		RacineArt.draw(self, feet, art_h(), p)
	else:
		var c := _cache(ck, part, i)
		var tex: Texture2D = c.texture(key, p)
		if tex != null:
			c.draw(self, feet, tex, mod)
		else:
			RacineArt.draw(self, feet, art_h(), p)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _announce_k() -> float:
	if stage != "annonce" or stage_time <= 0.0:
		return 0.0
	return clampf(1.0 - timer / stage_time, 0.0, 1.0)


func draw_marks(c: CanvasItem) -> void:
	var k := _announce_k()
	match attack:
		"rond":
			for p in caps:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": ROND["radius"]}, k, -1.0, t)
		"poings":
			if stage == "annonce":
				Art.telegraph(c, {"type": "cercle", "centre": fist_at, "rayon": POINGS["radius"]}, k, -1.0, t)
		"balayage":
			if stage == "annonce":
				Art.telegraph(c, {"type": "cone", "centre": anchor, "direction": aim.angle(), "ouverture": BALAYAGE["arc"] + BALAYAGE["beam"], "rayon": _reach()}, k, -1.0, t)
			else:
				Art.telegraph(c, {"type": "cone", "centre": anchor, "direction": beam_angle(), "ouverture": BALAYAGE["beam"], "rayon": _reach()}, 1.0, sweep_k, t)
		"percee":
			if stage == "annonce":
				_draw_hole(c, hole_in, 0.6 + 0.4 * k, false)
				_draw_hole(c, hole_out, k, true)
				Art.telegraph(c, {"type": "cercle", "centre": hole_out, "rayon": PERCEE["hole"]}, k, -1.0, t)
				Art.telegraph(c, {"type": "ligne", "de": hole_out, "a": hole_out + run_dir * PERCEE["length"], "largeur": PERCEE["width"]}, k, -1.0, t)
		"ruee":
			for b in bands:
				Art.telegraph(c, {"type": "ligne", "de": b["a"], "a": b["b"], "largeur": RUEE["width"]}, k, -1.0, t)
		"siphon":
			if stage == "annonce":
				Art.telegraph(c, {"type": "cercle", "centre": anchor, "rayon": SIPHON["radius"]}, k, -1.0, t)
			else:
				var u := 1.0 - timer / maxf(stage_time, 0.01)
				Art.telegraph(c, {"type": "cercle", "centre": anchor, "rayon": SIPHON["radius"]}, 1.0, u, t)
				for i in 12:
					var a := TAU * i / 12.0 + t * 0.6
					var f := fposmod(t * 1.4 + i * 0.37, 1.0)
					c.draw_circle(anchor + Vector2.from_angle(a) * SIPHON["radius"] * (1.0 - f), 3.0, Color(ARM_TINT[4], 0.8 * sin(PI * f)))
		"choeur":
			for a in rays:
				Art.telegraph(c, {"type": "ligne", "de": anchor, "a": anchor + Vector2.from_angle(float(a)) * _reach(), "largeur": CHOEUR["width"]}, k, -1.0, t)
	for f in fists:
		if f["hit"] < 0.0:
			Art.telegraph(c, {"type": "cercle", "centre": f["pos"], "rayon": POINGS["radius"]}, 1.0 - clampf(f["fuse"] / maxf(float(f["total"]), 0.01), 0.0, 1.0), -1.0, t)
	_draw_waves(c)
	for r in pricks:
		if r["burst"] < 0.0:
			Art.telegraph(c, {"type": "cercle", "centre": r["pos"], "rayon": PRICK["radius"]}, 1.0 - clampf(r["fuse"] / maxf(float(r["total"]), 0.01), 0.0, 1.0), -1.0, t)
	if strike_flash >= 0.0:
		var f := strike_flash / 0.4
		match flash_kind:
			"rond":
				for p in caps:
					Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": ROND["radius"]}, 1.0, f, t)
			"ruee":
				for b in bands:
					Art.telegraph(c, {"type": "ligne", "de": b["a"], "a": b["b"], "largeur": RUEE["width"]}, 1.0, f, t)
			"percee":
				Art.telegraph(c, {"type": "ligne", "de": hole_out, "a": hole_out + run_dir * PERCEE["length"], "largeur": PERCEE["width"]}, 1.0, f, t)
			"choeur":
				for a in rays:
					Art.telegraph(c, {"type": "ligne", "de": anchor, "a": anchor + Vector2.from_angle(float(a)) * _reach(), "largeur": CHOEUR["width"]}, 1.0, f, t)


## Portée d'un rayon : jusqu'au bord de l'arène du côté le plus loin.
func _reach() -> float:
	return arena.radius + anchor.distance_to(arena.center)


## Trou du Rhizome dans le sol (entrée, ou sortie qui se soulève).
func _draw_hole(c: CanvasItem, at: Vector2, k: float, out: bool) -> void:
	var r: float = PERCEE["hole"] * (0.6 + 0.4 * k)
	c.draw_set_transform(at, 0.0, Vector2(1.0, 0.55))
	c.draw_circle(Vector2.ZERO, r + 3.0, Art.c("contour"))
	c.draw_circle(Vector2.ZERO, r, D.c(4, "tache"))
	if out:
		for i in 7:
			var a := TAU * i / 7.0 + 0.3
			c.draw_line(Vector2.from_angle(a) * r, Vector2.from_angle(a) * (r + 10.0 + 8.0 * k), Color(D.c(4, "sol_clair"), 0.9), 4.0, true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_waves(c: CanvasItem) -> void:
	if waves.is_empty():
		return
	var danger := Art.c("danger")
	var ash := D.c(4, "cendre")
	var ember := Art.bc("braise")
	var half: float = DRUM_WAVE["gap"] * 0.5
	for wv in waves:
		var gaps: Array = wv["gaps"].duplicate()
		gaps.sort()
		var fuse: float = wv["fuse"]
		var k := 1.0 - clampf(fuse / float(wv["total"]), 0.0, 1.0) if fuse > 0.0 else 1.0
		var small: bool = wv["small"]
		var r: float = wv["r"] if fuse <= 0.0 else radius * (0.9 + 1.4 * (1.0 - k))
		var reach: float = minf(_reach(), float(wv["reach"]))
		var w: float = PULSE["width"] if small else DRUM_WAVE["width"]
		var fade := 1.0
		if fuse <= 0.0:
			fade = clampf((reach + w - r) / (40.0 if small else 80.0), 0.0, 1.0)
		for i in gaps.size():
			var a0: float = float(gaps[i]) + half
			var a1: float = float(gaps[(i + 1) % gaps.size()]) - half
			if a1 <= a0:
				a1 += TAU
			var segs := maxi(4, int((a1 - a0) * (6.0 if small else 12.0)))
			if fuse > 0.0:
				c.draw_arc(anchor, r, a0, a1, segs, Color(danger, 0.25 + 0.55 * k), Art.TRAIT * (1.0 + k), true)
				continue
			c.draw_arc(anchor, r, a0, a1, segs, Color(ash, 0.3 * fade), w, true)
			c.draw_arc(anchor, r - w * 0.25, a0, a1, segs, Color(ember, 0.45 * fade), Art.TRAIT_FIN, true)
			c.draw_arc(anchor, r + w * 0.5, a0, a1, segs, Color(danger, 0.8 * fade), Art.TRAIT_FIN, true)


## Projectiles, radicelles, gestes qui frappent (tête du Rhizome, cendre de la ruée, rayon du
## balayage, poings), au-dessus des personnages.
func draw_overlay(c: CanvasItem) -> void:
	var ink := Art.c("contour")
	var ember := Art.bc("braise")
	for r in pricks:
		if r["burst"] >= 0.0:
			var kp := clampf(r["burst"] / PRICK["burst"], 0.0, 1.0)
			var pos: Vector2 = r["pos"]
			var up := sin(PI * kp)
			for j in 3:
				var a := -PI / 2.0 + (j - 1) * 0.55 + pos.x * 0.001
				var tip := pos + Vector2.from_angle(a) * PRICK["radius"] * (0.5 + 0.6 * up)
				c.draw_line(pos, tip, ink, 4.0, true)
				c.draw_line(pos, tip, D.c(4, "bois"), 2.2, true)
	for s in shots:
		var p: Vector2 = s["pos"]
		var rr: float = s["r"]
		var dv: Vector2 = s["vel"].normalized()
		c.draw_circle(p, rr + 1.6, ink)
		c.draw_line(p, p - dv * rr * 2.4, Color(ember, 0.6), rr, true)
		c.draw_circle(p, rr, ember if s["kind"] == "braise" else D.c(4, "cendre"))
		c.draw_circle(p, rr * 0.45, Color(1.0, 0.9, 0.7, 0.9))
	for f in fists:
		if f["hit"] >= 0.0:
			# Le poing de pierre tombe et s'écrase : un bloc qui s'aplatit, des éclats.
			var kf := clampf(f["hit"] / 0.35, 0.0, 1.0)
			var pos: Vector2 = f["pos"]
			var col := Color(ARM_TINT[5])
			c.draw_set_transform(pos, 0.0, Vector2(1.0, 0.6 + 0.3 * (1.0 - kf)))
			c.draw_circle(Vector2.ZERO, POINGS["radius"] * 0.5 + 2.0, Color(ink, 1.0 - kf))
			c.draw_circle(Vector2.ZERO, POINGS["radius"] * 0.5, Color(D.c(3, "roche"), 1.0 - kf))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
			for j in 6:
				var a := TAU * j / 6.0 + pos.x
				c.draw_circle(pos + Vector2.from_angle(a) * POINGS["radius"] * (0.5 + 0.6 * kf), 3.5 * (1.0 - kf) + 1.0, col)
	if attack == "balayage" and stage == "frappe":
		var a := beam_angle()
		var tip := anchor + Vector2.from_angle(a) * _reach()
		c.draw_line(anchor, tip, Color(ARM_TINT[1], 0.35), 26.0, true)
		c.draw_line(anchor, tip, Color(1.0, 0.97, 0.85, 0.8), 6.0, true)
	if strike_flash >= 0.0:
		var f := strike_flash / 0.4
		match flash_kind:
			"percee":
				# La tête du Rhizome jaillit du trou et file droit devant.
				var head := hole_out + run_dir * PERCEE["length"] * Anim.ease_out(f)
				var neck := PackedVector2Array()
				for j in 8:
					var u := j / 7.0
					neck.append(hole_out.lerp(head, u) + run_dir.orthogonal() * sin(u * PI * 2.0 + t * 8.0) * 8.0)
				c.draw_polyline(neck, ink, 20.0, true)
				c.draw_polyline(neck, Color(ARM_TINT[2]).darkened(0.35), 14.0, true)
				c.draw_circle(head, 16.0, ink)
				c.draw_circle(head, 13.0, Color(ARM_TINT[2]))
			"ruee":
				# La cendre file d'un bord à l'autre.
				for b in bands:
					var front: Vector2 = b["a"].lerp(b["b"], Anim.ease_out(f))
					for j in 10:
						var q: Vector2 = b["a"].lerp(front, j / 9.0) + Vector2(0, sin(j * 2.3 + t * 9.0) * RUEE["width"] * 0.3)
						c.draw_circle(q, 6.0 + 4.0 * (j % 3), Color(D.c(4, "cendre"), 0.7 * (1.0 - f)))
			"choeur":
				for a in rays:
					var tip := anchor + Vector2.from_angle(float(a)) * _reach()
					c.draw_line(anchor, tip, Color(ember, 0.7 * (1.0 - f)), CHOEUR["width"] * (1.0 - f) + 2.0, true)


## Endormie : le pivot clos, bras enroulés, un peu au nord du centre de l'arène.
static func draw_sleeper(a: Node2D) -> void:
	RacineArt.draw_sleeper(a, a.center + OFFSET + Vector2(0, BODY_RADIUS * 0.3), RacineArt.HEIGHT * ART_SCALE, a.t)


## Vaincue : la racine vivante de l'Arbre sort de la souche.
static func draw_victory(a: Node2D) -> void:
	RacineArt.draw_healed(a, a.center + OFFSET + Vector2(0, BODY_RADIUS * 0.3), RacineArt.HEIGHT * ART_SCALE, a.t)
