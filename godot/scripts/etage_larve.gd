## Épreuve de la Larve aveugle (jalon 15 P1, étage I « L'humus », id « larve ») : un ver géant qu'on ne tue pas, qui chasse au bruit dans la chambre-galerie de Racine, et qu'il faut mener sous les stalactites de racines.
##
## - Bruit : un coup de l'attaque, une compétence, une esquive sont entendus de loin ; la marche ne l'est
##   que sur les temps forts de la musique d'étage (marcher sur les temps faibles, c'est être discret) ;
##   près d'un champignon qui sonne, tout bruit est étouffé. La larve file vers le dernier bruit entendu,
##   écoute, puis rôde. Au contact elle mord (dégâts réglés dans etages.json › larve).
## - Règle de l'étage (la nuit, etage_nuit.gd) : la larve est aveugle, le héros presque : un bruit éclaire
##   son point de départ (on voit son propre vacarme), un rugissement éteint un instant le masque du
##   héros (Nuit.dim_mask), les champignons qui sonnent sont des sources de lumière qui battent sur les
##   temps, le piège et la chute des stalactites éclairent. Sans la nuit (réglage coupé), l'épreuve joue
##   pareil, seulement en pleine lumière.
## - Vie de la larve : elle sort d'un terrier au bord de la chambre (le corps se déroule, rien n'apparaît
##   d'un coup), chasse, est assommée, et à la fin se retire dans son terrier en rampant, jusqu'au dernier
##   anneau. Aucune apparition ni disparition : tout se voit marcher.
## - Piège : trois stalactites de racines pendent au centre de la chambre ; quand la larve passe dessous
##   en chassant un bruit, le piège brille, tremble, puis tombe. Une larve écrasée est assommée un moment ; le piège repousse.
## - Fin : après « chutes » écrasements, la larve rejoint son terrier, le piège reste tombé et le
##   drapeau « etage1_larve » est posé (la faille de l'étage s'ouvre). Aucun texte, aucun écran : la larve
##   rugit, le piège brille.
## - Réglages : data/etages.json › étage 1 › « larve » (voir DEFAUT) ; accroches son nommées ci-dessous,
##   en attendant les vrais sons (même gamme que la zone, harmony.gd).
## Le robot (tests/aventure_test.gd) la termine en marchant : bot_input() (main.bot_input quand bot_drive).
extends Node2D

const MusicSynth = preload("res://scripts/music_synth.gd")

const ETAGE := 1
const ID := "larve"
## Chambre-galerie de l'épreuve (id de chambre de data/etages.json).
const CHAMBRE := "racine"

## Accroches son (sons propres de la descente, synth.gd, accordés sur la gamme de la zone).
const SND_RUGIT := "larve_rugit"
const SND_ECOUTE := "larve_ecoute"
const SND_BRILLE := "larve_brille"
const SND_CHUTE := "larve_chute"
const SND_CHAMPIGNON := "larve_champignon"
const SND_FIN := "larve_fin"

## Réglages par défaut (surchargés par etages.json › étage 1 › « larve »).
const DEFAUT := {
	"chutes": 3,             # écrasements à obtenir
	"vitesse_rode": 46.0,
	"vitesse_chasse": 250.0,
	"rayon_tir": 380.0,      # portée du bruit d'un coup
	"rayon_competence": 620.0,
	"rayon_esquive": 480.0,
	"rayon_pas": 300.0,      # marche sur un temps fort
	"etouffe": 0.25,         # part de la portée près d'un champignon
	"rayon_masque": 95.0,
	"rayon_piege": 105.0,
	"annonce_piege": 0.7,    # le piège brille puis tombe (s)
	"recharge_piege": 7.0,
	"assomme": 3.5,
	"degats": 14.0,
	"recharge_morsure": 1.2,
	"champignons": 7,
}
const SEG := 34.0
## Un temps de la musique d'étage (comme etage_murs.gd), quatre temps par mesure, 1 et 3 forts.
const BEAT := MusicSynth.CHORD_TIME / 4.0
## Rayon du terrier ; vitesse de sortie et de retraite (px/s).
const HOLE_R := 34.0
const SORTIE := 70.0
const RETRAITE := 130.0

