## Socle des vraies formes de l'étage II (jalon 15, V2 : Rhizome, Harfang terré) : partition sur les temps, coups en trois temps, batterie qui attaque, zones annoncées et projectiles.
##
## Un boss d'étage (etage_arene.gd) qui étend ce script n'écrit que :
##   - SCORE : par phase (1 à 5), des phrases de 16 temps, chacune une liste de [temps, attaque] ;
##     la boucle de la phase commence à la mesure qui suit son entrée ;
##   - GESTE : par attaque, [annonce, geste] en temps avant la frappe : 1) l'annonce (la zone se
##     dessine, le corps se ramasse), 2) le geste (le corps s'arme, la zone se fige), 3) la frappe,
##     pile sur son temps ; puis « suite » temps de reprise (GESTE[k][2], facultatif) ;
##   - DRUMS : par phase, ce que la batterie déclenche, en doubles croches d'une mesure de 4 temps
##     ({"kick": [0, 8], "caisse": [4, 12], "charleston": […], "douce": […]}) : _drum(sorte, temps) ;
##   - _strike(kind) / _gesture(kind) / _announce(kind) et son dessin.
## L'horloge : le morceau du boss s'il en a un (boss_sync.gd), sinon la musique du jeu (Music.clock, la
## même que la loi des murs), sinon l'horloge du combat (robots) : un temps = LOOP_BEAT (0,75 s).
## Zones (hazards) : cercle, cone, ligne, anneau (Art.telegraph), chemin (suite de lignes) ; chacune
## frappe sur son temps (« at », en temps), reste « linger » temps, blesse une fois. Projectiles
## (shots) : épine, plume, braise, motte, dessinés à l'encre. Les dégâts suivent damage_scale.
class_name FormeGaleries
extends BossBase

## Temps d'une phrase (4 mesures de 4 temps).
const PHRASE := 16.0
## Pause de changement de phase (temps, arrondie à la mesure suivante).
const PHASE_BEATS := 4.0

var attack := ""
## Temps (horloge des temps) de la frappe de l'attaque en cours, et sa fin.
var strike_at := 0.0
var end_at := 0.0
var stage := ""
## Données de l'attaque en cours (cible, direction…), libres pour le boss.
var ad: Dictionary = {}
## Début (en temps) de la boucle de la phase ; -1 : à caler.
var origin := -1.0
var _score_phase := 0
var _last_hit := -INF
var _drum_done := -INF
## Zones annoncées et projectiles en vol.
var hazards: Array = []
var shots: Array = []
## Compteurs (tests) : frappes sur leur temps, coups de batterie joués.
var strikes: Array = []
var drums_played: Dictionary = {}
## Lueur de la phase 5 (0 → 1).
var rage := 0.0
var _rng := RandomNumberGenerator.new()


# --- Horloge des temps ---

func beat_len() -> float:
	return super.beat_len() if sync != null else LOOP_BEAT


func beats_now() -> float:
	if sync != null:
		return super.beats_now()
	return _beats


## Temps croissants : l'horloge de la musique (Music.clock) boucle toutes les MusicSynth.LOOP s ; on la
## déplie (comme etage_murs.gd), sans jamais revenir en arrière.
var _beats := 0.0
var _beats_seeded := false
const MusicSynthRef = preload("res://scripts/music_synth.gd")


func _physics_process(delta: float) -> void:
	var want := loop_time() / LOOP_BEAT
	if not _beats_seeded:
		_beats_seeded = true
		_beats = want
	else:
		var span := MusicSynthRef.LOOP / LOOP_BEAT
		var diff := fposmod(want - fposmod(_beats, span), span)
		if diff < span * 0.5:
			_beats += diff
	super._physics_process(delta)


## Toujours sur la grille : le morceau s'il joue, sinon l'horloge de la musique ou du combat.
func on_music_grid() -> bool:
	return sync == null or (sync.running and sync.stage == "")


## Temps de la mesure suivante (multiple de 4) au moins « lead » temps après maintenant.
func next_bar(lead := 0.0) -> float:
	return ceilf((beats_now() + lead - 0.001) / 4.0) * 4.0


# --- Partition ---

func _score() -> Dictionary:
	return get_script().get_script_constant_map().get("SCORE", {})


func _geste(kind: String) -> Array:
	var g: Dictionary = get_script().get_script_constant_map().get("GESTE", {})
	return g.get(kind, [2.0, 1.0, 1.0])


