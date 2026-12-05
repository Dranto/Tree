## Le Saule exsangue, boss de la région de Sève : un saule pleureur flétri planté au milieu de son
## étang, qui boit la vie de la vallée. Nommé dans data/regions/seve.json › boss.
##
## Trois phases (100–66 %, 66–33 %, 33–0 % de sa vie). Chaque coup est annoncé avant de frapper
## (Art.telegraph, charte § 6) et ses rideaux de branches se soulèvent ou frémissent pendant
## l'annonce. Il boit : tout coup qu'il porte lui rend de la vie (« drain »), un texte vert le dit.
##   - racines  : des cercles se marquent sous le joueur, puis des racines-siphons en jaillissent
##                (sortir des cercles) ;
##   - rideau   : il balaie devant lui de ses branches (cône au sol vers le joueur) : passer derrière
##                ou reculer ;
##   - graines  : un éventail de graines lourdes tiré vers le joueur, deux ou trois fois ;
##   - siphon   (dès la phase 2) : un grand cercle autour de lui ; il y boit tout ce qui reste
##                dedans pendant deux secondes : s'éloigner ;
##   - invocation (dès la phase 2) : des Sangsues de vase sortent de l'étang (pas en rouge : ce n'est
##                pas un coup) ;
##   - phase 3 : l'étang se vide et l'arène se resserre (boss_arena.gd) ; plus de racines à la fois.
## Cycle 2 et après (New Game+, BossBase › cycle exalté) :
##   - liane (attaque nouvelle) : une liane-sangsue vise le joueur (couloir au sol), puis s'accroche
##                s'il y est resté : tant qu'elle tient, il boit ; s'éloigner assez la rompt ;
##   - phase 4 exaltée (« le Saule se gorge ») : lianes plus souvent, et son siphon aspire le joueur
##                vers le tronc pendant qu'il boit.
## Sa mort : les rideaux tombent, le tronc se fend et rend l'eau bue ; à sa place, une source claire
## et un jeune saule (draw_victory).
##
## Au rythme de son morceau (seve.wav d'Antoine, 165 BPM, sol mineur ; assets/music/hand/seve.json) :
## la nappe monte sous la musique du monde à l'approche de son étang, il charge pendant la montée
## d'avant le drop et frappe sur le drop. Chaque phase a sa variation du morceau (la première, puis la
## mélodie, puis la plus dense) et joue une partition (SCORE, boss_score.gd) : des phrases de quatre
## mesures, chaque attaque frappe sur son temps (une par mesure environ, sur la caisse claire ou la
## grosse caisse ; les graines en croches, le siphon boit trois temps) ; par-dessus, la batterie
## elle-même attaque (DRUMS_POWER) : ses grosses caisses font courir des ondes de sève à brèches sur
## l'étang (ou un frisson court), ses caisses claires des gouttes en spirale, ses charlestons des
## gouttelettes en jet tournant et ses caisses douces de petites racines qui percent autour du joueur.
## Chaque phase en joue plus, jusqu'à la phase exaltée. Sans morceau, l'ordre de PHASES.
##
## Le socle (vie, phases, états, mort, interface d'ennemi) est dans boss_base.gd.
extends BossBase

const BossScore = preload("res://scripts/boss_score.gd")

const PHASE_LIMITS := [0.66, 0.33]
## Par phase : pause entre deux attaques, ordre des attaques et ampleur.
const PHASES := {
	1: {"gap": 1.3, "order": ["racines", "graines", "rideau", "racines", "graines"], "roots": 3, "volleys": 2, "seeds": 7},
	2: {"gap": 1.1, "order": ["graines", "invocation", "racines", "siphon", "rideau"], "roots": 4, "volleys": 2, "seeds": 9, "minions": 2},
	3: {"gap": 0.9, "order": ["racines", "rideau", "siphon", "graines", "invocation", "racines"], "roots": 5, "volleys": 3, "seeds": 9, "minions": 2},
	# Phase exaltée (cycle 2 et après seulement).
	4: {"gap": 0.85, "order": ["liane", "siphon", "racines", "liane", "graines", "rideau"], "roots": 5, "volleys": 3, "seeds": 9, "minions": 2},
}
## Attaque nouvelle du cycle exalté (BossBase).
const EXALTED_ATTACK := "liane"
## Liane-sangsue : couloir visé (largeur, portée), puis accrochée « duration » s au plus ; elle boit
## « dps » et se rompt au-delà de « break » px du tronc.
const VINE := {"annonce": 0.9, "width": 46.0, "range": 430.0, "break": 470.0, "duration": 2.4, "tick": 0.4, "dps": 10.0}
## Phase exaltée : le siphon tire le joueur vers le tronc (px/s).
const SIPHON_PULL := 70.0
const ROOTS := {"annonce": 1.0, "radius": 64.0, "spread": 180.0, "damage": 18.0, "flash": 0.35}
const CURTAIN := {"annonce": 0.95, "radius": 330.0, "opening": 1.5, "damage": 22.0, "flash": 0.3}
const SEEDS := {"annonce": 0.85, "between": 0.42, "damage": 12.0, "speed": 290.0, "radius": 10.0, "spread": 0.18}
const SIPHON := {"annonce": 1.1, "radius": 220.0, "duration": 2.0, "tick": 0.5, "dps": 14.0}
const SUMMON := {"annonce": 1.0, "max_alive": 4, "kind": "sangsue_vase"}
## Part des dégâts portés qu'il reprend en vie.
const DRAIN := 2.0
const PHASE_PAUSE := 1.4

