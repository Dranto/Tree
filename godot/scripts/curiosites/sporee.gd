## Trouvaille du marais « La sporée fuyante » : une boule de spores dorée fuit d'un roseau à l'autre quand on l'approche ; la suivre sans la frapper la mène à son terrier, frappée elle éclate et revient au départ.
##
## Entrée (regions/spore.json › curiosites) : {"sorte": "sporee", "chemin": [[dx, dy], …] (les roseaux,
## depuis la trouvaille ; le dernier point est le terrier), "fuite" (px : elle part quand le héros entre
## dans ce rayon)}. Frappée : un tir du héros parti vers elle à portée (et pas vers un ennemi plus proche),
## ou une ruée qui la traverse.
## Perdue de vue longtemps (héros à plus de LOST px pendant LOST_TIME s), elle rentre au premier roseau.
extends Curiosite

const Decor = preload("res://scripts/world_art/decor.gd")
const DecorCompose = preload("res://scripts/world_bake/decor_compose.gd")
const O = preload("res://scripts/world_art/outils.gd")

## Vitesse de la boule entre deux roseaux (px/s) et hauteur de son vol.
const SPEED := 170.0
const HOVER := 30.0
## Rayon de la boule ; une ruée à moins de HIT_DASH px la crève, un tir dans l'angle HIT_ANGLE aussi.
const BALL_R := 11.0
const HIT_DASH := 38.0
const HIT_ANGLE := 0.16
const HIT_RANGE := 220.0
## Perdue de vue : retour au départ.
const LOST := 950.0
const LOST_TIME := 14.0
## Éclatée : temps avant qu'elle ne renaisse au premier roseau.
const BURST_TIME := 1.6

## Points du chemin (locaux) : roseaux, puis le terrier en dernier.
var path: Array = []
## Roseau où elle se tient (ou d'où elle part), avancée vers le suivant (0 → 1).
var at_reed := 0
var travel := -1.0
## « pose », « vol », « eclate », « terrier ».
var state := "pose"
var timer := 0.0
var lost := 0.0
var ball := Vector2.ZERO
var bursts := 0
## Dernier « since_shot » du héros (-1 : pas encore lu) : il retombe quand un tir part.
var _since_shot := -1.0
var etat := "fletri"
var _etat_timer := 0.0
var _fond: Node2D
var _boule: Node2D


func setup() -> void:
	path = [Vector2.ZERO]
	for p in data.get("chemin", [[200, -60], [420, 40], [640, -20]]):
		if p is Array and p.size() >= 2:
			path.append(Vector2(float(p[0]), float(p[1])))
	_fond = Fond.new()
	_fond.sporee = self
	_fond.show_behind_parent = true
	add_child(_fond)
	_boule = Boule.new()
	_boule.sporee = self
	_boule.z_index = 1
	add_child(_boule)
	ball = path[0]
	_update_etat()


func _ready() -> void:
	super._ready()
	# Roseaux et terrier hors des buissons (le chemin doit se suivre à pied).
	if main != null and main.get("flora") != null:
		for i in range(1, path.size()):
			path[i] = main.flora.push_out(position + path[i], 60.0) - position
		ball = terrier() if done else path[0]
		Redessin.une_fois(_fond)


func terrier() -> Vector2:
	return path[path.size() - 1]


func tick(delta: float, _dist: float) -> void:
	_update_etat_slow(delta)
	timer -= delta
	var hero: Vector2 = main.player.position - position
	var d := hero.distance_to(ball)
	match state:
		"pose":
			if d < float(data.get("fuite", 190.0)):
				_flee()
			lost = lost + delta if d > LOST else 0.0
			if lost > LOST_TIME and at_reed > 0:
				_reset()
		"vol":
			var a: Vector2 = path[at_reed]
			var b: Vector2 = path[at_reed + 1]
			travel += delta * SPEED / maxf(a.distance_to(b), 1.0)
			ball = a.lerp(b, minf(travel, 1.0))
			_trail(delta)
			if travel >= 1.0:
				at_reed += 1
				travel = -1.0
				if at_reed >= path.size() - 1:
					state = "terrier"
					timer = 0.8
					Sfx.play("spore_piege", position + ball)
				else:
					state = "pose"
		"terrier":
			if timer <= 0.0:
				solve(position + terrier())
		"eclate":
			if timer <= 0.0:
				_reset()
				_pop()
	if state in ["pose", "vol"] and _struck(hero, d):
		_burst()
	_since_shot = float(main.player.get("since_shot")) if main.player.get("since_shot") != null else 10.0
	_redraw()