## Prochain coup de la partition après « after » (temps) : {"at", "kind"}, {} sans partition.
func next_hit(after: float) -> Dictionary:
	var sc: Dictionary = _score()
	if not sc.has(phase):
		return {}
	var phrases: Array = sc[phase]
	var length := PHRASE * phrases.size()
	var loop_i := floorf((after - origin) / length)
	for k in 2:
		var o := origin + (loop_i + k) * length
		for i in phrases.size():
			for h in phrases[i]:
				var at: float = o + i * PHRASE + float(h[0])
				if at > after + 0.001:
					return {"at": at, "kind": str(h[1])}
	return {}


func _fight_step(delta: float) -> void:
	var now := beats_now()
	if origin < 0.0 or _score_phase != phase:
		_score_phase = phase
		origin = next_bar(1.0)
		_last_hit = origin - 0.01
		_drum_done = now
	_drums_step(now)
	var wanted := phase_for(hp / max_hp)
	if wanted > phase and (attack == "" or stage == "suite"):
		if attack != "":
			_attack_end(attack)
			attack = ""
			stage = ""
		_enter_phase(wanted)
		return
	if attack != "":
		_attack_step(delta, now)
		return
	var nxt := next_hit(maxf(_last_hit, now))
	if nxt.is_empty():
		return
	var g := _geste(nxt["kind"])
	if nxt["at"] - now <= float(g[0]) + float(g[1]):
		_last_hit = nxt["at"]
		# Enraciné : un coup sur deux seulement (la grille ne ralentit pas).
		if cadence() < 0.999 and int(nxt["at"]) % 2 == 1:
			return
		var kind := _swap(str(nxt["kind"]))
		if kind == "":
			return
		attack = kind
		strike_at = nxt["at"]
		end_at = strike_at + float(g[2] if g.size() > 2 else 1.0)
		stage = "annonce"
		ad = {}
		_announce(kind)


func _attack_step(delta: float, now: float) -> void:
	var g := _geste(attack)
	if stage == "annonce" and now >= strike_at - float(g[1]):
		stage = "geste"
		_gesture(attack)
	if stage != "frappe" and stage != "suite" and now >= strike_at:
		stage = "frappe"
		strikes.append(now)
		_strike(attack)
	elif stage == "frappe":
		stage = "suite"
	if stage == "suite" and now >= end_at:
		var k := attack
		attack = ""
		stage = ""
		_attack_end(k)
	_attack_tick(attack, delta, now)


## Entre dans la phase n : pause jusqu'à la mesure suivante, zones effacées, partition recalée.
func _enter_phase(n: int) -> void:
	phase = n
	attack = ""
	stage = ""
	hazards = hazards.filter(func(h): return float(h["at"]) < beats_now())
	transition = loop_snap(PHASE_BEATS * beat_len(), 4.0)
	origin = -1.0
	_on_phase(n)


# --- Batterie ---

func _drums_step(now: float) -> void:
	var all: Dictionary = get_script().get_script_constant_map().get("DRUMS", {})
	var pw: Dictionary = all.get(phase, {})
	if pw.is_empty() or now <= _drum_done:
		_drum_done = maxf(_drum_done, now)
		return
	# Doubles croches passées depuis le dernier pas (au plus une mesure).
	var from := maxf(_drum_done, now - 4.0)
	var s0 := int(floor(from * 4.0)) + 1
	var s1 := int(floor(now * 4.0))
	for s in range(s0, s1 + 1):
		var six := posmod(s, 16)
		for src in pw:
			if six in pw[src]:
				drums_played[src] = int(drums_played.get(src, 0)) + 1
				_drum(str(src), s / 4.0)
	_drum_done = now


# --- À écrire dans le boss ---

func _announce(_kind: String) -> void:
	pass


func _gesture(_kind: String) -> void:
	pass


func _strike(_kind: String) -> void:
	pass


func _attack_tick(_kind: String, _delta: float, _now: float) -> void:
	pass


func _attack_end(_kind: String) -> void:
	pass


func _drum(_src: String, _beat: float) -> void:
	pass


func _on_phase(_n: int) -> void:
	pass


## Une attaque impossible maintenant devient une autre ("" : sautée).
func _swap(kind: String) -> String:
	return kind


# --- Zones annoncées ---