# --- Partition sur son morceau (boss_score.gd ; boss_sync.gd : horloge audio, ou temps du jeu sans son) ---
# Une phrase = quatre mesures (16 temps), une attaque par mesure environ, sur la caisse claire (temps 1
# et 3 de la mesure) ou la grosse caisse ; « coups » : [temps de la phrase, attaque] ; l'annonce part
# ANNOUNCE_BEATS temps avant. « ondes » : mesures de la phrase où les grosses caisses lancent de vraies
# ondes (sinon celles de DRUMS_POWER) ; « deluge » : toute la batterie, au plus fort.
# Une attaque qui dure (graines : une croche par salve ; siphon : SIPHON_BEATS ; liane : VINE_BEATS)
# finit plus de deux temps avant le coup suivant (sinon il serait sauté : tests).
const SCORE := {
	# Première variation (17-24).
	1: {"loop": "boucle_1", "phrases": [
		{"coups": [[1, "racines"], [5, "graines"], [9, "rideau"], [13, "graines"]]},
		{"coups": [[1, "rideau"], [5, "racines"], [9, "graines"], [13, "racines"]]},
	]},
	# Deuxième variation (33-40, la mélodie) : le siphon et l'invocation.
	2: {"loop": "boucle_2", "phrases": [
		{"coups": [[1, "graines"], [5, "siphon"], [11, "racines"], [15, "rideau"]]},
		{"coups": [[2, "invocation"], [5, "racines"], [9, "graines"], [13, "rideau"]], "ondes": [0, 2]},
	]},
	# Troisième variation (49-56, la plus dense).
	3: {"loop": "boucle_3", "phrases": [
		{"coups": [[1, "racines"], [4, "graines"], [9, "rideau"], [12, "siphon"]]},
		{"coups": [[1, "graines"], [6, "racines"], [9, "invocation"], [13, "rideau"]], "ondes": [0, 1, 2]},
	]},
	# Phase exaltée (49-64) : la liane, et la dernière phrase lâche toute la batterie.
	4: {"loop": "boucle_4", "phrases": [
		{"coups": [[1, "liane"], [9, "graines"], [14, "racines"]]},
		{"coups": [[2, "siphon"], [8, "rideau"], [11, "graines"]]},
		{"coups": [[1, "liane"], [9, "racines"], [12, "graines"]]},
		{"coups": [[1, "graines"], [6, "liane"], [14, "rideau"]], "deluge": true},
	]},
}
## Ce que la batterie déclenche, phase par phase (boss_score.gd) : grosses caisses → ondes de sève
## (« ondes » : mesures où elles courent jusqu'au mur ; ailleurs un frisson qui s'éteint à « pulse » px),
## caisses claires → gouttes en spirale (« roll » bras, sur les doubles croches multiples de
## « roll_grid »), charlestons → gouttelettes en jet tournant (« spark »), caisses douces → petites
## racines autour du joueur (« prick ») : les percussions discrètes attaquent dès la phase 1.
const DRUMS_POWER := {
	1: {"ondes": [], "pulse": 200.0, "roll": 1, "roll_grid": 4, "spark": 1, "spark_grid": 2, "prick": 1},
	2: {"ondes": [0], "pulse": 240.0, "roll": 2, "roll_grid": 4, "spark": 1, "spark_grid": 2, "prick": 1},
	3: {"ondes": [0], "pulse": 280.0, "roll": 2, "roll_grid": 1, "spark": 2, "spark_grid": 2, "prick": 2},
	4: {"ondes": [0, 1, 2, 3], "pulse": 320.0, "roll": 3, "roll_grid": 1, "spark": 2, "spark_grid": 1, "prick": 2},
}
## Annonce (en temps) de chaque attaque de la partition ; annonce des coups de batterie qui en ont une.
const ANNOUNCE_BEATS := {"racines": 3, "rideau": 3, "graines": 2, "siphon": 3, "invocation": 3, "liane": 3}
const DRUM_LEAD := {"onde": 2.0, "pouls": 1.0, "piqure": 2.0}
## Sur la partition : le siphon boit trois temps, la liane tient quatre temps au plus.
const SIPHON_BEATS := 3.0
const VINE_BEATS := 4.0
## Sur la partition, il frappe plus souvent qu'au gré des pauses : chaque coup blesse moins.
const SCORE_DAMAGE := 0.6
## Coups de batterie quand le morceau n'en donne pas (une phrase de quatre mesures, doubles croches).
const DRUMS := {"kick": [[0, 6], [6, 14], [0, 6, 12], [0, 6]], "kick_doux": [[2, 10], [10], [2, 10], [10, 12]], "caisse": [[4, 12], [4, 12], [4, 12], [4, 10, 12, 14, 15]],
	"charleston": [[0, 2, 4, 6, 8, 10, 12, 14], [0, 2, 4, 6, 8, 10, 12, 14], [0, 2, 4, 6, 8, 10, 12, 14], [0, 2, 4, 6, 8, 9, 10, 11, 12, 13, 14, 15]], "caisse_douce": [[0, 7], [15], [7, 15], [9]]}
## Onde de sève de la batterie (grosses caisses) : vitesse, épaisseur, brèches (nombre, ouverture en
## radians, pas de côté une onde sur deux), dégâts, au plus.
const DRUM_WAVE := {"speed": 400.0, "width": 22.0, "gaps": 3, "gap": 1.0, "step": 0.3, "damage": 6.0, "max": 8}
## Frisson (autres grosses caisses) : épaisseur, dégâts.
const PULSE := {"width": 12.0, "damage": 2.0}
## Gouttes en spirale (caisses claires) : pas de la spirale (radians par coup), vitesse, rayon, dégâts.
const DROP := {"spin": 0.55, "speed": 260.0, "radius": 6.0, "damage": 4.0}
## Gouttelettes en jet (charlestons) : pas du jet, vitesse, rayon, dégâts.
const SPARK := {"step": 0.42, "speed": 230.0, "radius": 4.0, "damage": 1.5}
## Petites racines (caisses douces) : rayon, dégâts, distance au joueur, au plus, durée de l'éclat.
const PRICK := {"radius": 30.0, "damage": 3.0, "near": 50.0, "far": 110.0, "max": 12, "burst": 0.3}

