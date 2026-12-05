## L'Ancien pétrifié, boss de la région de Racine : le plus vieux chêne de la forêt, changé en pierre
## par la Flétrissure, qui s'arrache à la roche au milieu de sa clairière. Nommé dans
## data/regions/racine.json › boss.
##
## Trois phases (100–66 %, 66–33 %, 33–0 % de sa vie). Chaque coup est annoncé avant de frapper
## (Art.telegraph, charte § 6) ; son corps le montre aussi (racines qui rougeoient, bras levé, cime
## qui tremble). Racine est la branche de l'armure : son pieu la perce.
##   - racines  : des racines de pierre filent sous le sol en éventail vers le joueur (couloirs au
##                sol) puis jaillissent : se placer entre deux couloirs ;
##   - eboulis  : la cime se secoue, des pierres tombent dans des cercles autour du joueur ;
##   - pieu     : il lève un bras-branche et plante un pieu de pierre en ligne droite vers le joueur ;
##                ce coup perce l'armure (« pierce ») : l'écorce ne suffit pas, il faut s'écarter ;
##   - chute    (dès la phase 2) : un pan de sa cime se détache et tombe, un grand cercle sous le
##                joueur, plus lent à venir ;
##   - invocation (dès la phase 2) : des Termites (phase 2) puis des Scarabées (phase 3) sortent
##                de la roche (pas en rouge : ce n'est pas un coup) ;
##   - phase 3 : la forêt se referme (l'arène se resserre, boss_arena.gd) ; plus de racines à la fois.
## Cycle 2 et après (New Game+, BossBase › cycle exalté) :
##   - foulee (attaque nouvelle) : il marche sur le joueur : un grand cercle se marque sous lui, le pied
##              de pierre tombe sur un temps de la musique, puis le suivant là où le joueur est allé
##              (trois pas, quatre en phase exaltée) : ne pas rester, ne pas revenir sur ses pas ;
##   - phase 4 exaltée (« la pierre se fend ») : le pieu part en éventail de trois.
## L'enracinement ne le tient pas (no_root). Sa mort : l'écorce de pierre se fend et tombe par
## plaques, le bois vivant apparaît dessous ; à sa place, une clairière moussue et un jeune chêne
## (draw_victory).
##
## Au rythme de son morceau (racine.wav d'Antoine, 170 BPM, do mineur ; assets/music/hand/racine.json) :
## la nappe monte sous la musique du monde à l'approche de la clairière, il s'arrache à la roche
## pendant la montée d'avant le drop et frappe sur le drop. Chaque phase a sa partie du morceau (A, puis
## B, plus lourde, puis A et B d'affilée après la montée) et joue une partition (SCORE, boss_score.gd) :
## des phrases de quatre mesures, chaque geste s'annonce en deux à quatre temps et frappe sur son temps ;
## les pas de la foulée tombent tous les STRIDE_BEATS temps. Par-dessus, la batterie elle-même attaque
## (DRUMS_POWER) : ses grosses caisses font courir des ondes de choc dans la roche (à brèches, ou une
## secousse courte), ses caisses claires des éclats de pierre en spirale, ses charlestons des échardes
## de bois en jet tournant et ses caisses douces des gravillons qui tombent de sa cime autour du
## joueur. Chaque phase en joue plus, jusqu'à la phase exaltée. Sans morceau, l'ordre de PHASES.
##
## Le socle (vie, phases, états, mort, interface d'ennemi) est dans boss_base.gd.
extends BossBase

