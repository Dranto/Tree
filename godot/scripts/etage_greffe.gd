## Épreuve de la Greffe tenue (jalon 15 P2, étage II « Les galeries », id « greffe ») : tenir une greffe de racine pendant huit mesures, pendant que les galeries s'ouvrent par vagues.
##
## - Reprend le siège des Cœurs (heart.gd) : une zone à tenir autour de la greffe, une barre (boss_bar.gd),
##   des vagues d'ennemis (main.spawn_enemy_at), l'avancée qui retombe hors de la zone, et qui repart de zéro
##   à la mort du héros. Ici l'avancée se compte en mesures de la loi des murs (Murs : une mesure =
##   « murs › temps » temps de la musique d'étage), pas en secondes.
## - Vagues guidées par les murs : à chaque mesure, quelques portes de la chambre sont tenues ouvertes
##   (Murs.hold) ; la bouche frémit, puis les ennemis y entrent. Plus la greffe prend, plus il y a de bouches
##   et d'ennemis (un colosse à partir de « grand_des »).
## - Fin : la greffe a pris (« mesures » tenues) : drapeau « etage2_greffe », les portes tenues sont relâchées,
##   les ennemis de la vague s'effacent, la greffe fleurit. Aucun texte d'histoire, aucun écran.
## - Réglages : data/etages.json › étage 2 › « greffe » (voir DEFAUT) ; accroches son nommées ci-dessous,
##   propres à la Greffe (synth.gd, même gamme que la zone, harmony.gd).
## Le robot (tests/aventure_test.gd) la finit avec tenir() ; le test tests/etage_greffe_test.gd avec step().
extends Node2D