## Attaque en cours ("" pendant la pause), son étape ("annonce" ou "frappe") et le temps restant.
var attack := ""
var stage := ""
var timer := 0.0
var stage_time := 1.0
var gap := 1.4
var cycle := 0
## Direction visée par l'attaque en cours.
var aim := Vector2.DOWN
var volleys_left := 0
var volley_timer := 0.0
## Graines en vol : {"pos", "vel"}.
var seeds: Array = []
## Cercles des racines de l'attaque en cours (positions).
var roots: Array = []
## Éclair de la dernière frappe (racines, rideau), de 0 à sa durée ; -1 : aucun.
var strike_flash := -1.0
var flash_kind := ""
var _siphon_tick := 0.0
## Bourgeons de l'invocation en cours (positions).
var buds: Array = []
## Liane accrochée au joueur (attaque « liane ») ; éclair de rupture (0 → 0,35 s, -1 : aucun).
var vine_on := false
var _vine_tick := 0.0
var vine_snap := -1.0
var vine_snap_at := Vector2.ZERO

## Partition (boss_score.gd) ; temps du morceau où tombe la frappe annoncée (-1 : sans grille).
var score
var _strike_beat := -1.0
## Ondes de sève de la batterie : {"r", "fuse", "total", "gaps", "hit", "reach", "small", "born"}.
var waves: Array = []
var _wave_count := 0
var _roll_spin := 0.0
var _spark_angle := 0.0
## Petites racines des caisses douces : {"pos", "fuse", "total", "burst"}.
var pricks: Array = []
var _prick_rng := RandomNumberGenerator.new()
## Frisson des rideaux sur une grosse caisse (0 → 1), -1 : aucun.
var drum_flash := -1.0


func _setup() -> void:
	body_radius = 74.0
	intro_time = 1.4
	death_time = 1.9
	# Moins de vie que l'Amanite-Mère : il en reprend à chaque coup porté.
	base_hp = 460.0
	hp_per_level = 150.0
	damage_per_level = 0.03
	contact_damage = 16.0
	phase_limits = PHASE_LIMITS
	color = Color("2c3a30")
	score = BossScore.new(self, SCORE, DRUMS_POWER, ANNOUNCE_BEATS, DRUM_LEAD, DRUMS)
	_prick_rng.seed = 6113


## Ce qu'il charge pendant la montée d'avant le drop : la sève qu'il a bue.
func _charge_color() -> Color:
	return Art.ec("seve", "clair")


## Le drop : le combat part d'un coup, ses rideaux s'ouvrent et jettent une couronne de gouttes.
func _music_resume() -> void:
	super._music_resume()
	if Settings.reduce_effects:
		return
	for i in 24:
		var dir := Vector2.from_angle(TAU * i / 24.0 + 0.13)
		main.fx.mote(anchor + dir * radius * 0.7, dir * 560.0, 0.6, 4.5, Color(Art.ec("seve", "clair"), 0.95))


## Il suit le morceau même enraciné : la musique ne ralentit pas (boss_score.gd saute un coup sur deux).
func on_music_grid() -> bool:
	return sync != null and sync.running and sync.stage == ""


## Vrai pendant une attaque de la partition (sa frappe est calée sur un temps).
func _scored() -> bool:
	return _strike_beat >= 0.0 and on_music_grid()


func _projectiles_step(delta: float) -> void:
	_update_seeds(delta)
	_update_waves(delta)
	_update_pricks(delta)
	if drum_flash >= 0.0:
		drum_flash += delta * 4.0
		if drum_flash > 1.0:
			drum_flash = -1.0
	if vine_snap >= 0.0:
		vine_snap += delta
		if vine_snap > 0.35:
			vine_snap = -1.0
	if strike_flash >= 0.0:
		strike_flash += delta
		if strike_flash > 0.35:
			strike_flash = -1.0
			if attack == "":
				roots = []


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
			var nxt: Dictionary = score.step(_swap)
			if nxt.has("wait"):
				gap = nxt["wait"]
			elif nxt.has("kind"):
				_begin(nxt["kind"], nxt["at"])
				cycle += 1
			return
		gap -= delta * cad
		if gap <= 0.0:
			var order: Array = exalted_order(PHASES[phase]["order"], EXALTED_ATTACK)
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


## Il boit : tout coup porté au joueur lui rend DRAIN fois les dégâts (sans dépasser sa vie). Sur la
## partition, les coups des attaques blessent à SCORE_DAMAGE (« exact » : dégâts déjà réglés pour la
## batterie).
func _hurt_player(amount: float, exact := false) -> void:
	if not exact and score.phase == phase and on_music_grid():
		amount *= SCORE_DAMAGE
	var p = main.player
	if p.invuln > 0.0 or p.hp <= 0.0:
		return
	var before: float = p.hp
	p.take_hit(amount, self)
	var dealt: float = maxf(0.0, before - p.hp)
	if dealt > 0.0 and not dead:
		var gain := dealt * DRAIN
		hp = minf(max_hp, hp + gain)
		main.fx.text(anchor + Vector2(0, -radius * 2.3), "+%d" % roundi(gain), Art.ec("seve", "clair"), 16, 0.7)


# --- Attaques ---

## Partition : une attaque impossible devient une autre (Sangsues toutes sorties → graines).
func _swap(kind: String) -> String:
	if kind == "invocation" and minions.size() >= SUMMON["max_alive"]:
		return "graines"
	return kind