const Ancien = preload("res://scripts/creature_art/racine/_ancien.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const BossBake = preload("res://scripts/boss_bake.gd")
const BossScore = preload("res://scripts/boss_score.gd")

const PHASE_LIMITS := [0.66, 0.33]
## Vie : base + par niveau du joueur (réglée au robot : --autotest=boss au niveau 20).
const BASE_HP := 440.0
const HP_PER_LEVEL := 145.0
## Par phase : pause entre deux attaques, ordre des attaques et ampleur.
const PHASES := {
	1: {"gap": 1.3, "order": ["racines", "eboulis", "pieu", "racines", "eboulis", "pieu"], "lines": 3, "stones": 4},
	2: {"gap": 1.1, "order": ["eboulis", "invocation", "racines", "chute", "pieu", "racines"], "lines": 4, "stones": 5, "minions": 3, "minion": "termite"},
	3: {"gap": 0.95, "order": ["racines", "pieu", "chute", "eboulis", "invocation", "racines", "pieu"], "lines": 5, "stones": 6, "minions": 2, "minion": "scarabee"},
	# Phase exaltée (cycle 2 et après seulement).
	4: {"gap": 0.9, "order": ["foulee", "pieu", "racines", "chute", "foulee", "eboulis", "pieu"], "lines": 5, "stones": 6, "minions": 2, "minion": "scarabee", "steps": 4, "stakes": 3},
}
## Attaque nouvelle du cycle exalté (BossBase).
const EXALTED_ATTACK := "foulee"
## Foulée : pas (cercles successifs sous le joueur), première annonce, annonce des pas suivants.
const STRIDE := {"annonce": 1.0, "next": 0.7, "radius": 92.0, "damage": 22.0, "steps": 3}
## Phase exaltée : écart (radians) entre les pieux de l'éventail.
const STAKE_FAN := 0.5
const ROOTS := {"annonce": 1.0, "width": 54.0, "length": 560.0, "spread": 0.42, "damage": 20.0}
const STONES := {"annonce": 1.1, "radius": 58.0, "spread": 190.0, "damage": 17.0}
const STAKE := {"annonce": 0.8, "width": 64.0, "length": 600.0, "damage": 26.0, "pierce": 0.7}
const FALL := {"annonce": 1.35, "radius": 118.0, "damage": 30.0}
const SUMMON := {"annonce": 1.0, "max_alive": 5}
const PHASE_PAUSE := 1.4
## Durée de l'éclair d'une frappe (s).
const FLASH := 0.35

# --- Partition sur son morceau (boss_score.gd ; boss_sync.gd : horloge audio, ou temps du jeu sans son) ---
# Une phrase = quatre mesures (16 temps), une attaque par mesure environ, sur la caisse claire (le
# deuxième temps de la mesure) ou la grosse caisse ; « coups » : [temps de la phrase, attaque] ;
# l'annonce part ANNOUNCE_BEATS temps avant. « ondes » : mesures de la phrase où les grosses caisses
# lancent de vraies ondes de choc (sinon celles de DRUMS_POWER) ; « deluge » : toute la batterie.
# Entre deux coups, au moins l'annonce du second ; la foulée (pas tous les STRIDE_BEATS temps) finit
# plus de deux temps avant le coup suivant (sinon il serait sauté : tests).
const SCORE := {
	# Partie A (17-24) : racines, éboulis, pieu.
	1: {"loop": "boucle_1", "phrases": [
		{"coups": [[1, "racines"], [5, "eboulis"], [9, "pieu"], [13, "racines"]]},
		{"coups": [[1, "eboulis"], [5, "pieu"], [9, "racines"], [14, "pieu"]]},
	]},
	# Partie B (33-40, plus lourde) : la cime tombe, la roche s'ouvre.
	2: {"loop": "boucle_2", "phrases": [
		{"coups": [[1, "eboulis"], [5, "invocation"], [9, "chute"], [14, "pieu"]]},
		{"coups": [[1, "racines"], [5, "chute"], [10, "pieu"], [13, "racines"]], "ondes": [0, 2]},
	]},
	# A puis B (17-48) : plus serré, cinq gestes dans la seconde phrase.
	3: {"loop": "boucle_3", "phrases": [
		{"coups": [[1, "racines"], [5, "chute"], [9, "eboulis"], [14, "pieu"]]},
		{"coups": [[1, "invocation"], [4, "pieu"], [7, "racines"], [10, "eboulis"], [14, "pieu"]], "ondes": [0, 2]},
	]},
	# Phase exaltée (33-48) : la foulée, et la dernière phrase lâche toute la batterie.
	4: {"loop": "boucle_4", "phrases": [
		{"coups": [[1, "foulee"], [11, "pieu"], [14, "eboulis"]]},
		{"coups": [[1, "racines"], [5, "chute"], [9, "pieu"], [13, "eboulis"]]},
		{"coups": [[1, "foulee"], [11, "racines"], [14, "pieu"]]},
		{"coups": [[1, "pieu"], [4, "racines"], [7, "eboulis"], [11, "chute"]], "deluge": true},
	]},
}
## Ce que la batterie déclenche, phase par phase (boss_score.gd) : grosses caisses → ondes de choc dans
## la roche (« ondes » : mesures où elles courent jusqu'au mur ; ailleurs une secousse qui s'éteint à
## « pulse » px), caisses claires → éclats de pierre en spirale (« roll » bras, sur les doubles croches
## multiples de « roll_grid »), charlestons → échardes de bois en jet tournant (« spark »), caisses
## douces → gravillons qui tombent autour du joueur (« prick ») : les percussions discrètes attaquent
## dès la phase 1.
const DRUMS_POWER := {
	1: {"ondes": [], "pulse": 200.0, "roll": 1, "roll_grid": 4, "spark": 1, "spark_grid": 4, "prick": 1},
	2: {"ondes": [0], "pulse": 240.0, "roll": 2, "roll_grid": 4, "spark": 1, "spark_grid": 2, "prick": 1},
	3: {"ondes": [0], "pulse": 280.0, "roll": 2, "roll_grid": 2, "spark": 2, "spark_grid": 2, "prick": 2},
	4: {"ondes": [0, 1, 2, 3], "pulse": 320.0, "roll": 3, "roll_grid": 1, "spark": 2, "spark_grid": 1, "prick": 2},
}
## Annonce (en temps) de chaque attaque de la partition ; annonce des coups de batterie qui en ont une.
const ANNOUNCE_BEATS := {"racines": 3, "eboulis": 3, "pieu": 2, "chute": 4, "invocation": 3, "foulee": 3}
const DRUM_LEAD := {"onde": 2.0, "pouls": 1.0, "piqure": 2.0}
## Sur la partition : un pas de la foulée tous les deux temps.
const STRIDE_BEATS := 2.0
## Sur la partition, il frappe plus souvent qu'au gré des pauses : chaque coup blesse moins.
const SCORE_DAMAGE := 0.6
## Coups de batterie quand le morceau n'en donne pas (une phrase de quatre mesures, doubles croches).
const DRUMS := {"kick": [[0], [0, 6, 15], [0], [0, 6, 15]], "kick_doux": [[], [], [8], [10]], "caisse": [[4, 12], [4, 12], [4, 12], [4, 12, 14]],
	"charleston": [[0, 4, 8, 9, 12, 13, 14], [4, 8, 9, 12, 13, 14], [4, 6, 8, 9, 12, 13, 14], [0, 4, 8, 9, 12, 13, 14]], "caisse_douce": [[0, 10, 13], [12, 13], [10, 12], [10, 13]]}
## Onde de choc (grosses caisses) : vitesse, épaisseur, brèches (nombre, ouverture en radians, pas de
## côté une onde sur deux), dégâts, au plus.
const DRUM_WAVE := {"speed": 400.0, "width": 22.0, "gaps": 3, "gap": 1.0, "step": 0.3, "damage": 6.0, "max": 8}
## Secousse (autres grosses caisses) : épaisseur, dégâts.
const PULSE := {"width": 12.0, "damage": 2.0}
## Éclats de pierre en spirale (caisses claires) : pas de la spirale (radians par coup), vitesse, rayon,
## dégâts.
const SHARD := {"spin": 0.55, "speed": 260.0, "radius": 7.0, "damage": 4.0}
## Échardes de bois en jet (charlestons) : pas du jet, vitesse, rayon, dégâts.
const SPLINTER := {"step": 0.42, "speed": 240.0, "radius": 4.0, "damage": 1.5}
## Gravillons (caisses douces) : rayon, dégâts, distance au joueur, au plus, durée de l'éclat.
const PRICK := {"radius": 28.0, "damage": 3.0, "near": 50.0, "far": 110.0, "max": 12, "burst": 0.3}

## Attaque en cours ("" pendant la pause), son étape ("annonce" ou "frappe") et le temps restant.
var attack := ""
var stage := ""
var timer := 0.0
var stage_time := 1.0
var gap := 1.4
var cycle := 0
## Direction visée par l'attaque en cours.
var aim := Vector2.DOWN
## Directions des couloirs de racines (attaque « racines »).
var lines: Array = []
## Centres des cercles (« eboulis » : plusieurs, « chute » : un seul).
var circles: Array = []
## Éclair de la dernière frappe, de 0 à FLASH ; -1 : aucun.
var strike_flash := -1.0
var flash_kind := ""
var flash_lines: Array = []
var flash_circles: Array = []
var flash_aim := Vector2.DOWN
## Points de sortie de l'invocation en cours.
var buds: Array = []
## Pas de la foulée encore à faire (le premier compris).
var steps_left := 0
## L'enracinement (compétence de Racine) ne le tient pas.
var no_root := true

## Partition (boss_score.gd) ; temps du morceau où tombe la frappe annoncée (-1 : sans grille).
var score
var _strike_beat := -1.0
## Frappes de la partition (temps du morceau où chacune a touché), lues par les tests.
var strikes: Array = []
## Ondes de choc de la batterie : {"r", "fuse", "total", "gaps", "hit", "reach", "small", "born"}.
var waves: Array = []
var _wave_count := 0
var _roll_spin := 0.0
var _spark_angle := 0.0
## Éclats de pierre et échardes en vol : {"pos", "vel", "r", "dmg", "splinter"}.
var shards: Array = []
## Gravillons des caisses douces : {"pos", "fuse", "total", "burst"}.
var pricks: Array = []
var _prick_rng := RandomNumberGenerator.new()
## La cime s'allume sur une grosse caisse (0 → 1), -1 : rien.
var drum_flash := -1.0


func _setup() -> void:
	body_radius = 78.0
	# Corps à l'écran (héros caché derrière : player.gd) : cime de pierre.
	cover = Vector2(1.7, 2.8)
	intro_time = 1.5
	death_time = 2.0
	base_hp = BASE_HP
	hp_per_level = HP_PER_LEVEL
	damage_per_level = 0.03
	contact_damage = 17.0
	phase_limits = PHASE_LIMITS
	color = Color("3c3830")
	score = BossScore.new(self, SCORE, DRUMS_POWER, ANNOUNCE_BEATS, DRUM_LEAD, DRUMS)
	_prick_rng.seed = 4127


## Ce qu'il charge pendant la montée d'avant le drop : la braise sous la pierre.
func _charge_color() -> Color:
	return Art.bc("braise")


## Le drop : il s'arrache à la roche, des éclats de pierre volent tout autour.
func _music_resume() -> void:
	super._music_resume()
	if Settings.reduce_effects:
		return
	var rock := _stone()
	for i in 24:
		var dir := Vector2.from_angle(TAU * i / 24.0 + 0.11)
		main.fx.mote(anchor + dir * radius * 0.6, dir * 560.0, 0.6, 4.5, Color(rock if i % 2 else Art.bc("braise"), 0.95))


## Il suit le morceau même ralenti : la musique ne ralentit pas (boss_score.gd saute un coup sur deux).
func on_music_grid() -> bool:
	return sync != null and sync.running and sync.stage == ""


## Vrai pendant une attaque de la partition (sa frappe est calée sur un temps).
func _scored() -> bool:
	return _strike_beat >= 0.0 and on_music_grid()


## Une frappe de la partition touche : son temps est noté (tests).
func _log_strike() -> void:
	if _scored():
		strikes.append(beats_now())


func _projectiles_step(delta: float) -> void:
	if strike_flash >= 0.0:
		strike_flash += delta
		if strike_flash > FLASH:
			strike_flash = -1.0
			flash_kind = ""
	_update_waves(delta)
	_update_shards(delta)
	_update_pricks(delta)
	if drum_flash >= 0.0:
		drum_flash += delta * 4.0
		if drum_flash > 1.0:
			drum_flash = -1.0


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
	else:
		if _scored():
			timer = (_strike_beat - beats_now()) * beat_len()
		else:
			timer -= delta * cad
		_announce_step()
		if timer <= 0.0:
			_strike()


## Coup porté au joueur ; « pierce » : part de son armure ignorée (le pieu). Sur la partition, les
## attaques blessent à SCORE_DAMAGE (« exact » : dégâts déjà réglés pour la batterie).
func _hurt_player(amount: float, pierce := 0.0, exact := false) -> void:
	var p = main.player
	if not exact and score.phase == phase and on_music_grid():
		amount *= SCORE_DAMAGE
	armor_pierce = pierce
	p.take_hit(amount, self)
	armor_pierce = 0.0


# --- Attaques ---

## Partition : une attaque impossible devient une autre (Termites ou Scarabées tous sortis → éboulis).
func _swap(kind: String) -> String:
	if kind == "invocation" and minions.size() >= SUMMON["max_alive"]:
		return "eboulis"
	return kind


func _begin(kind: String, strike_at := -1.0) -> void:
	var cfg: Dictionary = PHASES[phase]
	if kind == "invocation" and minions.size() >= SUMMON["max_alive"]:
		kind = "eboulis"
	attack = kind
	stage = "annonce"
	Sfx.play("annonce", anchor)
	var to: Vector2 = main.player.position - anchor
	aim = to.normalized() if to.length() > 1.0 else Vector2.DOWN
	match kind:
		"racines":
			_set_timer(ROOTS["annonce"])
			lines = root_dirs(int(cfg["lines"]))
		"eboulis":
			_set_timer(STONES["annonce"])
			circles = []
			var p: Vector2 = main.player.position
			var n := int(cfg["stones"])
			for i in n:
				var at := p
				if i > 0:
					at = p + Vector2.from_angle(TAU * i / float(n - 1) + randf() * 0.5) * randf_range(0.6, 1.0) * STONES["spread"]
				circles.append(_in_arena(at, STONES["radius"] * 0.5))
		"pieu":
			_set_timer(STAKE["annonce"])
		"chute":
			_set_timer(FALL["annonce"])
			circles = [_in_arena(main.player.position, FALL["radius"] * 0.4)]
		"foulee":
			exalted_attacks += 1
			steps_left = int(cfg.get("steps", STRIDE["steps"]))
			# Chaque pied tombe sur un temps de la musique.
			_set_timer(STRIDE["annonce"] if strike_at >= 0.0 else loop_snap(STRIDE["annonce"]))
			circles = [_in_arena(main.player.position, STRIDE["radius"] * 0.4)]
		"invocation":
			_set_timer(SUMMON["annonce"])
			buds = []
			var n: int = cfg.get("minions", 3)
			for i in n:
				var a := aim.angle() + PI + (i - (n - 1) / 2.0) * 0.8
				buds.append(_in_arena(anchor + Vector2.from_angle(a) * 180.0, 40.0))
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


## Directions des n couloirs de racines, en éventail centré sur « aim ».
func root_dirs(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(Vector2.from_angle(aim.angle() + (i - (n - 1) / 2.0) * ROOTS["spread"]))
	return out


## Pendant le premier temps de l'annonce, le pieu suit le joueur, puis se verrouille.
func _announce_step() -> void:
	if attack == "pieu" and timer > stage_time * 0.4:
		var to: Vector2 = main.player.position - anchor
		if to.length() > 1.0:
			aim = to.normalized()


## Directions des pieux : un seul, ou l'éventail de trois en phase exaltée.
func stake_dirs() -> Array:
	var n := int(PHASES[phase].get("stakes", 1))
	var out: Array = []
	for i in n:
		out.append(aim.rotated((i - (n - 1) / 2.0) * STAKE_FAN))
	return out


func _strike() -> void:
	var p = main.player
	var hit_r: float = p.radius * 0.5
	if attack == "foulee":
		_stride_step(p, hit_r)
		return
	_log_strike()
	flash_kind = attack
	flash_aim = aim
	flash_lines = lines.duplicate()
	flash_circles = circles.duplicate()
	match attack:
		"racines":
			for d in lines:
				if in_line(p.position, d, ROOTS["width"], ROOTS["length"], hit_r):
					_hurt_player(ROOTS["damage"] * damage_scale)
					break
			main.fx.shake(3.5)
		"eboulis":
			for c in circles:
				if p.position.distance_to(c) < STONES["radius"] + hit_r:
					_hurt_player(STONES["damage"] * damage_scale)
					break
			for c in circles:
				main.fx.ring(c, 8.0, STONES["radius"], 0.3, Color(Art.c("brume"), 0.8), 4.0)
			main.fx.shake(3.0)
		"pieu":
			for d in stake_dirs():
				if in_line(p.position, d, STAKE["width"], STAKE["length"], hit_r):
					_hurt_player(STAKE["damage"] * damage_scale, STAKE["pierce"])
					break
			flash_lines = stake_dirs()
			main.fx.shake(4.0)
		"chute":
			var c: Vector2 = circles[0]
			if p.position.distance_to(c) < FALL["radius"] + hit_r:
				_hurt_player(FALL["damage"] * damage_scale)
			main.fx.ring(c, 12.0, FALL["radius"], 0.4, Color(Art.ec("racine", "clair"), 0.8), 6.0)
			main.fx.shake(6.0)
		"invocation":
			var kind: String = PHASES[phase].get("minion", "termite")
			for b in buds:
				minions.append(main.spawn_enemy_kind(kind, b, main.threat(b)))
				main.fx.ring(b, 6.0, 46.0, 0.35, Color(Art.ec("racine", "clair"), 0.8), 3.0)
			buds = []
			flash_kind = ""
	if flash_kind != "":
		strike_flash = 0.0
	_end_attack()


## Un pas de la foulée : le pied tombe dans le cercle ; s'il en reste, le suivant se marque sous le
## joueur (là où il est allé), et tombe sur le temps suivant.
func _stride_step(p, hit_r: float) -> void:
	# Le premier pas seul compte comme frappe de la partition (les suivants : STRIDE_BEATS plus tard).
	if steps_left == int(PHASES[phase].get("steps", STRIDE["steps"])):
		_log_strike()
	var c: Vector2 = circles[0]
	if p.position.distance_to(c) < STRIDE["radius"] + hit_r:
		_hurt_player(STRIDE["damage"] * damage_scale)
	main.fx.ring(c, 12.0, STRIDE["radius"], 0.35, Color(Art.ec("racine", "clair"), 0.85), 6.0)
	main.fx.shake(5.0)
	flash_kind = "foulee"
	flash_circles = [c]
	strike_flash = 0.0
	steps_left -= 1
	if steps_left > 0:
		circles = [_in_arena(p.position, STRIDE["radius"] * 0.4)]
		if _scored():
			# Partition : le pas suivant tombe STRIDE_BEATS temps plus tard.
			_strike_beat += STRIDE_BEATS
			_set_timer(maxf(0.0, (_strike_beat - beats_now()) * beat_len()))
		else:
			_set_timer(loop_snap(STRIDE["next"]))
		return
	_end_attack()


## Vrai si pos est dans le couloir parti du boss dans la direction d (largeur w, longueur len).
func in_line(pos: Vector2, d: Vector2, w: float, len: float, margin: float) -> bool:
	var to := pos - anchor
	var along := to.dot(d)
	if along < 0.0 or along > len + margin:
		return false
	return absf(to.dot(d.orthogonal())) < w * 0.5 + margin


func _end_attack() -> void:
	attack = ""
	stage = ""
	lines = []
	circles = []
	steps_left = 0
	gap = PHASES[phase]["gap"]
	_strike_beat = -1.0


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
			_shards(maxi(int(pw["roll"]), 4 if flood else 0))
		"aiguille":
			_splinters(int(pw["spark"]) + (1 if flood else 0))
		"piqure":
			_prick(fuse, maxi(int(pw["prick"]), 1))


## Une onde de choc qui partira dans « fuse » s, sur la grosse caisse ; « small » : une secousse courte.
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


## Une caisse claire : des éclats de pierre, un par bras, la spirale tourne d'un pas.
func _shards(arms: int) -> void:
	if arms <= 0:
		return
	_roll_spin += SHARD["spin"]
	var to: Vector2 = main.player.position - anchor
	var base := (to.angle() if to.length() > 1.0 else 0.0) + _roll_spin
	for i in arms:
		var dir := Vector2.from_angle(base + TAU * i / arms)
		shards.append({"pos": anchor + dir * radius * 0.8, "vel": dir * SHARD["speed"], "r": SHARD["radius"], "dmg": SHARD["damage"], "splinter": false})


## Un charleston : une écharde de bois par jet, le jet tourne d'un pas à chaque coup.
func _splinters(n: int) -> void:
	_spark_angle += SPLINTER["step"]
	for i in n:
		var dir := Vector2.from_angle(_spark_angle + TAU * i / n)
		shards.append({"pos": anchor + dir * radius * 0.75, "vel": dir * SPLINTER["speed"], "r": SPLINTER["radius"], "dmg": SPLINTER["damage"], "splinter": true})


## Une caisse douce : des gravillons se marquent autour du joueur et tombent de sa cime « fuse » s plus tard.
func _prick(fuse: float, n := 1) -> void:
	var p: Vector2 = main.player.position
	var a0 := _prick_rng.randf() * TAU
	for i in n:
		if pricks.size() >= PRICK["max"]:
			return
		var at := p + Vector2.from_angle(a0 + TAU * i / n) * _prick_rng.randf_range(PRICK["near"], PRICK["far"])
		pricks.append({"pos": _in_arena(at, PRICK["radius"]), "fuse": maxf(0.05, fuse), "total": maxf(0.05, fuse), "burst": -1.0})


func _update_shards(delta: float) -> void:
	if shards.is_empty():
		return
	var p = main.player
	var limit: float = arena.radius + 40.0
	var kept: Array = []
	for f in shards:
		f["pos"] += f["vel"] * delta
		var pos: Vector2 = f["pos"]
		if pos.distance_to(p.position) < float(f["r"]) + p.radius and p.invuln <= 0.0:
			_hurt_player(float(f["dmg"]) * damage_scale, 0.0, true)
			continue
		if pos.distance_squared_to(arena.center) < limit * limit:
			kept.append(f)
	shards = kept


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
					_hurt_player(PRICK["damage"] * damage_scale, 0.0, true)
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
						main.fx.ring(anchor, radius * 0.5, radius * 1.8, 0.25, Color(Art.bc("braise"), 0.7), 5.0)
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
				_hurt_player((PULSE["damage"] if small else DRUM_WAVE["damage"]) * damage_scale, 0.0, true)
		if r1 < minf(limit, float(wv["reach"]) + 40.0):
			kept.append(wv)
	waves = kept


func _enter_phase(n: int) -> void:
	phase = n
	score.reset()
	transition = PHASE_PAUSE
	cycle = 0
	gap = 0.3
	main.fx.ring(anchor, radius, 420.0, 0.7, Color(Art.ec("racine", "clair"), 0.9), 8.0)
	main.fx.shake(5.0)
	# Phase 3, ou la phase exaltée atteinte d'un coup : l'arène se resserre (une seule fois).
	if n >= 3 and not arena.shrinking and arena.radius >= arena.max_radius:
		arena.start_shrink()


## Temps avant qu'une attaque annoncée touche ce point (INF si rien ne le menace).
func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best := INF
	for f in shards:
		var v: Vector2 = f["vel"]
		var u := clampf((pos - f["pos"]).dot(v) / v.length_squared(), 0.0, 1.5)
		if (f["pos"] + v * u).distance_to(pos) < float(f["r"]) + margin:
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
	match attack:
		"racines":
			for d in lines:
				if in_line(pos, d, ROOTS["width"], ROOTS["length"], margin):
					best = minf(best, timer)
		"eboulis":
			for c in circles:
				if pos.distance_to(c) < STONES["radius"] + margin:
					best = minf(best, timer)
		"pieu":
			# Tant qu'il vise encore, tout le devant est menacé.
			if timer > stage_time * 0.4:
				var to := pos - anchor
				var cone := 0.7 if stake_dirs().size() == 1 else 0.3
				if to.length() < STAKE["length"] and to.normalized().dot(aim) > cone:
					best = minf(best, timer)
			else:
				for d in stake_dirs():
					if in_line(pos, d, STAKE["width"], STAKE["length"], margin):
						best = minf(best, timer)
		"foulee":
			for c in circles:
				if pos.distance_to(c) < STRIDE["radius"] + margin:
					best = minf(best, timer)
		"chute":
			for c in circles:
				if pos.distance_to(c) < FALL["radius"] + margin:
					best = minf(best, timer)
	if pos.distance_to(anchor) < radius + margin + 20.0:
		best = minf(best, 0.0)
	return best


func _clear_attacks() -> void:
	attack = ""
	stage = ""
	lines = []
	circles = []
	buds = []
	steps_left = 0
	strike_flash = -1.0
	waves = []
	shards = []
	pricks = []


## Le robot tourne autour de lui à distance moyenne : les couloirs s'écartent avec la distance.
func bot_ring(arena_radius: float) -> float:
	return minf(240.0, arena_radius - 60.0)


func _exalt_color() -> Color:
	return Art.bc("braise")


# --- Dessin ---
#
# « Bestiaire d'herbier » (refonte des personnages, vague 2 B1) : l'Ancien est un chêne de pierre remis
# debout par ses racines, comme le Menhir et le Tertre (scripts/creature_art/racine/_ancien.gd). Vue de
# trois quarts, tourné vers le joueur. Son corps et le sol sont cuits en sprites (boss_bake.gd) ; les
# bras-branches (le bras du côté du joueur se lève pour planter le pieu), les yeux de braise et les
# pierres de l'éboulis sont dessinés en direct. Phase 2 : la cime se fend de braise. Phase 3 : l'écorce
# de pierre s'écaille, la braise court dans le fût. Les annonces au sol (draw_marks) gardent la
# grammaire de Art.telegraph.

const FEET := 0.3

var facing := 1.0
var _life: Node2D


func _ready() -> void:
	super._ready()
	use_tint_material()
	_life = Layer2.new()
	_life.boss = self
	add_child(_life)


class Layer2 extends Node2D:
	var boss

	func _draw() -> void:
		boss.draw_life(self)


func redraw() -> void:
	super.redraw()
	if _life != null:
		_life.queue_redraw()


func _stone() -> Color:
	return Art.bc("racine", "clair")


## Avancée de l'annonce en cours (0 → 1), 0 hors annonce.
func _announce_k() -> float:
	if stage != "annonce" or stage_time <= 0.0:
		return 0.0
	return clampf(1.0 - timer / stage_time, 0.0, 1.0)


func _body_xf() -> Transform2D:
	var wake := 1.0 - clampf(intro / intro_time, 0.0, 1.0) if intro_time > 0.0 else 1.0
	var k := _announce_k()
	var s := lerpf(0.4, 1.0, Anim.ease_out(wake))
	# La cime tremble avant l'éboulis et la chute ; un tremblement pendant un changement de phase.
	var shift := Vector2.ZERO
	if attack in ["eboulis", "chute", "foulee"]:
		shift.x = 3.0 * sin(t * 40.0) * k
	if transition > 0.0:
		shift += Vector2(sin(t * 50.0), cos(t * 43.0)) * 3.0
	return Transform2D(0.0, Vector2(s * facing, s), 0.0, Vector2(0, radius * FEET) + shift)


func _draw() -> void:
	update_tint()
	var die := clampf(dying / death_time, 0.0, 1.0) if dead else 0.0
	modulate.a = 1.0 - Anim.ease_in(clampf((die - 0.6) / 0.4, 0.0, 1.0))
	if main and main.player and not dead:
		var dx: float = main.player.position.x - anchor.x
		if absf(dx) > 30.0:
			facing = signf(dx)
	var xf := _body_xf()
	var ux := xf * Transform2D(0.0, Vector2.ONE * Ancien.HEIGHT / 100.0, 0.0, Vector2.ZERO)
	var atlas = BossBake.get_atlas(self, Ancien)
	draw_exalt_aura(self, xf * Vector2(0, -radius * 0.9), radius * 1.35)
	# La phase exaltée garde le dessin cuit de la phase 3 (sa lueur est dessinée en direct).
	var ph := mini(phase, 3)
	_draw_part(atlas, "sol", "p%d" % ph, 0.0, xf, {"phase": ph})
	var k := _announce_k()
	# Le bras du côté du joueur se lève pour le pieu (le bras « devant », côté +x du dessin).
	var raise: float = k if attack == "pieu" else 0.0
	if not dead:
		_arm(ux, -1.0, 0.0, false)
	if dead:
		_draw_part(atlas, "corps", "mort", die, xf, {"phase": 3, "die": die}, false)
		return
	_draw_part(atlas, "corps", "p%d" % ph, fposmod(t / Ancien.LOOP, 1.0), xf, {"phase": ph, "t": fposmod(t, Ancien.LOOP)})
	_arm(ux, 1.0, raise, attack == "pieu")
	# Yeux de braise, plus vifs pendant une annonce et sur chaque grosse caisse.
	var ann := 1.0 if stage == "annonce" else 0.0
	if drum_flash >= 0.0:
		ann = maxf(ann, 1.0 - drum_flash)
	for i in Ancien.EYES.size():
		var e: Array = Ancien.EYES[i]
		var hit := 1.0 if hit_flash > 0.0 else 0.0
		if hit > 0.4:
			Ink.brush(self, ux, PackedVector2Array([e[0], e[0] + Vector2.from_angle(e[1]) * e[2]]), e[3] * 0.6, Ink.encre())
		else:
			Ink.ember(self, ux, Ink.leaf(e[0], e[1], e[2], e[3]), 0.4 + 0.6 * ann)
	# Pierres qui se détachent de la cime pendant l'annonce de l'éboulis.
	if attack == "eboulis" and stage == "annonce":
		var rock := Art.bc("racine", "cendre")
		for i in 5:
			var q: Vector2 = ux * (Ancien.CROWN + Vector2((i - 2) * 26.0, -20.0 + 40.0 * k * (1 + i % 2)))
			draw_circle(q, 6.0, Art.bc("encre"))
			draw_circle(q + Vector2(-0.8, -0.8), 4.6, rock)


func _draw_part(atlas, group: String, anim: String, u: float, xf: Transform2D, o: Dictionary, loop := true) -> void:
	if atlas != null and atlas.draw_blend(self, group, anim, u, xf, loop):
		return
	if BossBake.no_render():
		return
	o["groupe"] = group
	draw_set_transform_matrix(xf)
	Ancien.draw(self, Vector2.ZERO, Ancien.HEIGHT, o)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Bras-branche (unités du dessin) : sgn -1 au fond, 1 devant ; up : levé (0 → 1) ; stake : le pieu
## de pierre tenu au bout, qui rougit à mesure que l'annonce avance.
func _arm(ux: Transform2D, sgn: float, up: float, stake: bool) -> void:
	var sh: Vector2 = Ancien.SHOULDERS[0 if sgn < 0.0 else 1]
	var sway := sin(t * 1.3 + sgn) * 2.0
	var el := sh + Vector2(sgn * 30.0, 22.0 + sway).lerp(Vector2(sgn * 22.0, -34.0), up)
	var hand := el + Vector2(sgn * 12.0, 26.0).lerp(Vector2(sgn * 6.0, -40.0), up)
	var wood := Art.bc("racine", "bois")
	if sgn < 0.0:
		wood = Art.bc("racine", "bois_ombre")
	var pts := PackedVector2Array([sh, el, hand])
	Ink.brush(self, ux, pts, 15.0, Ink.encre(), 1.0, 0.5)
	Ink.brush(self, ux, pts, 11.0, wood, 1.0, 0.45)
	Ink.brush(self, ux, PackedVector2Array([sh.lerp(el, 0.2), el]), 3.0, wood.lightened(0.3), 0.0, 0.0)
	# Doigts de rameaux.
	var d := (hand - el).normalized()
	for i in 3:
		var f := hand + d.rotated((i - 1) * 0.6) * 12.0
		Ink.brush(self, ux, PackedVector2Array([hand, f]), 5.0, Ink.encre(), 1.0, 0.0)
		Ink.brush(self, ux, PackedVector2Array([hand, f]), 3.2, wood, 1.0, 0.0)
	if stake and up > 0.0:
		var col := Art.bc("racine", "cendre").lerp(Art.ec("saignement", "clair"), 0.5 * up)
		var spike := Ink.thorn(hand + Vector2(0, 6), -PI * 0.5, 56.0, 13.0)
		Ink.flat(self, ux, spike, col, 2.0)
		Ink.brush(self, ux, PackedVector2Array([hand + Vector2(-2, 0), hand + Vector2(-1, -44)]), 2.0, col.lightened(0.3))


## Au-dessus de la teinte : la vie qui reprend sous la pierre à sa mort, les états visibles.
func draw_life(c: CanvasItem) -> void:
	var xf := _body_xf()
	var ux := xf * Transform2D(0.0, Vector2.ONE * Ancien.HEIGHT / 100.0, 0.0, Vector2.ZERO)
	var mid: Vector2 = ux * Vector2(0, -70)
	if statuses.has("saignement"):
		Art.status(c, "saignement", mid, radius * 0.7, t * 1.25)
	if poison_time > 0.0:
		Art.status(c, "poison", mid, radius * 0.7, t)
	var die := clampf(dying / death_time, 0.0, 1.0) if dead else 0.0
	if dead and die > 0.35:
		Art.glow(c, mid, radius * 0.8 * Anim.ease_out((die - 0.35) / 0.65), "seve")


## Annonces au sol, en coordonnées monde (grammaire de Art.telegraph). L'invocation, qui ne blesse
## pas, n'est pas en rouge.
func draw_marks(c: CanvasItem) -> void:
	var k := _announce_k()
	match attack:
		"racines":
			for d in lines:
				Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.6, "a": anchor + d * ROOTS["length"], "largeur": ROOTS["width"]}, k, -1.0, t)
		"eboulis":
			for p in circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": STONES["radius"]}, k, -1.0, t)
				# L'ombre de la pierre qui tombe grandit au milieu du cercle.
				c.draw_colored_polygon(Art.ellipse(p, STONES["radius"] * 0.45 * k + 1.0, STONES["radius"] * 0.25 * k + 1.0, 14), Color(Art.c("ombre"), 0.5))
		"pieu":
			for d in stake_dirs():
				Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.6, "a": anchor + d * STAKE["length"], "largeur": STAKE["width"]}, k, -1.0, t)
		"foulee":
			for p in circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": STRIDE["radius"]}, k, -1.0, t)
				# L'ombre du pied de pierre qui descend.
				c.draw_colored_polygon(Art.ellipse(p, STRIDE["radius"] * 0.55 * k + 1.0, STRIDE["radius"] * 0.3 * k + 1.0, 16), Color(Art.c("ombre"), 0.55))
		"chute":
			for p in circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": FALL["radius"]}, k, -1.0, t)
				c.draw_colored_polygon(Art.ellipse(p, FALL["radius"] * 0.6 * k + 1.0, FALL["radius"] * 0.32 * k + 1.0, 18), Color(Art.c("ombre"), 0.55))
		"invocation":
			var col := Art.ec("racine", "clair")
			for bud in buds:
				c.draw_arc(bud, 30.0 - 12.0 * k, 0.0, TAU, 24, Color(col, 0.35 + 0.5 * k), Art.TRAIT, true)
				Art.volume_circle(c, bud, 6.0 + 8.0 * k, Art.ec("racine", "sombre").lerp(Art.c("ennemi"), k), 0.7)
	_draw_waves(c)
	for r in pricks:
		if r["burst"] < 0.0:
			var kp := 1.0 - clampf(r["fuse"] / maxf(float(r["total"]), 0.01), 0.0, 1.0)
			Art.telegraph(c, {"type": "cercle", "centre": r["pos"], "rayon": PRICK["radius"]}, kp, -1.0, t)
			# L'ombre du gravillon qui tombe.
			c.draw_colored_polygon(Art.ellipse(r["pos"], PRICK["radius"] * 0.4 * kp + 1.0, PRICK["radius"] * 0.22 * kp + 1.0, 10), Color(Art.c("ombre"), 0.5))
	if strike_flash < 0.0:
		return
	var f := strike_flash / FLASH
	var rock := _stone()
	match flash_kind:
		"racines":
			for d in flash_lines:
				Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.6, "a": anchor + d * ROOTS["length"], "largeur": ROOTS["width"]}, 1.0, f, t)
				# Racines de pierre qui jaillissent le long du couloir.
				for j in 6:
					var at: Vector2 = anchor + d * (radius + 60.0 + j * 75.0)
					var n: Vector2 = d.orthogonal() * ((j % 2) * 2 - 1)
					var tip: Vector2 = at + Vector2(0, -26.0 * (1.0 - f)) + n * 8.0
					# Pour certains angles la pointe tombe sur la base : triangle plat, rien à dessiner.
					Art.safe_polygon(c, PackedVector2Array([at - d * 9.0, tip, at + d * 9.0]), rock.darkened(0.1 * (j % 2)))
		"eboulis":
			for p in flash_circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": STONES["radius"]}, 1.0, f, t)
				Art.volume(c, Art.ellipse(p, 22.0, 15.0, 10), rock.lightened(0.1), 0.6)
		"pieu":
			for d in (flash_lines if not flash_lines.is_empty() else [flash_aim]):
				Art.telegraph(c, {"type": "ligne", "de": anchor + d * radius * 0.6, "a": anchor + d * STAKE["length"], "largeur": STAKE["width"]}, 1.0, f, t)
				# Les pieux plantés tout le long de la ligne.
				for j in 7:
					var at: Vector2 = anchor + d * (radius + 40.0 + j * 72.0)
					var tip: Vector2 = at + Vector2(0, -38.0 * (1.0 - 0.6 * f))
					c.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, 0), tip, at + Vector2(8, 0)]), rock.lightened(0.12))
					c.draw_line(at, tip, Color(Art.ec("saignement", "clair"), 0.7 * (1.0 - f)), 1.5, true)
		"foulee":
			for p in flash_circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": STRIDE["radius"]}, 1.0, f, t)
				# Le pied de pierre posé : une large empreinte et des éclats.
				Art.volume(c, Art.ellipse(p, 46.0, 26.0, 14), rock.darkened(0.05), 0.6)
				for j in 5:
					var q: Vector2 = p + Vector2.from_angle(TAU * j / 5.0 + 0.3) * STRIDE["radius"] * (0.5 + 0.4 * f)
					c.draw_circle(q, 5.0 * (1.0 - f) + 1.0, rock.lightened(0.1))
		"chute":
			for p in flash_circles:
				Art.telegraph(c, {"type": "cercle", "centre": p, "rayon": FALL["radius"]}, 1.0, f, t)
				Art.volume(c, Art.ellipse(p, 54.0, 34.0, 14), rock.lightened(0.05), 0.6)