const BossBar = preload("res://scripts/boss_bar.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const MusicSynth = preload("res://scripts/music_synth.gd")

const ETAGE := 2
const ID := "greffe"
## Chambre-galerie de l'épreuve (id de chambre de data/etages.json).
const CHAMBRE := "racine"
## Un temps de la musique d'étage, comme la loi des murs.
const BEAT := MusicSynth.CHORD_TIME / 4.0

## Accroches son (provisoires : sons existants).
const SND_VAGUE := "greffe_vague"
const SND_MESURE := "greffe_mesure"
const SND_PRISE := "greffe_prise"

## Réglages par défaut (surchargés par etages.json › étage 2 › « greffe »).
const DEFAUT := {
	"mesures": 8,            # mesures à tenir
	"zone": 175.0,           # rayon de la zone à tenir
	"recul": 0.5,            # vitesse à laquelle l'avancée retombe hors de la zone (part de l'avance)
	"delai_vague": 1.1,      # la bouche frémit avant que les ennemis entrent (s)
	"bouches_max": 3,        # portes ouvertes par vague au plus (une de plus toutes les 2 vagues)
	"base": 3,               # ennemis par bouche, vague 0
	"croissance": 1,         # ennemis de plus par bouche toutes les 2 vagues
	"sortes": ["fletri", "cendreux"],
	"part_seconde": 0.4,
	"grand": "colosse",
	"grand_des": 3,          # vague à partir de laquelle une bouche amène un grand
}

var main
var t := 0.0
var cfg: Dictionary = DEFAUT.duplicate()
var built := false
var center := Vector2.ZERO
var zone := 175.0
## Avancée en mesures tenues (0 à « mesures »), état (attend, siege, prise), vague en cours.
var progress := 0.0
var state := "attend"
var wave_index := 0
var finished := false
## Vague en préparation : [{pos, dir, n, grand}] et temps avant l'entrée ; bouches qui frémissent pour le dessin.
var pending: Array = []
var pending_t := -1.0
var spawned: Array = []
## Dernière mesure de Murs vue (une vague par mesure).
var _measure_seen := -1
var bloom := 0.0
var jolt := 0.0
var bar
var rng := RandomNumberGenerator.new()
var _veins: Array = []
var _since_draw := 1.0
var _ticks := 0


func _ready() -> void:
	z_index = 0
	rng.seed = 1509
	var shape := RandomNumberGenerator.new()
	shape.seed = 44
	for i in 9:
		_veins.append([TAU * i / 9.0 + shape.randf_range(-0.25, 0.25), shape.randf_range(0.5, 1.0), shape.randf_range(-0.5, 0.5)])


func _cfg(key: String):
	return cfg.get(key, DEFAUT.get(key))


## L'étage II est monté avec sa chambre d'épreuve.
func present() -> bool:
	if main == null or main.player == null or main.etage_map == null:
		return false
	if Etages.current() != ETAGE or main.etage_map.built != ETAGE:
		return false
	return not main.etage_map.room(CHAMBRE).is_empty()


## L'épreuve est à faire : présente, pas encore réussie.
func wanted() -> bool:
	return present() and not bool(Game.flags.get(Etages.flag(ETAGE, ID), false))


func is_done() -> bool:
	return bool(Game.flags.get(Etages.flag(ETAGE, ID), false))


func _physics_process(delta: float) -> void:
	var p := present()
	if p and not built:
		start()
	elif not p and built:
		stop()
	if not built:
		return
	t += delta
	bloom = maxf(0.0, bloom - delta / 1.2)
	jolt = maxf(0.0, jolt - delta * 3.0)
	step(delta)
	_since_draw += delta
	if _since_draw >= (1.0 / 30.0 if state == "siege" or bloom > 0.0 else 1.0 / 15.0) - 0.001:
		_since_draw = 0.0
		if main.player.position.distance_squared_to(center) < 1800.0 * 1800.0:
			queue_redraw()


# --- Mise en place ---

func start() -> void:
	var room: Dictionary = main.etage_map.room(CHAMBRE)
	if room.is_empty():
		return
	cfg = DEFAUT.duplicate()
	var own: Variant = Etages.value(ID, {}, ETAGE)
	if own is Dictionary:
		for k in own:
			cfg[k] = own[k]
	built = true
	center = room["pos"]
	zone = minf(float(_cfg("zone")), float(room["r"]) - 70.0)
	progress = 0.0
	wave_index = 0
	pending = []
	pending_t = -1.0
	spawned = []
	_measure_seen = -1
	_ticks = 0
	finished = is_done()
	state = "prise" if finished else "attend"
	bloom = 0.0
	if bar == null:
		bar = BossBar.new()
		main.hud.get_parent().add_child(bar)
		bar.marks = _marks()
	queue_redraw()


func stop() -> void:
	built = false
	_clear_wave()
	if bar != null:
		bar.hide_bar()
	if Murs.active():
		Murs.release_all()
	queue_redraw()


func _exit_tree() -> void:
	if bar != null and is_instance_valid(bar):
		bar.queue_free()


func _marks() -> Array:
	var out: Array = []
	var n := int(_cfg("mesures"))
	for i in range(1, n):
		out.append(float(i) / n)
	return out


# --- Le siège ---

## Une mesure de la loi des murs, en secondes.
func measure_seconds() -> float:
	var temps := 8.0
	if Murs.active():
		temps = float(Murs.temps)   # même garde (au moins 2 temps) que la loi elle-même
	return BEAT * temps


func ratio() -> float:
	return clampf(progress / float(_cfg("mesures")), 0.0, 1.0)


## Un pas de jeu : l'avancée, les vagues, la barre. Appelé par _physics_process (et par les tests).
func step(delta: float) -> void:
	if not built or finished:
		return
	var inside: bool = main.player.position.distance_to(center) < zone
	var dm := delta / measure_seconds()
	if inside:
		if state == "attend":
			state = "siege"
			_measure_seen = Murs.measure if Murs.active() else -1
		progress += dm
	else:
		progress = maxf(0.0, progress - dm * float(_cfg("recul")))
		if state == "siege" and progress <= 0.0:
			_back_to_wait()
	if state == "siege":
		if int(progress) > _ticks:
			_ticks = int(progress)
			jolt = 1.0
			Sfx.play(SND_MESURE)
		_ticks = mini(_ticks, int(progress))
		_wave_step(delta)
		_update_bar(inside)
		if progress >= float(_cfg("mesures")):
			take()
	elif bar != null:
		bar.hide_bar()


func _back_to_wait() -> void:
	state = "attend"
	_ticks = 0
	wave_index = 0
	_clear_wave()
	if Murs.active():
		Murs.release_all()


## Le héros est mort pendant le siège : la greffe se défait, tout est à recommencer.
## Renvoie true s'il y avait un siège en cours.
func reset_siege() -> bool:
	if not built or finished or state != "siege":
		return false
	progress = 0.0
	_back_to_wait()
	if bar != null:
		bar.hide_bar()
	return true


func _update_bar(inside: bool) -> void:
	if bar == null:
		return
	var left := ceili(float(_cfg("mesures")) - progress)
	bar.show_bar(Loc.t("La greffe"), 1.0 - ratio(),
		Loc.t("Tiens la greffe : %d mesures") % left if inside else Loc.t("Reviens à la greffe : elle se défait"),
		Art.ec("seve").lerp(Art.c("danger"), 0.35))


# --- Les vagues, guidées par les murs ---

func _wave_step(delta: float) -> void:
	spawned = spawned.filter(func(e): return is_instance_valid(e) and not e.dead and not e.is_queued_for_deletion())
	if pending_t >= 0.0:
		pending_t -= delta
		if pending_t <= 0.0:
			_enter()
	# Une vague par mesure : à chaque changement de mesure de la loi (sans la loi, au rythme du temps).
	var m := _measure_now()
	if m != _measure_seen:
		_measure_seen = m
		_open_mouths()


func _measure_now() -> int:
	if Murs.active():
		return Murs.measure
	return int(t / measure_seconds())


## Les bouches de la vague : des portes de la chambre, tenues ouvertes cette mesure.
func _open_mouths() -> void:
	if pending_t >= 0.0:
		return
	var ps: Array = Murs.passages(CHAMBRE) if Murs.active() else []
	var mouths: Array = []
	if ps.is_empty():
		# Sans loi (test sans carte) : une bouche à chaque coin de la chambre.
		for i in 3:
			var a := TAU * i / 3.0 + wave_index
			mouths.append({"index": -1, "centre": center + Vector2.from_angle(a) * (zone + 150.0), "vers": ""})
	else:
		var order := ps.duplicate()
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = order[i]
			order[i] = order[j]
			order[j] = tmp
		var k := mini(order.size(), mini(int(_cfg("bouches_max")), 1 + wave_index / 2))
		for i in k:
			mouths.append(order[i])
	pending = []
	var n := int(_cfg("base")) + int(_cfg("croissance")) * (wave_index / 2)
	for i in mouths.size():
		var mo: Dictionary = mouths[i]
		if int(mo.get("index", -1)) >= 0:
			Murs.hold(int(mo["index"]), false, 1)
		var dir: Vector2 = (mo["centre"] - center).normalized()
		pending.append({"pos": mo["centre"] - dir * 24.0, "dir": dir, "n": n,
			"grand": wave_index >= int(_cfg("grand_des")) and i == 0})
	pending_t = float(_cfg("delai_vague"))
	Sfx.play(SND_VAGUE)


## Les ennemis entrent par les bouches.
func _enter() -> void:
	pending_t = -1.0
	for mo in pending:
		for i in int(mo["n"]):
			var kinds: Array = _cfg("sortes")
			var kind: String = kinds[1] if rng.randf() < float(_cfg("part_seconde")) and kinds.size() > 1 else kinds[0]
			if mo["grand"] and i == 0:
				kind = str(_cfg("grand"))
			var side: Vector2 = Vector2(-mo["dir"].y, mo["dir"].x)
			_spawn(mo["pos"] + side * rng.randf_range(-40.0, 40.0) - mo["dir"] * float(i) * 18.0, kind)
		if main.get("fx") != null:
			main.fx.ring(mo["pos"], 12.0, 90.0, 0.4, Color(Art.ec("cendre"), 0.7), 3.0)
	pending = []
	wave_index += 1


func _spawn(pos: Vector2, kind: String) -> void:
	var e = main.spawn_enemy_at(main.etage_map.keep_inside(pos, 14.0), EnemyScript.kind_index(kind))
	spawned.append(e)


func _clear_wave() -> void:
	pending = []
	pending_t = -1.0
	for e in spawned:
		if is_instance_valid(e) and not e.dead:
			e.queue_free()
			if main.enemies.has(e):
				main.enemies.erase(e)
	spawned = []


# --- Fin ---

## La greffe a pris : drapeau, portes relâchées, vague effacée, floraison.
func take() -> void:
	if finished:
		return
	finished = true
	state = "prise"
	progress = float(_cfg("mesures"))
	bloom = 1.0
	_clear_wave()
	if Murs.active():
		Murs.release_all()
	if bar != null:
		bar.hide_bar()
	Game.flags[Etages.flag(ETAGE, ID)] = true
	SteamBridge.note_collection()
	Sfx.play(SND_PRISE)
	if main.get("fx") != null:
		main.fx.ring(center, 20.0, zone, 0.9, Color(Art.ec("seve", "clair"), 0.8), 5.0)
	if main.has_method("request_autosave"):
		main.request_autosave()


## Pour le robot : où se tenir pour tenir la greffe.
func hold_point() -> Vector2:
	return center + Vector2(0.0, zone * 0.4)


# --- Dessin ---

func _draw() -> void:
	if not built:
		return
	var seve := Art.ec("seve")
	var k := ratio()
	var b := 0.5 + 0.5 * sin(t * TAU / Anim.DUREE["respiration"])
	if finished:
		draw_circle(center, zone * 0.62, Color(seve, 0.05 + 0.03 * b))
		draw_arc(center, zone * 0.62, 0.0, TAU, 72, Color(seve, 0.12 + 0.06 * b), Art.TRAIT, true)
	else:
		var braise := Art.ec("cendre")
		var siege := state == "siege"
		draw_circle(center, zone, Color(Art.ec("cendre", "sombre"), 0.16 if siege else 0.1))
		# Racines de la greffe : elles s'enfoncent dans le sol et verdissent à mesure qu'elle prend.
		for v in _veins:
			var a: float = v[0]
			var pts := PackedVector2Array()
			for i in 7:
				var u := i / 6.0
				pts.append(center + Vector2.from_angle(a + v[2] * u * u) * lerpf(22.0, zone * v[1], u))
			draw_polyline(pts, Color(Art.c("ennemi").darkened(0.45), 0.7).lerp(Color(Art.c("decor_vivant"), 0.7), k), 4.0, true)
			var glow := braise.lerp(seve, k)
			glow.a = 0.25 + 0.2 * sin(t * 3.0 + a)
			draw_polyline(pts, glow, Art.TRAIT_FIN, true)
		var pulse := 0.5 + 0.5 * sin(t * (5.0 if siege else 2.0))
		var ring := braise.lerp(Art.ec("cendre", "clair"), pulse * 0.5)
		ring.a = 0.7 if siege else 0.4
		var dashes := 40
		for i in dashes:
			var a0 := TAU * i / dashes + t * 0.08
			draw_arc(center, zone, a0, a0 + TAU / dashes * 0.55, 4, ring, Art.TRAIT_FORT if siege else Art.TRAIT, true)
		# Huit crans, un par mesure : ceux qui sont tenus sont pleins.
		var n := int(_cfg("mesures"))
		for i in n:
			var a1 := -PI / 2.0 + TAU * i / n
			var on := float(i) < progress
			draw_circle(center + Vector2.from_angle(a1) * (zone - 10.0), 5.0 if on else 3.0,
				Art.ec("seve", "clair") if on else Color(Art.c("contour"), 0.45))
		if k > 0.0:
			draw_arc(center, zone - 10.0, -PI / 2.0, -PI / 2.0 + TAU * k, 96, Color(seve, 0.8), 3.0, true)
		# Les bouches qui vont s'ouvrir frémissent.
		if pending_t >= 0.0:
			var w := 1.0 - pending_t / maxf(0.01, float(_cfg("delai_vague")))
			for mo in pending:
				draw_circle(mo["pos"], 26.0 + 14.0 * w, Color(Art.ec("cendre", "clair"), 0.15 + 0.25 * w))
				draw_arc(mo["pos"], 34.0 + 10.0 * w, 0.0, TAU, 24, Color(Art.c("danger"), 0.4 + 0.4 * w), Art.TRAIT, true)
	_draw_graft(k, b)


## La greffe elle-même : un jeune plant greffé sur la racine, qui grandit avec l'avancée, fleurit à la fin.
func _draw_graft(k: float, b: float) -> void:
	var ink := Art.c("contour")
	var seve := Art.ec("seve")
	var h := lerpf(26.0, 62.0, k) * (1.0 + 0.03 * jolt)
	var sway := sin(t * 1.3) * 2.0 + sin(t * 60.0) * 1.2 * jolt
	var base := center + Vector2(0.0, 10.0)
	draw_circle(base + Vector2(0.0, 6.0), 26.0, Color(ink, 0.18))
	# Le nœud de greffe : une racine épaisse, le rejet greffé dessus.
	draw_line(base + Vector2(-30.0, 8.0), base, Color(Art.c("ennemi").darkened(0.5), 0.95), 8.0, true)
	draw_line(base, base + Vector2(30.0, 10.0), Color(Art.c("ennemi").darkened(0.5), 0.95), 8.0, true)
	var tip := base + Vector2(sway, -h)
	draw_line(base, tip, ink, 5.0, true)
	draw_line(base, tip, Color(Art.c("decor_vivant"), 0.9).lerp(seve, k), 3.0, true)
	var leaves := 2 + int(k * 6.0) + (3 if finished else 0)
	for i in leaves:
		var u := float(i + 1) / (leaves + 1)
		var p := base.lerp(tip, u)
		var side := 1.0 if i % 2 == 0 else -1.0
		var ang := -PI / 2.0 + side * (0.9 - 0.3 * u) + sway * 0.01
		var l := 12.0 + 8.0 * (1.0 - u)
		draw_line(p, p + Vector2.from_angle(ang) * l, Color(Art.c("decor_vivant"), 0.95), 3.0, true)
	if finished:
		var bl := 1.0 - bloom
		draw_circle(tip, 8.0 + 8.0 * bl + 2.0 * b, Color(Art.ec("seve", "clair"), 0.35 + 0.2 * b))
		for i in 5:
			var a := TAU * i / 5.0 + t * 0.2
			draw_circle(tip + Vector2.from_angle(a) * (7.0 + 4.0 * bl), 3.5, Color(Art.ec("seve", "clair"), 0.9))