func _begin(kind: String, strike_at := -1.0) -> void:
	var cfg: Dictionary = PHASES[phase]
	if kind == "invocation" and minions.size() >= SUMMON["max_alive"]:
		kind = "graines"
	attack = kind
	stage = "annonce"
	Sfx.play("annonce", anchor)
	var to: Vector2 = main.player.position - anchor
	aim = to.normalized() if to.length() > 1.0 else Vector2.DOWN
	match kind:
		"racines":
			_set_timer(ROOTS["annonce"])
			roots = []
			var p: Vector2 = main.player.position
			for i in int(cfg["roots"]):
				var at := p
				if i > 0:
					at = p + Vector2.from_angle(TAU * i / float(cfg["roots"]) + randf() * 0.6) * randf_range(0.55, 1.0) * ROOTS["spread"]
				roots.append(_in_arena(at, ROOTS["radius"] * 0.5))
		"rideau":
			_set_timer(CURTAIN["annonce"])
		"graines":
			_set_timer(SEEDS["annonce"])
		"siphon":
			_set_timer(SIPHON["annonce"])
		"liane":
			exalted_attacks += 1
			# La liane claque sur un temps de la musique.
			_set_timer(VINE["annonce"] if strike_at >= 0.0 else loop_snap(VINE["annonce"]))
		"invocation":
			_set_timer(SUMMON["annonce"])
			buds = []
			var n: int = cfg.get("minions", 3)
			for i in n:
				var a := aim.angle() + PI + (i - (n - 1) / 2.0) * 0.7
				buds.append(anchor + Vector2.from_angle(a) * 170.0)
	_strike_beat = -1.0
	if strike_at >= 0.0 and on_music_grid():
		# Partition : la frappe tombe sur son temps.
		_strike_beat = strike_at
		_set_timer(maxf(0.0, (_strike_beat - beats_now()) * beat_len()))


func _set_timer(v: float) -> void:
	timer = v
	stage_time = v


## Garde un point dans l'arène (à « margin » du bord).
func _in_arena(p: Vector2, margin: float) -> Vector2:
	var to: Vector2 = p - arena.center
	var lim: float = maxf(40.0, arena.radius - margin)
	return arena.center + to.limit_length(lim)


## Pendant l'annonce, le rideau et les graines suivent le joueur, puis se verrouillent.
func _announce_step() -> void:
	if attack in ["rideau", "graines", "liane"] and timer > stage_time * 0.4:
		var to: Vector2 = main.player.position - anchor
		if to.length() > 1.0:
			aim = to.normalized()


func _strike() -> void:
	stage = "frappe"
	var p = main.player
	match attack:
		"racines":
			for c in roots:
				if p.position.distance_to(c) < ROOTS["radius"] + p.radius * 0.5:
					_hurt_player(ROOTS["damage"] * damage_scale)
					break
			for c in roots:
				main.fx.ring(c, 8.0, ROOTS["radius"], 0.3, Color(Art.ec("seve", "clair"), 0.8), 4.0)
			strike_flash = 0.0
			flash_kind = "racines"
			main.fx.shake(3.0)
			_end_attack()
		"rideau":
			if _in_curtain(p.position, p.radius * 0.5):
				_hurt_player(CURTAIN["damage"] * damage_scale)
			strike_flash = 0.0
			flash_kind = "rideau"
			main.fx.shake(4.0)
			_end_attack()
		"graines":
			volleys_left = PHASES[phase]["volleys"]
			volley_timer = 0.0
			_set_timer(_volley_between() * volleys_left)
		"siphon":
			_siphon_tick = 0.0
			_set_timer(SIPHON_BEATS * beat_len() if _scored() else SIPHON["duration"])
		"liane":
			main.fx.shake(3.0)
			if p.invuln <= 0.0 and in_vine(p.position, p.radius * 0.5):
				vine_on = true
				_vine_tick = 0.0
				_set_timer(minf(VINE["duration"], VINE_BEATS * beat_len()) if _scored() else VINE["duration"])
				main.fx.text(p.position + Vector2(0, -60), Loc.t("Accroché !"), Art.ec("saignement", "clair"), 16, 0.7)
			else:
				strike_flash = 0.0
				flash_kind = "liane"
				_end_attack()
		"invocation":
			for b in buds:
				minions.append(main.spawn_enemy_kind(SUMMON["kind"], b, main.threat(b)))
				main.fx.ring(b, 6.0, 46.0, 0.35, Color(Art.ec("seve", "clair"), 0.8), 3.0)
			buds = []
			_end_attack()


func _strike_step(delta: float) -> void:
	match attack:
		"graines":
			volley_timer -= delta
			if volleys_left > 0 and volley_timer <= 0.0:
				volley_timer = _volley_between()
				for dir in seed_dirs(volleys_left % 2 == 0):
					seeds.append({"pos": anchor + dir * radius * 0.8 + Vector2(0, -radius * 0.6), "vel": dir * SEEDS["speed"]})
				volleys_left -= 1
		"siphon":
			_siphon_tick -= delta
			if _siphon_tick <= 0.0:
				_siphon_tick = SIPHON["tick"]
				var p = main.player
				if p.position.distance_to(anchor) < SIPHON["radius"] + p.radius * 0.3:
					_hurt_player(SIPHON["dps"] * SIPHON["tick"] * damage_scale * 2.0)
			# Phase exaltée : le siphon aspire vers le tronc (jusqu'au bord du corps).
			if is_exalted_phase():
				var p = main.player
				var to: Vector2 = anchor - p.position
				if to.length() > radius + p.radius + 10.0 and to.length() < SIPHON["radius"] * 1.6:
					p.position += to.normalized() * SIPHON_PULL * delta
		"liane":
			var p = main.player
			if p.position.distance_to(anchor) > VINE["break"] or p.hp <= 0.0:
				_vine_break(p.position)
				timer = 0.0
				return
			_vine_tick -= delta
			if _vine_tick <= 0.0:
				_vine_tick = VINE["tick"]
				_hurt_player(VINE["dps"] * VINE["tick"] * damage_scale)


## Entre deux salves de graines : sur la partition, une croche.
func _volley_between() -> float:
	return beat_len() * 0.5 if _scored() else SEEDS["between"]


## Directions des graines d'une salve (les salves paires sont décalées d'un demi-écart).
func seed_dirs(offset := false) -> Array:
	var n: int = PHASES[phase]["seeds"]
	var out: Array = []
	var shift := 0.5 if offset else 0.0
	for i in n:
		out.append(Vector2.from_angle(aim.angle() + (i - (n - 1) / 2.0 + shift) * SEEDS["spread"]))
	return out