var main
var t := 0.0
var cfg: Dictionary = DEFAUT.duplicate()
var active := false
var center := Vector2.ZERO
var room_r := 340.0
var inward := Vector2.UP
var start_pos := Vector2.ZERO
## Terrier de la larve (au bord de la chambre) : elle en sort, elle y rentre.
var hole := Vector2.ZERO
var mushrooms: Array = []

## Larve : tête, corps (suiveurs), état (sort, rode, chasse, ecoute, assomme, creuse), cible, minuterie.
var head := Vector2.ZERO
var dir := Vector2.RIGHT
var segs: Array = []
var state := "rode"
var target := Vector2.ZERO
var timer := 0.0
var _wander := 0.0
var _bite_cd := 0.0
var _roar_cd := 0.0
var falls := 0
var finished := false
## Dernier écrasement subi : après l'étourdissement, elle rentre au terrier.
var leaving := false
## Le robot conduit le héros (main.bot_input) : il marche, sans aucune téléportation.
var bot_drive := false
## Temps de la musique d'étage écoulés (calés sur Music.clock quand elle joue, sinon libres).
var beats := 0.0
var _clock := -1.0
## Piège : 0 tombé → 1 prêt ; annonce en cours (s, -1 sinon) ; stalactites {pos, fall (-1 pend, 0..1 tombe), t}.
var trap_k := 1.0
var warn := -1.0
var stalactites: Array = []
## Bruits récents pour le dessin : {pos, r, age}.
var rings: Array = []
var body: Node2D
var _beat_i := -1
var _step_from := Vector2.INF
var _prev_shot := 99.0
var _prev_cast := 0.0
var _prev_dash := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 0
	rng.seed = 1507


func _cfg(key: String):
	return cfg.get(key, DEFAUT.get(key))


## L'épreuve existe dans l'étage en cours : l'étage I, pas encore faite, carte montée.
func wanted() -> bool:
	if main == null or main.player == null or main.etage_map == null:
		return false
	if Etages.current() != ETAGE or main.etage_map.built != ETAGE:
		return false
	if main.etage_map.room(CHAMBRE).is_empty():
		return false
	return not bool(Game.flags.get(Etages.flag(ETAGE, ID), false))


func _physics_process(delta: float) -> void:
	var w := wanted()
	if w and not active:
		start()
	elif not w and active:
		stop()
	if not active:
		return
	t += delta
	_follow_beats(delta)
	_listen(delta)
	_step(delta)
	if not active:
		return
	_trap_step(delta)
	# Dans le noir de l'étage (loi « nuit ») : la larve luit à peine, le piège brille, les chutes éclairent.
	if Nuit.active():
		var env := exp(-fposmod(beats, 1.0) * 3.5) * (1.0 if int(floor(beats)) % 2 == 0 else 0.55)
		for m in mushrooms:
			Nuit.add_light(m + Vector2(0, -10), 120.0, 0.1, 0.3 + 0.5 * env)
		Nuit.add_light(head, 110.0, 0.1, 0.4 * _emerged(head))
		var wk := clampf(warn / maxf(0.01, float(_cfg("annonce_piege"))), 0.0, 1.0) if warn >= 0.0 else 0.0
		Nuit.add_light(center, float(_cfg("rayon_piege")) * 1.4, 0.1, 0.3 * trap_k + 0.6 * wk)
	for r in rings:
		r["age"] += delta
	rings = rings.filter(func(r): return r["age"] < 0.9)
	Redessin.une_fois(self)
	if body != null:
		body.position = head
		Redessin.une_fois(body)


# --- Mise en place ---