## Ajoute une zone : forme (Art.telegraph : cercle, cone, ligne, anneau ; ou chemin = {"type":
## "chemin", "points", "largeur"}), frappe au temps « at », annoncée « lead » temps avant, blesse
## « damage » une fois, reste « linger » temps (dégâts au contact pendant ce temps si « burn »).
func hazard(forme: Dictionary, at: float, lead: float, damage: float, linger := 0.4, extra := {}) -> Dictionary:
	var h := {"forme": forme, "at": at, "lead": lead, "damage": damage, "linger": linger, "hit": false}
	h.merge(extra)
	hazards.append(h)
	return h


## Le point est-il dans la forme (marge en px) ?
static func in_forme(f: Dictionary, p: Vector2, margin := 0.0) -> bool:
	match str(f.get("type", "")):
		"cercle":
			return p.distance_to(f["centre"]) < float(f["rayon"]) + margin
		"cone":
			var to: Vector2 = p - f["centre"]
			if to.length() > float(f["rayon"]) + margin:
				return false
			return absf(wrapf(to.angle() - float(f["direction"]), -PI, PI)) < float(f["ouverture"]) * 0.5 + margin / maxf(1.0, to.length())
		"ligne":
			return _seg_dist(p, f["de"], f["a"]) < float(f["largeur"]) * 0.5 + margin
		"anneau":
			var d: float = p.distance_to(f["centre"])
			if d < float(f["interieur"]) - margin or d > float(f["rayon"]) + margin:
				return false
			var a: float = (p - f["centre"]).angle()
			var a0: float = f["debut"]
			var a1: float = f["fin"]
			return fposmod(a - a0, TAU) <= fposmod(a1 - a0, TAU) + 0.001 or absf(a1 - a0) >= TAU - 0.001
		"chemin":
			var pts: PackedVector2Array = f["points"]
			for i in pts.size() - 1:
				if _seg_dist(p, pts[i], pts[i + 1]) < float(f["largeur"]) * 0.5 + margin:
					return true
	return false


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func _hazards_step(now: float) -> void:
	var p = main.player
	var keep: Array = []
	for h in hazards:
		var at: float = h["at"]
		if now >= at and now <= at + float(h["linger"]) and not h["hit"]:
			if in_forme(h["forme"], p.position, p.radius * 0.6) and p.dash_time <= 0.0:
				h["hit"] = true
				hurt(float(h["damage"]))
		if not h.get("struck", false) and now >= at:
			h["struck"] = true
			if h.has("on_strike"):
				h["on_strike"].call(h)
		if now <= at + float(h["linger"]) + 0.6:
			keep.append(h)
	hazards = keep


func hurt(amount: float) -> void:
	main.player.take_hit(amount * damage_scale, self)


## Pire temps avant qu'une zone touche « pos » (robots).
func danger_time(pos: Vector2, margin := 26.0) -> float:
	var best := INF
	var now := beats_now()
	for h in hazards:
		if in_forme(h["forme"], pos, margin) and now <= float(h["at"]) + float(h["linger"]):
			best = minf(best, maxf(0.0, (float(h["at"]) - now) * beat_len()))
	for s in shots:
		if (s["pos"] as Vector2).distance_to(pos) < float(s["r"]) + margin + 40.0:
			best = minf(best, 0.2)
	if not hidden() and pos.distance_to(position) < radius + margin + 20.0:
		best = 0.0
	return best


## Hors d'atteinte (sous terre, en vol) : aucun coup direct ne le touche.
func hidden() -> bool:
	return false


## Sous terre ou en vol, le corps n'est pas là où on le voyait : pas de dégâts au contact (le Rhizome
## plongé laissait une morsure invisible là où sa tête était sortie ; robot d'aventure, jalon 15 R).
func contact_off() -> bool:
	return hidden()


func take_damage(amount: float, crit: bool, dot := false) -> void:
	if hidden() and not dot:
		return
	# Verrou de phase : tant que la phase suivante n'a pas commencé, la vie ne passe pas sous son
	# seuil (chaque phase se joue, même sous un gros coup ; la mort seulement en phase 5).
	if phase <= phase_limits.size():
		amount = minf(amount, maxf(0.0, hp - (max_hp * float(phase_limits[phase - 1]) - 0.01)))
	super.take_damage(amount, crit, dot)


# --- Projectiles ---