## Vrai si pos est dans le couloir de la liane (vers « aim », jusqu'à sa portée).
func in_vine(pos: Vector2, margin: float) -> bool:
	var to := pos - anchor
	var along := to.dot(aim)
	if along < 0.0 or along > VINE["range"] + margin:
		return false
	return absf(to.dot(aim.orthogonal())) < VINE["width"] * 0.5 + margin


## La liane se rompt (le joueur s'est assez éloigné, ou la fin de l'attaque).
func _vine_break(at: Vector2) -> void:
	if not vine_on:
		return
	vine_on = false
	vine_snap = 0.0
	vine_snap_at = at
	main.fx.ring(at, 6.0, 40.0, 0.3, Color(Art.ec("seve", "clair"), 0.9), 3.0)


func _in_curtain(pos: Vector2, margin: float) -> bool:
	var to := pos - anchor
	if to.length() > CURTAIN["radius"] + margin:
		return false
	return absf(angle_difference(aim.angle(), to.angle())) < CURTAIN["opening"] * 0.5 + margin / maxf(to.length(), 1.0)


func _end_attack() -> void:
	if vine_on:
		_vine_break(main.player.position)
	attack = ""
	stage = ""
	gap = PHASES[phase]["gap"]
	_strike_beat = -1.0


func _update_seeds(delta: float) -> void:
	if seeds.is_empty():
		return
	var p = main.player
	var limit: float = arena.radius + 30.0
	var kept: Array = []
	for s in seeds:
		s["pos"] += s["vel"] * delta
		var pos: Vector2 = s["pos"]
		if pos.distance_to(p.position) < _seed_radius(s) + p.radius and p.invuln <= 0.0:
			if s.has("dmg"):
				_hurt_player(float(s["dmg"]) * damage_scale, true)
			else:
				_hurt_player(SEEDS["damage"] * damage_scale)
			continue
		if pos.distance_squared_to(arena.center) < limit * limit:
			kept.append(s)
	seeds = kept


## Rayon d'une graine ou d'une goutte en vol.
func _seed_radius(s: Dictionary) -> float:
	return float(s.get("r", SEEDS["radius"]))


# --- Batterie (avec son morceau, boss_score.gd) ---

## Un coup de batterie dont l'annonce part : « fuse » s avant le coup.
func _drum(kind: String, fuse: float, flood: bool) -> void:
	var pw: Dictionary = DRUMS_POWER[phase]
	match kind:
		"onde":
			_launch_wave(fuse, flood)
		"pouls":
			_launch_wave(fuse, false, true)
		"roulement":
			_drops(maxi(int(pw["roll"]), 4 if flood else 0))
		"aiguille":
			_spark(int(pw["spark"]) + (1 if flood else 0))
		"piqure":
			_prick(fuse, maxi(int(pw["prick"]), 1))


## Une onde de sève qui partira dans « fuse » s, sur la grosse caisse ; « small » : un frisson.
func _launch_wave(fuse: float, flood: bool, small := false) -> void:
	if waves.size() >= DRUM_WAVE["max"]:
		return
	var to: Vector2 = main.player.position - anchor
	var base := to.angle() if to.length() > 1.0 else PI / 2.0
	if small:
		base = _roll_spin + float(_wave_count) * 0.9
	elif _wave_count % 2 == 1:
		# Une onde sur deux s'ouvre devant le joueur ; l'autre juste à côté : un pas de côté sur le temps.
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


## Une caisse claire : des gouttes de sève, une par bras, la spirale tourne d'un pas.
func _drops(arms: int) -> void:
	if arms <= 0:
		return
	_roll_spin += DROP["spin"]
	var to: Vector2 = main.player.position - anchor
	var base := (to.angle() if to.length() > 1.0 else 0.0) + _roll_spin
	for i in arms:
		var dir := Vector2.from_angle(base + TAU * i / arms)
		seeds.append({"pos": anchor + dir * radius * 0.8 + Vector2(0, -radius * 0.4), "vel": dir * DROP["speed"], "r": DROP["radius"], "dmg": DROP["damage"], "drop": true})


## Un charleston : une gouttelette par jet, le jet tourne d'un pas à chaque coup.
func _spark(n: int) -> void:
	_spark_angle += SPARK["step"]
	for i in n:
		var dir := Vector2.from_angle(_spark_angle + TAU * i / n)
		seeds.append({"pos": anchor + dir * radius * 0.75 + Vector2(0, -radius * 0.4), "vel": dir * SPARK["speed"], "r": SPARK["radius"], "dmg": SPARK["damage"], "drop": true})


## Une caisse douce : de petites racines se marquent autour du joueur et percent « fuse » s plus tard.
func _prick(fuse: float, n := 1) -> void:
	var p: Vector2 = main.player.position
	var a0 := _prick_rng.randf() * TAU
	for i in n:
		if pricks.size() >= PRICK["max"]:
			return
		var at := p + Vector2.from_angle(a0 + TAU * i / n) * _prick_rng.randf_range(PRICK["near"], PRICK["far"])
		pricks.append({"pos": _in_arena(at, PRICK["radius"]), "fuse": maxf(0.05, fuse), "total": maxf(0.05, fuse), "burst": -1.0})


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
					if not Settings.reduce_effects:
						main.fx.ring(anchor, radius * 0.5, radius * 1.8, 0.25, Color(Art.ec("seve", "clair"), 0.8), 5.0)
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
	main.fx.ring(anchor, radius, 420.0, 0.7, Color(Art.ec("seve", "clair"), 0.9), 8.0)
	# Phase 3, ou la phase exaltée atteinte d'un coup : l'arène se resserre (une seule fois).
	if n >= 3 and not arena.shrinking and arena.radius >= arena.max_radius:
		arena.start_shrink()