func start() -> void:
	active = true
	cfg = DEFAUT.duplicate()
	var over = Etages.value(ID, {}, ETAGE)
	if over is Dictionary:
		cfg.merge(over, true)
	var room: Dictionary = main.etage_map.room(CHAMBRE)
	center = room["pos"]
	room_r = float(room["r"])
	inward = (main.etage_map.ORIGIN - center).normalized()
	hole = center + inward.rotated(PI * 0.5) * (room_r - 52.0)
	start_pos = hole
	head = hole
	dir = (center - hole).normalized()
	# Tout le corps est dans le terrier : il se déroule quand la tête avance.
	segs = []
	for i in 8:
		segs.append(hole)
	state = "sort"
	target = center
	timer = 0.0
	_wander = 1.5
	falls = 0
	finished = false
	leaving = false
	trap_k = 1.0
	warn = -1.0
	rings = []
	_build_stalactites()
	_build_mushrooms()
	if body == null:
		body = _Body.new()
		body.owner_node = self
		main.actors_layer.add_child(body)
	body.position = head


func stop() -> void:
	active = false
	if body != null and is_instance_valid(body):
		body.queue_free()
	body = null
	queue_redraw()


func _build_stalactites() -> void:
	stalactites = []
	var rp := float(_cfg("rayon_piege"))
	for i in 3:
		stalactites.append({"pos": center + Vector2.from_angle(TAU * i / 3.0 + 0.5) * rp * 0.62, "fall": -1.0, "t": 0.0})


func _build_mushrooms() -> void:
	mushrooms = []
	var n := int(_cfg("champignons"))
	var guard := 0
	while mushrooms.size() < n and guard < 200:
		guard += 1
		var p := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(room_r * 0.45, room_r - 50.0)
		if p.distance_to(center) < float(_cfg("rayon_piege")) + 45.0 or p.distance_to(start_pos) < 110.0:
			continue
		var ok := true
		for m in mushrooms:
			if m.distance_to(p) < 90.0:
				ok = false
		if ok:
			mushrooms.append(p)


# --- Bruit ---

## Un bruit à pos, de portée r (étouffé près d'un champignon). La larve l'entend si elle est à portée.
func make_noise(pos: Vector2, r: float) -> void:
	if not active or finished:
		return
	if masked(pos):
		r *= float(_cfg("etouffe"))
	rings.append({"pos": pos, "r": r, "age": 0.0})
	if rings.size() > 12:
		rings.pop_front()
	# La nuit : son propre vacarme s'éclaire un instant à l'endroit où on le fait.
	Nuit.add_light(pos, minf(r * 0.35, 170.0), 0.35, 0.5)
	if state == "assomme" or state == "creuse" or state == "sort":
		return
	if head.distance_to(pos) <= r:
		if state == "rode" and _roar_cd <= 0.0:
			_roar()
		# Un bruit hors de la chambre (couloir, chambre voisine) : elle file au bord le plus proche et y
		# écoute ; sans cette borne, la tête restait collée au bord, en chasse, sans jamais écouter.
		target = center + (pos - center).limit_length(room_r - 50.0)
		state = "chasse"


func masked(pos: Vector2) -> bool:
	var mr := float(_cfg("rayon_masque"))
	for m in mushrooms:
		if m.distance_squared_to(pos) < mr * mr:
			return true
	return false


func _listen(delta: float) -> void:
	var p = main.player
	_bite_cd -= delta
	_roar_cd -= delta
	# Les coups, les compétences et l'esquive du héros.
	var shot: float = p.since_shot
	if shot < _prev_shot and shot < 0.1:
		make_noise(p.position, float(_cfg("rayon_tir")))
	_prev_shot = shot
	if p.cast_anim > _prev_cast + 0.001:
		make_noise(p.position, float(_cfg("rayon_competence")))
	_prev_cast = p.cast_anim
	if p.dash_time > _prev_dash + 0.001:
		make_noise(p.position, float(_cfg("rayon_esquive")))
	_prev_dash = p.dash_time
	# Les pas : entendus seulement quand un temps fort tombe et que le héros a bougé depuis le dernier.
	var bi := int(floor(beats))
	if bi != _beat_i:
		_beat_i = bi
		var strong := bi % 2 == 0
		for m in mushrooms:
			if p.position.distance_to(m) < 700.0:
				Sfx.play(SND_CHAMPIGNON, m, 1.0 if strong else 0.8)
				break
		if strong:
			if _step_from != Vector2.INF and p.position.distance_to(_step_from) > 24.0:
				make_noise(p.position, float(_cfg("rayon_pas")))
			_step_from = p.position