## Frappée : un tir qui vient de partir vers elle (à portée), ou une ruée qui la traverse.
func _struck(hero: Vector2, d: float) -> bool:
	var p = main.player
	if float(p.get("dash_time")) > 0.0 and d < HIT_DASH:
		return true
	var since = p.get("since_shot")
	if since == null or float(since) >= _since_shot or d > HIT_RANGE or d < 1.0:
		return false
	var dir: Vector2 = p.get("shot_dir")
	if absf(dir.angle_to(ball - hero)) >= maxf(HIT_ANGLE, atan2(BALL_R * 2.0, d)):
		return false
	# Le tir s'arrête sur sa cible : une boule derrière l'ennemi visé n'est pas touchée.
	var tg = p.get("target")
	if tg != null and is_instance_valid(tg) and (tg.position - main.player.position).length() < d:
		return false
	return true


func _flee() -> void:
	if at_reed >= path.size() - 1:
		return
	state = "vol"
	travel = 0.0
	Sfx.play("ramasse", position + ball, 1.5)


func _burst() -> void:
	state = "eclate"
	timer = BURST_TIME
	bursts += 1
	var at := position + ball + Vector2(0, -HOVER)
	Sfx.play("spore_eclat", at)
	if main.get("fx") != null:
		main.fx.ring(at, 6.0, 60.0, 0.5, Art.c("butin"), 3.0)
	_spores(at, 10, 60.0)


## Retour au premier roseau.
func _reset() -> void:
	state = "pose"
	at_reed = 0
	travel = -1.0
	lost = 0.0
	ball = path[0]


func _pop() -> void:
	_spores(position + ball + Vector2(0, -HOVER), 4, 20.0)


func _trail(delta: float) -> void:
	if randf() < delta * 14.0:
		_spores(position + ball + Vector2(0, -HOVER), 1, 6.0)


func _spores(at: Vector2, n: int, spread: float) -> void:
	if main == null or main.get("world_fx") == null or main.world_fx.get("life") == null:
		return
	var life = main.world_fx.life
	for k in n:
		var v: Vector2 = Vector2.from_angle(life.rng.randf() * TAU) * life.rng.randf_range(0.3, 1.0) * spread
		life.add_bit("spore", at, HOVER, v, life.rng.randf_range(-6.0, 12.0), Color(Art.c("butin").lightened(0.2), 0.85), 0.7, 1.8, 0.6)


func _redraw() -> void:
	if _boule != null:
		Redessin.une_fois(_boule)


func _update_etat_slow(delta: float) -> void:
	_etat_timer -= delta
	if _etat_timer <= 0.0:
		_etat_timer = 1.0
		_update_etat()


func _update_etat() -> void:
	var e := "fletri"
	if done or (main != null and main.get("ground") != null and main.ground.life_at(position) > 0.45):
		e = "ravive"
	if e != etat:
		etat = e
		if _fond != null:
			Redessin.une_fois(_fond)


func on_solved() -> void:
	state = "terrier"
	ball = terrier()
	_spores(position + terrier(), 8, 40.0)
	_update_etat()
	_redraw()


func restore() -> void:
	state = "terrier"
	ball = terrier()
	_update_etat()
	_redraw()


# --- Dessin ---