## Ondes de choc de la batterie : pendant l'annonce, l'onde se ramasse autour de lui en rouge ; partie,
## un bourrelet de roche fendue de braise, bordé de rouge, où sautent des cailloux (les secousses : un
## trait fin qui s'éteint vite), ouvert de ses brèches.
func _draw_waves(c: CanvasItem) -> void:
	if waves.is_empty():
		return
	var danger := Art.c("danger")
	var rock := _stone()
	var ember := Art.bc("braise")
	var half: float = DRUM_WAVE["gap"] * 0.5
	var far: float = arena.radius + anchor.distance_to(arena.center)
	for wv in waves:
		var gaps: Array = wv["gaps"].duplicate()
		gaps.sort()
		var fuse: float = wv["fuse"]
		var k := 1.0 - clampf(fuse / float(wv["total"]), 0.0, 1.0) if fuse > 0.0 else 1.0
		var small: bool = wv["small"]
		var r: float = wv["r"] if fuse <= 0.0 else radius * (0.9 + 1.4 * (1.0 - k))
		var reach: float = minf(far, float(wv["reach"]))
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
			c.draw_arc(anchor, r, a0, a1, segs, Color(rock.darkened(0.15), 0.55 * fade), w, true)
			c.draw_arc(anchor, r - w * 0.2, a0, a1, segs, Color(ember, 0.55 * fade), Art.TRAIT_FIN, true)
			c.draw_arc(anchor, r + w * 0.5, a0, a1, segs, Color(danger, 0.8 * fade), Art.TRAIT_FIN, true)
			if small:
				continue
			# Cailloux qui sautent sur la crête de l'onde.
			var n := int((a1 - a0) * r / 38.0)
			for j in n:
				var a := lerpf(a0, a1, (j + 0.5) / float(n))
				var q := anchor + Vector2.from_angle(a) * (r + w * 0.15 * sin(j * 2.1)) + Vector2(0, -4.0 - 3.0 * float(j % 3))
				c.draw_circle(q, 3.0 + float(j % 3), Color(Art.bc("encre"), 0.8 * fade))
				c.draw_circle(q + Vector2(-0.6, -0.6), 2.2 + float(j % 3), Color(rock.lightened(0.1), 0.95 * fade))