# --- La larve ---

func _roar() -> void:
	_roar_cd = 2.5
	Sfx.play(SND_RUGIT, head)
	main.fx.shake(0.18)
	main.fx.ring(head, 20.0, 150.0, 0.6, Color(Art.ec("racine", "clair"), 0.7), 4.0)
	# Le rugissement éteint un instant le masque du héros (la règle de la nuit).
	Nuit.dim_mask(0.35, 1.2)


func _step(delta: float) -> void:
	var speed := 0.0
	match state:
		"sort":
			speed = SORTIE
			# Tout droit, assez loin pour que le dernier anneau soit sorti du terrier.
			target = hole + (center - hole).normalized() * (HOLE_R + 16.0 + SEG * segs.size() + 36.0)
			var out := true
			for sg in segs:
				if sg.distance_to(hole) < HOLE_R + 20.0:
					out = false
			if out:
				state = "rode"
				_wander = 0.0
		"rode":
			_wander -= delta
			if _wander <= 0.0 or head.distance_to(target) < 30.0:
				_wander = rng.randf_range(2.0, 4.0)
				target = center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, room_r - 80.0)
			speed = float(_cfg("vitesse_rode"))
		"chasse":
			speed = float(_cfg("vitesse_chasse"))
			if head.distance_to(target) < 24.0:
				state = "ecoute"
				timer = 1.0
				Sfx.play(SND_ECOUTE, head, 0.7)
		"ecoute":
			timer -= delta
			if timer <= 0.0:
				state = "rode"
				_wander = 0.0
		"assomme":
			timer -= delta
			if timer <= 0.0:
				if leaving:
					state = "creuse"
				else:
					state = "rode"
					target = hole
					_wander = 3.0
		"creuse":
			# Elle rampe jusqu'au terrier, et s'y enfonce anneau après anneau.
			speed = RETRAITE
			target = hole
			if head.distance_to(hole) < 14.0:
				# La tête est dans le terrier : le corps s'y engouffre, anneau après anneau.
				for i in segs.size():
					segs[i] = segs[i].move_toward(hole, RETRAITE * delta * (1.0 + 0.2 * i))
				if segs[segs.size() - 1].distance_to(hole) < 22.0:
					_finish()
					return
	if speed > 0.0:
		var to := target - head
		if to.length() > 1.0:
			dir = dir.lerp(to.normalized(), clampf(delta * 6.0, 0.0, 1.0)).normalized()
		head += dir * minf(speed * delta, to.length())
		var lim := room_r - 50.0
		if head.distance_to(center) > lim:
			head = center + (head - center).normalized() * lim
	# Le corps suit la tête.
	var lead := head
	for i in segs.size():
		var d: Vector2 = segs[i] - lead
		if d.length() > SEG:
			segs[i] = lead + d.normalized() * SEG
		lead = segs[i]
	# Morsure au contact.
	var p = main.player
	if state == "rode" or state == "chasse" or state == "ecoute":
		_bite(p)


func _bite(p) -> void:
	if _bite_cd <= 0.0 and head.distance_to(p.position) < 38.0 + p.radius:
		_bite_cd = float(_cfg("recharge_morsure"))
		p.take_hit(float(_cfg("degats")), body if body != null else self)
		main.fx.ring(head, 10.0, 70.0, 0.4, Color(Art.c("danger"), 0.8), 4.0)


# --- Le piège ---

## La larve peut être écrasée : dehors et pas déjà assommée, ni en retraite.
func _vulnerable() -> bool:
	return state == "rode" or state == "chasse" or state == "ecoute"


func _in_zone(pos: Vector2) -> bool:
	return pos.distance_to(center) < float(_cfg("rayon_piege"))