## Temps avant qu'une attaque annoncée ou en cours touche ce point (INF si rien ne le menace).
func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best := INF
	for s in seeds:
		var v: Vector2 = s["vel"]
		var u := clampf((pos - s["pos"]).dot(v) / v.length_squared(), 0.0, 1.5)
		if (s["pos"] + v * u).distance_to(pos) < _seed_radius(s) + margin:
			best = minf(best, u)
	for r in pricks:
		if r["burst"] < 0.0 and pos.distance_to(r["pos"]) < PRICK["radius"] + margin:
			best = minf(best, maxf(0.0, r["fuse"]))
	for wv in waves:
		var dw := pos.distance_to(anchor)
		if dw > float(wv["reach"]) + margin:
			continue
		var ahead: float = dw - float(wv["r"])
		if ahead > -DRUM_WAVE["width"] - margin and not _in_wave_gap(wv, pos, margin):
			best = minf(best, maxf(0.0, wv["fuse"]) + maxf(0.0, ahead - margin) / DRUM_WAVE["speed"])
	var to := pos - anchor
	var d := to.length()
	match attack:
		"racines":
			for c in roots:
				if pos.distance_to(c) < ROOTS["radius"] + margin:
					best = minf(best, timer)
		"rideau":
			if _in_curtain(pos, margin):
				best = minf(best, timer)
		"graines":
			var wait := timer if stage == "annonce" else maxf(volley_timer, 0.0)
			for offset in [false, true]:
				for dir in seed_dirs(offset):
					var along := to.dot(dir)
					if along > 0.0 and absf(to.dot(dir.orthogonal())) < SEEDS["radius"] + margin:
						best = minf(best, wait + along / SEEDS["speed"])
		"siphon":
			if d < SIPHON["radius"] + margin:
				best = minf(best, timer if stage == "annonce" else 0.0)
		"liane":
			if stage == "annonce" and in_vine(pos, margin):
				best = minf(best, timer)
			elif vine_on and d < VINE["break"]:
				best = minf(best, 0.0)
	if d < radius + margin + 20.0:
		best = minf(best, 0.0)
	return best


func _clear_attacks() -> void:
	attack = ""
	stage = ""
	seeds = []
	roots = []
	buds = []
	vine_on = false
	waves = []
	pricks = []


## Le robot tourne autour de lui, hors du siphon quand il s'annonce.
func bot_ring(arena_radius: float) -> float:
	var ring := minf(250.0, arena_radius - 60.0)
	if attack == "siphon" and arena_radius - 50.0 > SIPHON["radius"] + 40.0:
		ring = SIPHON["radius"] + (90.0 if is_exalted_phase() else 45.0)
	# Accroché : s'éloigner au-delà de la rupture si l'arène le permet.
	if attack == "liane" and arena_radius - 40.0 > VINE["break"] * 0.6:
		ring = arena_radius - 40.0
	return ring


func _exalt_color() -> Color:
	return Art.ec("saignement", "clair")


# --- Dessin ---
#
# Bestiaire d'herbier (refonte des personnages, B2) : le dessin est dans
# scripts/creature_art/seve/_saule_exsangue.gd (vue de trois quarts, encre fine, palette de Sève,
# braise = ennemi, sève verte = la vie bue), le saule-mère des Souches gorgées. Ici, la pose seulement :
# rideaux soulevés du côté visé, siphon, gousses des graines, racines allumées, phase 3 dégarnie,
# affaissement et cendre à la mort, regard tourné vers le joueur visé.