## Éclats de pierre, échardes de bois et gravillons qui tombent, au-dessus des personnages, en
## coordonnées monde (le pieu levé est dessiné par le corps).
func draw_overlay(c: CanvasItem) -> void:
	var rock := _stone()
	for r in pricks:
		if r["burst"] >= 0.0:
			# Le gravillon touche le sol : une petite gerbe de poussière.
			var kp := clampf(r["burst"] / PRICK["burst"], 0.0, 1.0)
			var pos: Vector2 = r["pos"]
			c.draw_arc(pos, PRICK["radius"] * (0.4 + 0.6 * kp), 0.0, TAU, 16, Color(Art.c("brume"), 0.8 * (1.0 - kp)), Art.TRAIT_FIN, true)
			for j in 4:
				var q := pos + Vector2.from_angle(TAU * j / 4.0 + 0.4) * PRICK["radius"] * 0.6 * kp + Vector2(0, -10.0 * kp * (1.0 - kp) * 4.0)
				c.draw_circle(q, 2.6 * (1.0 - kp) + 0.8, rock)
		else:
			# Le gravillon en chute, au-dessus de son ombre.
			var kf := 1.0 - clampf(r["fuse"] / maxf(float(r["total"]), 0.01), 0.0, 1.0)
			if kf > 0.4:
				var q: Vector2 = r["pos"] + Vector2(0, -240.0 * (1.0 - kf) / 0.6)
				c.draw_circle(q, 6.0, Art.bc("encre"))
				c.draw_circle(q + Vector2(-0.8, -0.8), 4.6, rock)
	for f in shards:
		var pos: Vector2 = f["pos"]
		var dir: Vector2 = (f["vel"] as Vector2).normalized()
		if f["splinter"]:
			# Écharde de bois (charleston) : un trait fin, la pointe devant.
			c.draw_line(pos - dir * 13.0, pos + dir * 6.0, Art.bc("encre"), 3.4, true)
			c.draw_line(pos - dir * 11.0, pos + dir * 5.0, Art.bc("racine", "bois"), 1.8, true)
			continue
		# Éclat de pierre (caisse claire) : un petit polygone qui tourne, une veine de braise.
		var sr: float = f["r"]
		var rot := dir.rotated(t * 8.0)
		var q := PackedVector2Array([pos + rot * sr * 1.4, pos + rot.orthogonal() * sr, pos - rot * sr * 1.1, pos - rot.orthogonal() * sr * 0.7])
		c.draw_colored_polygon(q, rock)
		Art.outline(c, q, Art.bc("encre"), 1.2)
		c.draw_line(pos - rot * sr * 0.5, pos + rot * sr * 0.6, Art.bc("braise"), 1.2, true)