func _trap_step(delta: float) -> void:
	for s in stalactites:
		if s["fall"] >= 0.0 and s["fall"] < 1.0:
			s["fall"] = minf(1.0, s["fall"] + delta / 0.22)
			if s["fall"] >= 1.0:
				_impact(s)
				if not active:
					return
	if trap_k < 1.0 and warn < 0.0 and not _falling():
		trap_k = minf(1.0, trap_k + delta / float(_cfg("recharge_piege")))
		if trap_k >= 1.0:
			for s in stalactites:
				s["fall"] = -1.0
	if warn >= 0.0:
		warn += delta
		if warn >= float(_cfg("annonce_piege")):
			warn = -1.0
			_drop()
	elif trap_k >= 1.0 and state == "chasse" and _in_zone(head):
		warn = 0.0
		Sfx.play(SND_BRILLE, center)


func _falling() -> bool:
	for s in stalactites:
		if s["fall"] >= 0.0 and s["fall"] < 1.0:
			return true
	return false


func _drop() -> void:
	trap_k = 0.0
	for s in stalactites:
		s["fall"] = 0.0
	Sfx.play(SND_CHUTE, center)


func _impact(s: Dictionary) -> void:
	main.fx.shake(0.25)
	Nuit.add_light(s["pos"], 170.0, 0.5, 0.9)
	main.fx.ring(s["pos"], 8.0, 90.0, 0.5, Color(Art.etc("humus", "lueur"), 0.8), 4.0)
	if not _vulnerable():
		return
	var hit := head.distance_to(s["pos"]) < 70.0
	for sg in segs:
		if sg.distance_to(s["pos"]) < 60.0:
			hit = true
	if not hit:
		return
	falls += 1
	_roar_cd = 0.0
	_roar()
	state = "assomme"
	if falls >= int(_cfg("chutes")):
		leaving = true
		timer = 1.2
	else:
		timer = float(_cfg("assomme"))


## La larve a regagné son terrier : le drapeau de l'épreuve est posé, la faille de l'étage s'ouvre.
func _finish() -> void:
	finished = true
	Game.flags[Etages.flag(ETAGE, ID)] = true
	SteamBridge.note_collection()
	Sfx.play(SND_FIN, hole)
	main.fx.shake(0.5)
	for i in 3:
		main.fx.ring(hole, 12.0, 140.0 + 100.0 * i, 0.8 + 0.3 * i, Color(Art.etc("humus", "lueur"), 0.8), 5.0)
	main.screen_fx.glow(Art.etc("humus", "lueur"), 0.3, 1.4)
	main.request_autosave()
	stop()


# --- Temps, terrier, robot ---

## Temps de la musique d'étage : libres (BEAT), recalés en douceur sur Music.clock quand elle avance.
func _follow_beats(delta: float) -> void:
	beats += delta / BEAT
	var music = get_node_or_null("/root/Music")
	if music == null:
		return
	var clock := float(music.clock)
	if _clock >= 0.0 and not is_equal_approx(clock, _clock):
		var want := fposmod(clock / BEAT, 4.0)
		var d := fposmod(want - fposmod(beats, 4.0) + 2.0, 4.0) - 2.0
		beats += d * minf(1.0, delta * 4.0)
	_clock = clock


## Part visible d'un point du corps : enterré dans le terrier (0) → sorti (1).
func _emerged(pos: Vector2) -> float:
	return clampf((pos.distance_to(hole) - 8.0) / (HOLE_R + 12.0), 0.0, 1.0)


## Où se tenir pour que la larve traverse le piège pour venir : de l'autre côté du centre.
func lure_point() -> Vector2:
	var away := center - head
	if away.length() < 1.0:
		away = inward
	return center + away.normalized() * minf(190.0, room_r - 60.0)


## Entrée du robot (main.bot_input quand bot_drive) : il marche vers le point d'appât, et fait un grand
## bruit (esquive) quand la larve rôde sans l'avoir entendu ; ses pas, eux, s'entendent sur les temps forts.
func bot_input(p) -> Dictionary:
	var goal: Vector2 = main.etage_map.keep_inside(lure_point(), p.radius)
	var mv: Vector2 = goal - p.position
	var dodge: bool = state == "rode" and p.dash_cd <= 0.0 and mv.length() < 70.0
	return {"move": mv.normalized() if mv.length() > 24.0 else Vector2.ZERO, "aim": p.position + (p.position - head), "dash": dodge}


# --- Dessin ---