func shoot(at: Vector2, vel: Vector2, kind: String, damage: float, r := 8.0, life := 2.4) -> void:
	shots.append({"pos": at, "vel": vel, "kind": kind, "damage": damage, "r": r, "life": life, "t": 0.0})


func _shots_step(delta: float) -> void:
	var p = main.player
	var keep: Array = []
	for s in shots:
		s["t"] += delta
		s["pos"] += s["vel"] * delta
		if s.get("drag", 0.0) > 0.0:
			s["vel"] *= maxf(0.0, 1.0 - float(s["drag"]) * delta)
		if (s["pos"] as Vector2).distance_to(p.position) < float(s["r"]) + p.radius and p.dash_time <= 0.0:
			hurt(float(s["damage"]))
			continue
		if float(s["t"]) < float(s["life"]) and (s["pos"] as Vector2).distance_to(arena.center) < arena.radius + 40.0:
			keep.append(s)
	shots = keep


func _projectiles_step(delta: float) -> void:
	_shots_step(delta)
	_hazards_step(beats_now())
	if phase >= 5 and not dead:
		rage = minf(1.0, rage + delta / 1.5)


func _clear_attacks() -> void:
	hazards.clear()
	shots.clear()
	attack = ""
	stage = ""


# --- Dessin commun ---

## Zones au sol (draw_marks du boss) : annonce qui se remplit jusqu'à la frappe, éclair ensuite.
func draw_hazards(c: CanvasItem) -> void:
	var now := beats_now()
	for h in hazards:
		var at: float = h["at"]
		var f: Dictionary = h["forme"]
		if now < at:
			var p := clampf(1.0 - (at - now) / maxf(0.01, float(h["lead"])), 0.0, 1.0)
			if now < at - float(h["lead"]):
				continue
			_tele(c, f, p, -1.0)
		else:
			var k := (now - at) / maxf(0.2, float(h["linger"]) + 0.3)
			if k <= 1.0:
				_tele(c, f, 1.0, k)


func _tele(c: CanvasItem, f: Dictionary, p: float, frappe: float) -> void:
	# Une annonce à peine commencée : contour seul (une forme réduite à presque rien ne se triangule pas).
	if p < 0.1:
		p = 0.0
	if str(f.get("type", "")) == "chemin":
		var pts: PackedVector2Array = f["points"]
		for i in pts.size() - 1:
			Art.telegraph(c, {"type": "ligne", "de": pts[i], "a": pts[i + 1], "largeur": f["largeur"]}, p, frappe, t)
		return
	Art.telegraph(c, f, p, frappe, t)


## Projectiles à l'encre (draw_overlay du boss).
func draw_shots(c: CanvasItem) -> void:
	for s in shots:
		var at: Vector2 = s["pos"]
		var v: Vector2 = s["vel"]
		var dir := v.normalized() if v.length() > 1.0 else Vector2.RIGHT
		var r: float = s["r"]
		match str(s["kind"]):
			"epine":
				var pts := PackedVector2Array([at + dir * r * 1.8, at + dir.orthogonal() * r * 0.5 - dir * r, at - dir.orthogonal() * r * 0.5 - dir * r])
				c.draw_colored_polygon(pts, Art.bc("ronce", "detail"))
				c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Art.c("contour"), 1.5, true)
			"plume":
				c.draw_line(at - dir * r * 1.6, at + dir * r * 1.6, Art.c("contour"), 2.0, true)
				for k in 3:
					var q := at - dir * r * (1.0 - k * 0.8)
					c.draw_line(q, q + (dir.orthogonal() - dir * 0.6) * r * 0.7, Art.ec("cendre", "clair"), 1.5, true)
					c.draw_line(q, q + (-dir.orthogonal() - dir * 0.6) * r * 0.7, Art.ec("cendre", "clair"), 1.5, true)
				c.draw_circle(at + dir * r * 1.6, 2.0, Art.bc("braise"))
			"braise":
				c.draw_circle(at, r * 1.6, Color(Art.bc("braise"), 0.25))
				c.draw_circle(at, r, Art.bc("braise"))
				c.draw_circle(at, r * 0.45, Art.c("danger_eclair"))
			_:
				c.draw_circle(at, r, Art.etc("galeries", "terre") if Art.ETAGES.has("galeries") else Color("6b5236"))
				c.draw_arc(at, r, 0.0, TAU, 12, Art.c("contour"), 1.5, true)
