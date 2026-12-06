## Courtilière aveugle (étage I, l'humus ; F-F « un Flétri par étage ») : née de la loi de la nuit, elle fuit
## la lumière. Dans le noir, elle file sous terre vers le héros (« sous ») : rien ne se voit, pas même des yeux
## (elle n'en a plus), les coups directs ne l'atteignent pas, elle ne blesse pas au contact. Dès qu'une lumière
## tombe sur elle (Nuit.lit), elle est débusquée (« ebloui ») : au bord de la lanterne du masque, un court
## sursaut, puis elle bondit sur le héros (« windup », « charge » : couloir marqué au sol) et reste un moment
## à découvert (« recover ») ; prise par une autre lumière (champignon qui luit, puits, éclair d'une
## compétence, Luciole flétrie), elle reste sonnée longtemps (« stun_far »). Puis elle fuit la lumière
## (« fuite ») et s'enterre dès qu'elle retrouve le noir (« creuse », « dig » secondes, à découvert). Masque
## éteint (une vraie forme qui l'étouffe), rien ne l'arrête : elle s'arrête sous le héros, marque le cercle
## où elle va jaillir (« remonte ») et jaillit (« burst_radius », « burst_damage »).
## Sous terre, elle passe dans la roche entre les salles (etage_foes.gd ne la retient pas) ; elle remonte dans les salles.
## Hors de la nuit (tests, surface), la lumière est celle du héros seul (LIGHT_NO_NIGHT px autour de lui).
extends EnemyBehavior

## Sans la loi de la nuit : la lanterne du héros éclaire jusqu'à cette distance (px).
const LIGHT_NO_NIGHT := 170.0
## Au-delà de cette part du rayon du masque (Nuit.MASK_RADIUS × son facteur), la lumière qui la débusque
## n'est pas celle du héros (la lanterne la débusque vers 0,95 de son rayon).
const FAR_LIGHT := 1.12
## Fuite : au plus ce temps au grand jour avant de s'enterrer quand même (s).
const FLEE_MAX := 2.6
## Un « Sous terre » au plus toutes les DODGE_TEXT secondes par Courtilière.
const DODGE_TEXT := 0.8


func step(e, delta: float, dir: Vector2, dist: float, slow: float) -> void:
	var data: Dictionary = e.data
	e.cd -= delta
	match e.state:
		"sous":
			if lit(e, dist):
				flushed(e, dist)
				if e.main.get("etage_map") != null and e.main.in_etage():
					e.position = e.main.etage_map.keep_inside(e.position, e.radius)
				return
			# Sous terre, la terre vivante ne la gêne pas ; elle s'arrête sous le héros.
			var step_len := float(data["burrow_speed"]) * delta
			if dist > step_len:
				e.position += dir * step_len
			else:
				e.position = e.main.player.position
			if dist < 10.0:
				e.state = "remonte"
				e.state_t = float(data["rise"])
		"remonte":
			e.state_t -= delta
			if e.state_t <= 0.0:
				burst(e)
		"ebloui":
			e.state_t -= delta
			if e.state_t <= 0.0:
				if dist < float(data["range"]) and e.cd <= 0.0:
					e.state = "windup"
					e.state_t = float(data["windup"])
					e.attack_dir = dir
				else:
					_flee(e)
		"windup":
			e.state_t -= delta
			if e.state_t <= 0.0:
				e.state = "charge"
				e.travelled = 0.0
		"charge":
			var step_len: float = float(data["charge_speed"]) * delta
			var before: Vector2 = e.position
			e.position += e.attack_dir * step_len
			e.travelled += step_len
			if e.travelled >= float(data["charge_dist"]) or before == e.position:
				e.state = "recover"
				e.state_t = float(data["recover"])
				e.cd = float(data["cooldown"]) * e.cd_mult
		"recover":
			e.state_t -= delta
			if e.state_t <= 0.0:
				_flee(e)
		"fuite":
			e.state_t -= delta
			if not lit(e, dist) or e.state_t <= 0.0:
				e.state = "creuse"
				e.state_t = float(data["dig"])
				return
			var away := -dir if dir != Vector2.ZERO else Vector2.RIGHT
			e.position += away * float(data["flee_speed"]) * slow * delta
		"creuse":
			e.state_t -= delta
			if e.state_t <= 0.0:
				e.state = "sous"
		_:
			# À la naissance : enterrée dans le noir, en fuite si elle naît dans la lumière.
			if lit(e, dist):
				_flee(e)
			else:
				e.state = "sous"