func _draw() -> void:
	if main == null or main.player == null:
		return
	if not active:
		if Etages.current() == ETAGE and main.etage_map != null and main.etage_map.built == ETAGE \
				and bool(Game.flags.get(Etages.flag(ETAGE, ID), false)):
			_draw_aftermath()
		return
	var sol := Art.etc("humus", "sol")
	var ink := Art.etc("humus", "trait")
	var lueur := Art.etc("humus", "lueur")
	# Le piège : une tache claire sous les stalactites, qui brille quand il est prêt, plus fort à l'annonce.
	var pr := float(_cfg("rayon_piege"))
	var w := clampf(warn / maxf(0.01, float(_cfg("annonce_piege"))), 0.0, 1.0) if warn >= 0.0 else 0.0
	var glow := (0.10 + 0.06 * sin(t * 2.0)) * trap_k + 0.40 * w
	draw_colored_polygon(Art.ellipse(center, pr * 1.2, pr * 0.8, 28), Color(lueur, glow))
	draw_arc(center, pr, 0.0, TAU, 40, Color(lueur, 0.25 * trap_k + 0.5 * w), Art.TRAIT_FIN)
	_draw_hole(hole, 1.0)
	# Champignons qui sonnent : le chapeau bat sur chaque temps (plus fort sur les temps forts).
	var env := exp(-fposmod(beats, 1.0) * 3.5) * (1.0 if int(floor(beats)) % 2 == 0 else 0.55)
	var mr := float(_cfg("rayon_masque"))
	for m in mushrooms:
		draw_arc(m, mr, 0.0, TAU, 32, Color(lueur, 0.07 + 0.10 * env), Art.TRAIT_FIN)
		draw_colored_polygon(Art.ellipse(m + Vector2(0, 8), 14.0, 5.0, 14), Art.c("ombre"))
		draw_line(m + Vector2(0, 6), m + Vector2(0, -6), sol.lightened(0.35), 4.0)
		var cap := Art.ellipse(m + Vector2(0, -8), 15.0 + 3.0 * env, 9.0 + 2.0 * env, 14)
		draw_colored_polygon(cap, Color(lueur, 0.55 + 0.4 * env))
		Art.outline(self, cap, ink, Art.TRAIT_FIN)
	# Bruits entendus : cernes d'encre claire.
	for r in rings:
		var k: float = r["age"] / 0.9
		draw_arc(r["pos"], float(r["r"]) * (0.2 + 0.8 * Anim.ease_out(k)), 0.0, TAU, 40, Color(lueur, 0.28 * (1.0 - k)), Art.TRAIT_FIN)


## Le terrier : un trou d'encre, une lèvre de terre ; rebouché (k < 1) quand la larve est partie.
func _draw_hole(at: Vector2, k: float) -> void:
	var lip := Art.etc("humus", "sol").lightened(0.1)
	var ink := Art.etc("humus", "trait")
	draw_colored_polygon(Art.ellipse(at, HOLE_R * 1.25, HOLE_R * 0.85, 24), lip)
	draw_colored_polygon(Art.ellipse(at, HOLE_R * k, HOLE_R * 0.66 * k, 24), Art.etc("humus", "terre"))
	Art.outline(self, Art.ellipse(at, HOLE_R * 1.25, HOLE_R * 0.85, 24), ink, Art.TRAIT)


## Le piège tombé : trois tas de racines, le terrier rebouché, la larve partie.
func _draw_aftermath() -> void:
	var room: Dictionary = main.etage_map.room(CHAMBRE)
	if room.is_empty():
		return
	var c: Vector2 = room["pos"]
	var rp := float(_cfg("rayon_piege"))
	var o: Vector2 = (main.etage_map.ORIGIN - c).normalized()
	_draw_hole(c + o.rotated(PI * 0.5) * (float(room["r"]) - 52.0), 0.0)
	for i in 3:
		_Body.pile(self, c + Vector2.from_angle(TAU * i / 3.0 + 0.5) * rp * 0.62)