const Art_ = preload("res://scripts/creature_art/seve/_saule_exsangue.gd")
const BodyCache = preload("res://scripts/boss_body_cache.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

## Tourné vers la gauche (vers la dernière cible visée).
var face_left := false


## Avancée de l'annonce en cours (0 → 1), 0 hors annonce.
func _announce_k() -> float:
	if stage != "annonce" or stage_time <= 0.0:
		return 0.0
	return clampf(1.0 - timer / stage_time, 0.0, 1.0)


func pose() -> Dictionary:
	var k := _announce_k()
	if absf(aim.x) > 0.25:
		face_left = aim.x < 0.0
	# Le siphon agite les rideaux pendant toute la frappe.
	if attack == "siphon" and stage == "frappe":
		k = 1.0
	# Valeurs quantifiées : le corps est cuit une fois par pose (boss_body_cache.gd) ; les rideaux du
	# siphon s'agitent sur 4 images (« wig », 12 par seconde).
	# La liane soulève les rideaux du côté visé, comme le rideau ; la phase exaltée garde le dessin de
	# la phase 3 (sa lueur est dessinée en direct, draw_exalt_aura).
	var art_attack := "rideau" if attack == "liane" else attack
	if attack == "liane" and stage == "frappe":
		k = 1.0
	return {"t": t, "k": snappedf(k, 0.25) if attack != "invocation" else 0.0, "attack": art_attack, "stage": stage if attack == "graines" else "", "phase": mini(phase, 3),
		"die": snappedf(clampf(dying / death_time, 0.0, 1.0), 0.1) if dead else 0.0, "aim": signf(aim.x) if attack in ["rideau", "liane"] else 0.0,
		"hit": 1.0 if hit_flash > 0.0 else 0.0, "poison": poison_time > 0.0,
		"ash": snappedf(Anim.ease_out(clampf(dying / death_time * 1.4, 0.0, 1.0)), 0.1) if dead else 0.0, "flip": face_left,
		"wig": int(t * 12.0) % 4 if attack == "siphon" else 0}


var _cache


func _draw() -> void:
	var h := Art_.HEIGHT * radius / 72.0
	if _cache == null:
		_cache = BodyCache.new(self, Rect2(Vector2(-0.92, -1.32) * h, Vector2(1.84, 1.68) * h), func(ci, p): Art_.draw(ci, Vector2.ZERO, h, p))
	# Respiration et balancement : la couronne se gonfle et le saule ploie doucement, autour des pieds.
	var live := 0.0 if dead else 1.0
	var b := sin(t * TAU / 3.6) * live
	# Charge sur la musique (boss_base.gd) : il tremble, se gonfle sur chaque impulsion ; puis il bat
	# la mesure : la couronne frissonne sur chaque grosse caisse.
	var swell := 0.04 * charge_energy() * charge_pulse() + 0.07 * charge_overflow()
	if drum_flash >= 0.0:
		swell += 0.04 * (1.0 - drum_flash)
	var xf := Transform2D(0.0, Vector2(1.0 + 0.01 * b, 1.0 + 0.012 * b) * (1.0 + swell), 0.03 * sin(t * TAU / 5.3) * live, charge_jitter())
	draw_exalt_aura(self, Vector2(0, -h * 0.45), h * 0.62)
	_cache.paint(self, Art_, h, Vector2(0, radius * 0.35), pose(), xf, frozen or BodyCache.headless())
	# Charge : la sève bue remonte sous la couronne, battue par les impulsions.
	if charge >= 0.0 and not dead:
		var e := charge_energy()
		Ink.halo(self, Vector2(0, -h * 0.5), radius * (0.35 + 0.9 * e + 0.25 * charge_pulse() + 0.6 * charge_overflow()), Art.ec("seve", "clair"), 0.6 + 1.6 * e + 0.8 * charge_pulse())


## Annonces au sol, en coordonnées monde (grammaire de Art.telegraph). L'invocation, qui ne blesse
## pas, n'est pas en rouge.
func draw_marks(c: CanvasItem) -> void:
	var k := _announce_k()
	match attack:
		"racines":
			for p in roots:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": ROOTS["radius"]}, k, -1.0, t)
		"rideau":
			Art.telegraph(c, {"type": "cone", "centre": anchor, "direction": aim.angle(), "ouverture": CURTAIN["opening"], "rayon": CURTAIN["radius"]}, k, -1.0, t)
		"graines":
			if stage == "annonce":
				var n: int = PHASES[phase]["seeds"]
				Art.telegraph(c, {"type": "cone", "centre": anchor, "direction": aim.angle(), "ouverture": SEEDS["spread"] * n, "rayon": 360.0}, k, -1.0, t)
		"siphon":
			if stage == "annonce":
				Art.telegraph(c, {"type": "cercle", "centre": anchor, "rayon": SIPHON["radius"]}, k, -1.0, t)
			else:
				# Le siphon boit : le cercle reste rouge, des gouttes filent vers le tronc.
				var u := 1.0 - timer / SIPHON["duration"]
				Art.telegraph(c, {"type": "cercle", "centre": anchor, "rayon": SIPHON["radius"]}, 1.0, u, t)
				for i in 10:
					var a := TAU * i / 10.0 + t * 0.6
					var f := fposmod(t * 1.4 + i * 0.37, 1.0)
					c.draw_circle(anchor + Vector2.from_angle(a) * SIPHON["radius"] * (1.0 - f), 3.0, Color(Art.ec("saignement", "clair"), 0.8 * sin(PI * f)))
		"liane":
			if stage == "annonce":
				Art.telegraph(c, {"type": "ligne", "de": anchor + aim * radius * 0.6, "a": anchor + aim * VINE["range"], "largeur": VINE["width"]}, k, -1.0, t)
			elif vine_on:
				# Accroché : le cercle de rupture se dessine au sol (en sortir pour s'en défaire).
				c.draw_arc(anchor, VINE["break"], 0.0, TAU, 72, Color(Art.c("danger"), 0.35 + 0.25 * sin(t * 8.0)), Art.TRAIT, true)
		"invocation":
			var col := Art.ec("seve", "clair")
			for b in buds:
				c.draw_arc(b, 30.0 - 12.0 * k, 0.0, TAU, 24, Color(col, 0.35 + 0.5 * k), Art.TRAIT, true)
				Art.volume_circle(c, b, 6.0 + 8.0 * k, Art.ec("seve", "sombre").lerp(Art.c("ennemi"), k), 0.7)
	_draw_waves(c)
	for r in pricks:
		if r["burst"] < 0.0:
			Art.telegraph(c, {"type": "cercle", "centre": r["pos"], "rayon": PRICK["radius"]}, 1.0 - clampf(r["fuse"] / maxf(float(r["total"]), 0.01), 0.0, 1.0), -1.0, t)
	if strike_flash >= 0.0:
		var f := strike_flash / 0.35
		if flash_kind == "racines":
			for p in roots:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": ROOTS["radius"]}, 1.0, f, t)
				# Racines-siphons qui jaillissent du cercle.
				for j in 3:
					var a := -PI / 2.0 + (j - 1) * 0.6
					c.draw_line(p, p + Vector2.from_angle(a) * ROOTS["radius"] * (0.9 - 0.5 * f), Art.c("ennemi").darkened(0.3), 5.0, true)
		elif flash_kind == "liane":
			Art.telegraph(c, {"type": "ligne", "de": anchor + aim * radius * 0.6, "a": anchor + aim * VINE["range"], "largeur": VINE["width"]}, 1.0, f, t)
		elif flash_kind == "rideau":
			Art.telegraph(c, {"type": "cone", "centre": anchor, "direction": aim.angle(), "ouverture": CURTAIN["opening"], "rayon": CURTAIN["radius"]}, 1.0, f, t)


## Portée des ondes : jusqu'au bord de l'arène du côté le plus loin.
func _wave_reach() -> float:
	return minf(arena.radius + anchor.distance_to(arena.center), 420.0)


## Ondes de sève de la batterie : pendant l'annonce, l'onde se ramasse autour de lui en rouge ;
## partie, une ride d'eau verte bordée de rouge où perlent des gouttes (les frissons : une ride fine
## qui s'éteint vite), ouverte de ses brèches.
func _draw_waves(c: CanvasItem) -> void:
	if waves.is_empty():
		return
	var danger := Art.c("danger")
	var sap := Art.ec("seve")
	var clair := Art.ec("seve", "clair")
	var half: float = DRUM_WAVE["gap"] * 0.5
	for wv in waves:
		var gaps: Array = wv["gaps"].duplicate()
		gaps.sort()
		var fuse: float = wv["fuse"]
		var k := 1.0 - clampf(fuse / float(wv["total"]), 0.0, 1.0) if fuse > 0.0 else 1.0
		var small: bool = wv["small"]
		var r: float = wv["r"] if fuse <= 0.0 else radius * (0.9 + 1.4 * (1.0 - k))
		var reach: float = minf(_wave_reach(), float(wv["reach"]))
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
			c.draw_arc(anchor, r, a0, a1, segs, Color(sap, 0.32 * fade), w, true)
			c.draw_arc(anchor, r - w * 0.25, a0, a1, segs, Color(clair, 0.5 * fade), Art.TRAIT_FIN, true)
			c.draw_arc(anchor, r + w * 0.5, a0, a1, segs, Color(danger, 0.8 * fade), Art.TRAIT_FIN, true)
			if small:
				continue
			# Gouttes qui perlent sur la crête de la ride.
			var n := int((a1 - a0) * r / 30.0)
			for j in n:
				var a := lerpf(a0, a1, (j + 0.5) / float(n))
				var q := anchor + Vector2.from_angle(a) * (r + w * 0.15 * sin(j * 2.1))
				c.draw_circle(q, 2.6 + float(j % 3), Color(clair, 0.85 * fade))


## Graines et gouttes en vol, petites racines qui percent, au-dessus des personnages, en coordonnées
## monde.
func draw_overlay(c: CanvasItem) -> void:
	var husk := Art.ec("racine", "sombre").lerp(Art.c("ennemi"), 0.3)
	var ink := Art.c("contour")
	for r in pricks:
		if r["burst"] >= 0.0:
			# Une petite racine perce le sol, puis se retire.
			var kp := clampf(r["burst"] / PRICK["burst"], 0.0, 1.0)
			var pos: Vector2 = r["pos"]
			var up := sin(PI * kp)
			for j in 3:
				var a := -PI / 2.0 + (j - 1) * 0.55 + pos.x * 0.001
				var tip := pos + Vector2.from_angle(a) * PRICK["radius"] * (0.5 + 0.6 * up)
				c.draw_line(pos, tip, ink, 4.0, true)
				c.draw_line(pos, tip, Art.c("ennemi").darkened(0.2), 2.2, true)
			c.draw_arc(pos, PRICK["radius"] * (0.5 + 0.5 * kp), 0.0, TAU, 16, Color(Art.ec("seve", "clair"), 0.7 * (1.0 - kp)), Art.TRAIT_FIN, true)
	for s in seeds:
		var p: Vector2 = s["pos"]
		if s.get("drop", false):
			# Goutte de sève (batterie) : une larme claire, pointe vers l'arrière.
			var dr: float = s["r"]
			var dv: Vector2 = s["vel"].normalized()
			c.draw_circle(p, dr + 1.6, ink)
			c.draw_line(p, p - dv * dr * 2.2, ink, dr * 1.2, true)
			c.draw_circle(p, dr, Art.ec("seve", "clair"))
			c.draw_line(p, p - dv * dr * 1.8, Art.ec("seve", "clair"), dr * 0.8, true)
			c.draw_circle(p + Vector2(-dr * 0.3, -dr * 0.3), dr * 0.3, Color(1.0, 1.0, 0.95, 0.9))
			continue
		var rr: float = SEEDS["radius"]
		var d: Vector2 = s["vel"].normalized()
		c.draw_circle(p, rr + 2.0, Art.c("contour"))
		Art.volume(c, Art.ellipse(p, rr * 1.2, rr * 0.8, 10), husk, 0.8)
		c.draw_line(p - d * rr * 0.6, p + d * rr * 0.6, Art.ec("saignement", "clair"), 2.0, true)
	if vine_on and main != null and main.player != null:
		_draw_vine(c, anchor + Vector2(0, -radius * 0.9), main.player.position + Vector2(0, -14), 1.0)
	elif vine_snap >= 0.0:
		# Rompue : le bout se rétracte vers le tronc.
		var f := vine_snap / 0.35
		var from := anchor + Vector2(0, -radius * 0.9)
		_draw_vine(c, from, vine_snap_at.lerp(from, Anim.ease_out(f)), 1.0 - f)


## Liane-sangsue tendue du tronc au joueur : encre, bois de sève, gouttes rouges qui remontent vers
## le tronc (il boit).
func _draw_vine(c: CanvasItem, from: Vector2, to: Vector2, a: float) -> void:
	var pts := PackedVector2Array()
	var n := (to - from).orthogonal().normalized()
	for i in 13:
		var u := i / 12.0
		pts.append(from.lerp(to, u) + n * sin(u * PI * 3.0 + t * 6.0) * 9.0 * sin(PI * u))
	c.draw_polyline(pts, Color(Art.c("contour"), a), 7.0, true)
	c.draw_polyline(pts, Color(Art.ec("seve", "sombre").lerp(Art.c("ennemi"), 0.35), a), 4.5, true)
	if a < 0.99:
		return
	for i in 5:
		var u := 1.0 - fposmod(t * 1.6 + i * 0.2, 1.0)
		var q := pts[clampi(int(u * 12.0), 0, 12)]
		c.draw_circle(q, 3.2, Art.ec("saignement", "clair"))


## Le Saule endormi : un saule bas aux rideaux immobiles, au milieu de l'étang.
static func draw_sleeper(a: Node2D) -> void:
	Art_.draw_sleeper(a, a.center + Vector2(0, 20.0), Art_.HEIGHT, a.t, a.state == "ouverte")


## Après la victoire : une source claire et un jeune saule, là où se tenait le Saule exsangue ; un grand
## saule quand sa vraie forme (le Buveur de nappe) est vaincue aussi (arena.adult).
static func draw_victory(a: Node2D) -> void:
	Art_.draw_healed(a, a.center, 1.0, a.t, 1.0 if a.adult() else 0.0)