## L'Ancien endormi : la cime basse, les yeux clos ; arène ouverte, la braise couve sous ses arcades.
static func draw_sleeper(a: Node2D) -> void:
	var feet: Vector2 = a.center + Vector2(0, 78.0 * FEET)
	var xf := Transform2D(0.0, feet)
	var atlas = BossBake.get_atlas(a, Ancien)
	if BossBake.no_render():
		return
	if atlas == null or not atlas.draw_blend(a, "sol", "p1", 0.0, xf):
		a.draw_set_transform_matrix(xf)
		Ancien.draw(a, Vector2.ZERO, Ancien.HEIGHT, {"groupe": "sol", "phase": 1})
	if atlas == null or not atlas.draw_blend(a, "corps", "dort", 0.0, xf):
		a.draw_set_transform_matrix(xf)
		Ancien.draw(a, Vector2.ZERO, Ancien.HEIGHT, {"sleep": true})
	a.draw_set_transform_matrix(Transform2D.IDENTITY)
	if a.state == "ouverte":
		var ux := xf * Transform2D(0.0, Vector2.ONE * Ancien.HEIGHT / 100.0, 0.0, Vector2.ZERO)
		var pulse := 0.45 + 0.35 * sin(a.t * 2.0)
		for e in Ancien.EYES:
			Ink.halo(a, ux * e[0], 12.0, Art.bc("braise"), 1.0 + 1.5 * pulse)


## Après la victoire : une clairière moussue et un jeune chêne, là où se tenait l'Ancien ; un grand chêne
## quand sa vraie forme (le Socle) est vaincue aussi (arena.adult, groupe « adulte »).
static func draw_victory(a: Node2D) -> void:
	var feet: Vector2 = a.center
	var xf := Transform2D(0.0, feet)
	var atlas = BossBake.get_atlas(a, Ancien)
	if BossBake.no_render():
		return
	var g := "adulte" if a.adult() else "vaincu"
	if atlas == null or not atlas.draw_blend(a, g, g, 0.0, xf):
		a.draw_set_transform_matrix(xf)
		Ancien.draw(a, Vector2.ZERO, Ancien.HEIGHT, {"groupe": g})
		a.draw_set_transform_matrix(Transform2D.IDENTITY)
	Art.glow(a, feet + Vector2(0, -20), 36.0, "racine")