## Corps de la larve et stalactites, dans le calque des acteurs (triés en profondeur).
class _Body extends Node2D:
	var owner_node


	static func pile(ci: CanvasItem, p: Vector2) -> void:
		var pts := PackedVector2Array([p + Vector2(-16, 8), p + Vector2(-8, -14), p + Vector2(2, -4), p + Vector2(10, -16), p + Vector2(18, 8)])
		ci.draw_colored_polygon(pts, Art.ec("racine", "sombre"))
		Art.outline(ci, pts, Art.etc("humus", "trait"), Art.TRAIT)


	func _draw() -> void:
		var o = owner_node
		if o == null or not o.active:
			return
		var ink := Art.etc("humus", "trait")
		var lueur := Art.etc("humus", "lueur")
		var flesh := Art.ec("racine", "couleur").lerp(Art.etc("humus", "sol"), 0.55)
		var dark := Art.ec("racine", "sombre")
		var w: float = clampf(o.warn / 0.7, 0.0, 1.0) if o.warn >= 0.0 else 0.0
		# Stalactites : un cône de racines suspendu au plafond (au-dessus de leur point), qui tombe.
		for s in o.stalactites:
			var p: Vector2 = s["pos"] - position
			var f: float = s["fall"]
			if f >= 1.0:
				pile(self, p)
				continue
			var y := 0.0
			if f < 0.0:
				y = -150.0
			else:
				y = lerpf(-150.0, -4.0, f * f)
			if f < 0.0 and o.trap_k < 1.0:
				y -= 110.0
			var tip := p + Vector2(sin(o.t * 60.0) * 2.5 * w, y)
			var pts := PackedVector2Array([tip + Vector2(-9, -170), tip + Vector2(9, -170), tip + Vector2(4, -20), tip + Vector2(0, 0), tip + Vector2(-4, -20)])
			draw_colored_polygon(pts, dark)
			Art.outline(self, pts, ink, Art.TRAIT)
			if f < 0.0:
				Art.shadow(self, p, 12.0)
				draw_circle(tip + Vector2(0, -2), 4.0, Color(lueur, 0.6 + 0.4 * w))
		# Le corps, de la queue vers la tête.
		var chain: Array = [o.head]
		chain.append_array(o.segs)
		for i in range(chain.size() - 1, -1, -1):
			var q: Vector2 = chain[i] - position
			var em: float = o._emerged(chain[i])
			if em <= 0.01:
				continue
			var r := (30.0 if i == 0 else 26.0 - float(i) * 1.6) * (0.55 + 0.45 * em)
			Art.shadow(self, q, r)
			var qq := q + Vector2(0, sin(o.t * 3.0 + i * 0.8) * 2.0)
			var col := flesh.lightened(0.04 * (i % 2))
			var fade := em
			if o.state == "assomme":
				col = col.lerp(Art.c("danger_eclair"), 0.12 + 0.1 * sin(o.t * 14.0))
			var shape := Art.ellipse(qq, r, r * 0.86, 18)
			draw_colored_polygon(shape, Color(col, fade))
			Art.outline(self, shape, Color(ink, fade), Art.TRAIT)
			if i > 0 and i % 2 == 0:
				draw_arc(q, r * 0.7, 0.4, PI - 0.4, 10, Color(dark, 0.6 * fade), Art.TRAIT_FIN)
		# La tête : aveugle (deux traits clos), la gueule s'ouvre quand elle écoute ou rugit.
		var open := 0.0
		if o.state == "chasse" or o.state == "ecoute":
			open = 0.5 + 0.3 * sin(o.t * 8.0)
		elif o.state == "assomme":
			open = 0.15
		var fade: float = o._emerged(o.head)
		var face: Vector2 = o.dir
		var side := face.rotated(PI * 0.5)
		draw_colored_polygon(PackedVector2Array([face * 30.0 + side * 12.0 * open, face * 12.0 + side * 18.0 * open, face * 12.0 - side * 18.0 * open, face * 30.0 - side * 12.0 * open]), Color(Art.c("ennemi_contour"), 0.85 * fade * open))
		for sgn in [-1.0, 1.0]:
			var e: Vector2 = face * 8.0 + side * 10.0 * sgn
			draw_line(e - face * 4.0, e + face * 4.0, Color(ink, fade), Art.TRAIT)