## La boule dorée (au-dessus du décor) : chevelue de spores, qui respire ; dans le terrier une fois rentrée.
func draw_ball(ci: CanvasItem) -> void:
	if state == "eclate":
		return
	var breathe := Anim.breathe(t, 0.08)
	var gold := Art.c("butin")
	if state == "terrier":
		# Une lueur dorée au fond du terrier.
		var b := 0.5 + 0.5 * sin(t * TAU / Anim.DUREE["respiration"])
		ci.draw_circle(terrier() + Vector2(0, -6), 14.0, Color(gold, 0.15 + 0.1 * b))
		ci.draw_circle(terrier() + Vector2(0, -6), 5.0, Color(gold.lightened(0.3), 0.6 + 0.2 * b))
		return
	var bob := sin(t * 3.1) * 4.0
	var lift := HOVER + bob + (sin(clampf(travel, 0.0, 1.0) * PI) * 24.0 if state == "vol" else 0.0)
	var c := ball + Vector2(0, -lift)
	ci.draw_colored_polygon(Art.ellipse(ball + Vector2(0, 2), 10.0, 4.0, 14), Color(Art.c("contour"), 0.2))
	ci.draw_circle(c, BALL_R * 2.4 * breathe, Color(gold, 0.22))
	ci.draw_circle(c, BALL_R * breathe, gold.darkened(0.1))
	ci.draw_circle(c + Vector2(-2.5, -2.5), BALL_R * 0.55, gold.lightened(0.35))
	Art.outline(ci, Art.ellipse(c, BALL_R * breathe, BALL_R * breathe, 16), Color(Art.c("contour"), 0.6), Art.TRAIT_FIN)
	for i in 8:
		var a := TAU * i / 8.0 + t * 0.6
		var p := c + Vector2.from_angle(a) * BALL_R * (1.3 + 0.25 * sin(t * 4.0 + i))
		ci.draw_circle(p, 1.3, Color(gold.lightened(0.45), 0.8))


## La boule, au-dessus du décor (elle vole devant les roseaux et les chapeaux).
class Boule extends Node2D:
	var sporee

	func _draw() -> void:
		sporee.draw_ball(self)


## Roseaux du chemin et terrier : dessinés une fois, repris quand l'état de la terre change.
class Fond extends Node2D:
	var sporee

	func _draw() -> void:
		var m := DecorCompose.Etat.new()
		m.region = "spore"
		m.etat = sporee.etat
		var path: Array = sporee.path
		for i in path.size() - 1:
			var p: Vector2 = path[i]
			# Le roseau de la boule : quelques massettes dorées.
			Decor.draw(self, {"kind": "roseaux", "at": p + Vector2(10, 6), "size": 0.7, "seed": 5300 + i * 13, "flip": i % 2 == 0}, m)
			draw_circle(p + Vector2(-4, 2), 3.0, Color(Art.c("butin"), 0.35))
		_burrow(path[path.size() - 1], sporee.etat)

	## Terrier : une butte de tourbe percée d'un trou sombre, liseré de spores dorées.
	func _burrow(p: Vector2, e: String) -> void:
		var earth: Color = Art.mc("spore", e, "sol_clair")
		O.cast_shadow(self, p, 70.0, 20.0, 0.25)
		var mound := O.blob(p + Vector2(0, -8), 38.0, 18.0, p.x, 0.15, 24)
		O.poly(self, mound, earth)
		Art.outline(self, mound, Color(Art.c("contour"), 0.6), Art.TRAIT_FIN)
		var hole := O.Ink.oval(p + Vector2(0, -6), 16.0, 9.0, 18)
		O.poly(self, hole, Art.c("contour").lightened(0.04))
		for i in 6:
			var a := PI + PI * i / 5.0
			draw_circle(p + Vector2(cos(a) * 22.0, -8.0 + sin(a) * 12.0), 1.6, Color(Art.c("butin"), 0.6))
		O.tuft(self, p + Vector2(-34, 2), 14.0, Art.mc("spore", e, "touffe"), Art.mc("spore", e, "touffe_2"), int(p.x))
		O.tuft(self, p + Vector2(30, 4), 12.0, Art.mc("spore", e, "touffe"), Art.mc("spore", e, "touffe_2"), int(p.y))
