## Socle commun des vraies formes de la descente (jalon 15, gardiens d'étage, classe VraieForme) : cinq phases, une partition sur les temps de la musique, la batterie qui attaque, la loi de l'étage.
##
## Une vraie forme est un BossBase (même vie, mêmes états, même interface d'ennemi) qui ajoute :
##   - cinq phases (PHASE_LIMITS_5 : 80, 60, 40, 20 %), chacune plus dense que la précédente ; la pause
##     entre deux phases dure jusqu'à la mesure suivante de la musique ;
##   - une partition (score) : par phase, une phrase de « len » temps (16 = quatre mesures) avec ses
##     « coups » [temps, attaque] et sa « batterie » [temps…]. Chaque coup est annoncé ANNOUNCE temps
##     avant et frappe exactement sur son temps (horloge du morceau : boss_sync.gd s'il y en a un, sinon
##     la boucle du code, LOOP_BEAT) ; chaque coup de batterie déclenche _drum (petits coups, plus
##     serrés à chaque phase). Un geste en trois temps : annonce (le corps se prépare), frappe sur le
##     temps, retombée (_strike_step jusqu'à la fin de « timer ») ;
##   - la loi de l'étage : accès à la nuit (autoload Nuit, étage I), aux murs (Murs, II), à la marée
##     (Maree, III), chacun facultatif (rien ne casse si la loi n'est pas montée : tests, surface) ;
##   - des parties frappables (boss_part.gd) : morceaux du corps hors de son centre (chapeaux du
##     Mycélium…), qui reçoivent les coups du héros et les renvoient au boss.
##
## À écrire dans la vraie forme : _setup (nombres et SCORE), _begin_attack(kind) (annonce : renvoie le
## nombre de temps d'annonce, -1 pour refuser), _strike(), _strike_step(delta), _drum(beat, flood),
## _enter_phase_fx(n), le dessin (comme BossBase).
class_name VraieForme
extends BossBase

const BossPart = preload("res://scripts/boss_part.gd")

## Seuils des phases 2 à 5 (part de vie).
const PHASE_LIMITS_5 := [0.8, 0.6, 0.4, 0.2]

## Partition : phase → {"len": temps de la phrase, "coups": [[temps, attaque]…], "batterie": [temps…],
## « deluge » facultatif : la batterie frappe aussi les contretemps}.
var score_5: Dictionary = {}
## Temps d'annonce par attaque (défaut 2).
var announce_beats: Dictionary = {}

## Attaque en cours ("" : aucune), étape (« annonce » / « frappe »), temps restant, durée de l'étape.
var attack := ""
var stage := ""
var timer := 0.0
var stage_time := 1.0
## Temps (compté sur l'horloge des temps) où tombe la frappe annoncée.
var strike_beat := -1.0
## Dernier temps entier vu par la partition.
var _last_beat := -1
## Nombre de coups joués (pour varier les gestes).
var cycle := 0
## Coups de batterie joués (lu par les tests).
var drums_played := 0
## Phases vues (lu par les tests).
var phases_seen: Array = [1]
## Attaques annoncées : nom → fois (lu par les tests).
var kinds_seen: Dictionary = {}
## Parties frappables vivantes.
var parts: Array = []


## Horloge des temps : le morceau du boss s'il joue, sinon la boucle du code (déterministe sans son).
func beat_clock() -> float:
	if sync != null and sync.running:
		return beats_now()
	return loop_time() / LOOP_BEAT


## Durée d'un temps (s).
func beat_s() -> float:
	if sync != null and sync.running:
		return beat_len()
	return LOOP_BEAT


func _fight_step(delta: float) -> void:
	var now := beat_clock()
	var b := int(floor(now))
	if _last_beat < 0:
		_last_beat = b
	var wanted := phase_for(hp / max_hp)
	if wanted > phase and stage != "frappe":
		_enter_phase(wanted)
		_last_beat = b
		return
	# La frappe annoncée tombe d'abord (sur son temps), puis les temps de la partition.
	if stage == "annonce":
		timer = (strike_beat - now) * beat_s() if strike_beat >= 0.0 else timer - delta * cadence()
		_announce_step(delta)
		if timer <= 0.0:
			stage = "frappe"
			stage_time = 0.0
			_strike()
	while _last_beat < b:
		_last_beat += 1
		# Une retombée qui finit sur ce temps laisse la place au coup suivant.
		if stage == "frappe" and timer <= 0.15:
			_strike_step(maxf(timer, 0.0) + 0.001)
			_end_attack()
		_on_beat(_last_beat)
	if stage == "frappe":
		timer -= delta
		_strike_step(delta)
		if timer <= 0.0:
			_end_attack()