## La lumière tombe-t-elle sur elle ? (Nuit.lit sous la loi de la nuit, sinon la lanterne du héros.)
static func lit(e, dist: float) -> bool:
	if Nuit.active():
		return Nuit.lit(e.position)
	return dist < LIGHT_NO_NIGHT


## Débusquée sous terre : elle sort, sonnée longtemps si la lumière n'est pas celle du héros.
static func flushed(e, dist: float) -> void:
	var data: Dictionary = e.data
	var far := dist > Nuit.MASK_RADIUS * maxf(Nuit.mask_factor(), 0.05) * FAR_LIGHT
	e.state = "ebloui"
	e.state_t = float(data["stun_far"] if far else data["stun_near"])
	if e.main.get("fx") != null:
		e.main.fx.ring(e.position, e.radius, e.radius * 3.0, 0.3, Color(Art.etc("humus", "lueur"), 0.7), 2.0)


static func _flee(e) -> void:
	e.state = "fuite"
	e.state_t = FLEE_MAX


## Masque éteint : elle jaillit sous le héros ; celui resté dans le cercle est blessé.
static func burst(e) -> void:
	var data: Dictionary = e.data
	e.state = "recover"
	e.state_t = float(data["recover"])
	e.cd = float(data["cooldown"]) * e.cd_mult
	e.strike_t = 0.0
	e.travelled = 0.0
	var p = e.main.player
	var r := float(data["burst_radius"])
	if p.position.distance_to(e.position) < r + p.radius * 0.5:
		p.take_hit(float(data["burst_damage"]) * e.damage_scale, e)
	if e.main.get("fx") != null:
		e.main.fx.ring(e.position, e.radius, r, 0.3, Color(Art.etc("humus", "lueur"), 0.8), 3.0)


static func under(e) -> bool:
	return e.state == "sous" or e.state == "remonte" or e.state == ""


## Sous terre, hors d'atteinte des coups directs.
func dodge(e) -> bool:
	if not under(e):
		return false
	var now: float = e.t
	if now - float(e.get_meta("esquive", -10.0)) > DODGE_TEXT and e.main.get("fx") != null:
		e.set_meta("esquive", now)
		e.main.fx.text(e.position + Vector2(0, -e.radius * 2.4), Loc.t("Sous terre"), Art.etc("humus", "lueur"), 14, 0.6)
	return true


func harmless(e) -> bool:
	return under(e)


func hidden(e) -> bool:
	return under(e)


func draw_attack(e, k: float, hit: float) -> void:
	if e.state == "remonte":
		var u := clampf(1.0 - e.state_t / maxf(0.01, float(e.data["rise"])), 0.0, 1.0)
		Art.telegraph(e.gc, {"type": "cercle", "centre": Vector2.ZERO, "rayon": float(e.data["burst_radius"])}, u, -1.0, e.t)
		return
	if hit >= 0.0 and e.state == "recover" and e.travelled <= 0.0:
		Art.telegraph(e.gc, {"type": "cercle", "centre": Vector2.ZERO, "rayon": float(e.data["burst_radius"])}, 1.0, hit, e.t)
		return
	var ln := float(e.data["charge_dist"])
	if e.state == "windup":
		Art.telegraph(e.gc, {"type": "ligne", "de": Vector2.ZERO, "a": e.attack_dir * ln, "largeur": e.radius * 2.0}, k, -1.0, e.t)
	elif e.state == "charge":
		var from: Vector2 = -e.attack_dir * e.travelled
		Art.telegraph(e.gc, {"type": "ligne", "de": from, "a": from + e.attack_dir * ln, "largeur": e.radius * 2.0}, 1.0, e.travelled / ln, e.t)


## Sous terre : un sillon (« under ») ; elle creuse ou remonte (« digging » de 0, dehors, à 1, dessous) ;
## sonnée par la lumière : état « ebloui » (pattes repliées devant la tête).
func pose(e, o: Dictionary) -> void:
	match e.state:
		"sous", "":
			o["under"] = 1.0
			o["live"] = true
		"creuse":
			o["digging"] = clampf(1.0 - e.state_t / maxf(0.01, float(e.data["dig"])), 0.0, 1.0)
			o["live"] = true
		"remonte":
			o["digging"] = clampf(e.state_t / maxf(0.01, float(e.data["rise"])), 0.0, 1.0)
			o["live"] = true