## Un temps entier vient de tomber : batterie, puis le coup dont l'annonce part maintenant.
func _on_beat(b: int) -> void:
	var sc: Dictionary = score_5.get(phase, {})
	if sc.is_empty():
		return
	var n: int = int(sc.get("len", 16))
	var pos := posmod(b, n)
	var on_drum: bool = pos in sc.get("batterie", [])
	if on_drum or (sc.get("deluge", false) and pos % 2 == 1):
		drums_played += 1
		_drum(b, not on_drum)
	if attack != "":
		return
	for c in sc.get("coups", []):
		var kind: String = c[1]
		var lead: int = int(announce_beats.get(kind, 2))
		if posmod(int(c[0]) - lead, n) == pos:
			_start(kind, float(b + lead))
			return


func _start(kind: String, at_beat: float) -> void:
	attack = kind
	stage = "annonce"
	var lead := _begin_attack(kind)
	if lead < 0:
		attack = ""
		stage = ""
		return
	strike_beat = at_beat
	timer = (strike_beat - beat_clock()) * beat_s()
	stage_time = maxf(timer, 0.05)
	cycle += 1
	kinds_seen[kind] = int(kinds_seen.get(kind, 0)) + 1
	Sfx.play("annonce", anchor)


## Fin de l'attaque en cours (appelée par la frappe quand elle n'a plus rien à faire).
func _end_attack() -> void:
	attack = ""
	stage = ""
	strike_beat = -1.0
	timer = 0.0


## Avancée de l'annonce en cours (0 → 1), 0 hors annonce.
func announce_k() -> float:
	if stage != "annonce" or stage_time <= 0.0:
		return 0.0
	return clampf(1.0 - timer / stage_time, 0.0, 1.0)


func _enter_phase(n: int) -> void:
	phase = n
	if not n in phases_seen:
		phases_seen.append(n)
	_clear_attacks()
	# La reprise attend la mesure suivante : chaque phase repart sur le premier temps d'une mesure.
	transition = loop_snap(1.2, 4.0) if sync == null or not sync.running else 1.2
	_enter_phase_fx(n)


## Un point gardé dans l'arène, à « margin » du bord.
func in_arena(p: Vector2, margin: float) -> Vector2:
	var to: Vector2 = p - arena.center
	var lim: float = maxf(40.0, arena.radius - margin)
	return arena.center + to.limit_length(lim)


## Blesse le joueur.
func hurt(amount: float) -> void:
	main.player.take_hit(amount * damage_scale, self)


# --- Parties frappables ---

## Une partie frappable du corps (boss_part.gd) en pos, de rayon r ; ses coups comptent × mult.
func add_part(pos: Vector2, r: float, mult: float, tag := "") -> Node2D:
	var p = BossPart.new()
	p.boss = self
	p.position = pos
	p.radius = r
	p.mult = mult
	p.tag = tag
	parts.append(p)
	main.big_enemies.append(p)
	return p


func remove_part(p) -> void:
	parts.erase(p)
	main.big_enemies.erase(p)
	p.dead = true
	p.queue_free()


func clear_parts() -> void:
	for p in parts:
		main.big_enemies.erase(p)
		p.dead = true
		p.queue_free()
	parts = []


## Une partie a reçu un coup (déjà multiplié) : le boss prend les dégâts ; à remplacer pour réagir.
func on_part_hit(_p, amount: float, crit: bool) -> void:
	take_damage(amount, crit)


func _exit_tree() -> void:
	clear_parts()
	super._exit_tree()


func _die() -> void:
	clear_parts()
	super._die()


# --- Loi de l'étage (facultative) ---

func law(name_: String):
	return get_node_or_null("/root/" + name_)


## Lumière de la nuit en un point (0 noir → 1 plein jour) ; 1 sans nuit (etage_nuit.gd).
func night_light_at(pos: Vector2) -> float:
	return Nuit.light_at(pos)


## Une lueur passagère dans la nuit, qui décroît sur « life » s (rien sans nuit).
func night_flash(pos: Vector2, r: float, k := 1.0, life := 0.5) -> void:
	if Nuit.active():
		Nuit.add_light(pos, r, life, k)


## Masque du héros multiplié par k (0 : éteint) pendant « time » s (rien sans nuit).
func night_mask(k: float, time: float) -> void:
	if Nuit.active():
		Nuit.dim_mask(k, time)


# --- À écrire dans la vraie forme ---

## Annonce de l'attaque kind (attack/stage déjà posés) ; renvoie le nombre de temps d'annonce, -1 : refusée.
func _begin_attack(_kind: String) -> int:
	return 2


func _announce_step(_delta: float) -> void:
	pass


## Frappe sur le temps ; laisser timer à 0 (fin aussitôt) ou le poser pour une retombée qui dure.
func _strike() -> void:
	pass


func _strike_step(_delta: float) -> void:
	pass


## Un coup de batterie (temps entier b) ; « off » : contretemps du déluge.
func _drum(_b: int, _off: bool) -> void:
	pass


func _enter_phase_fx(_n: int) -> void:
	pass
