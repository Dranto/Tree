## Trouvaille « La plume portée » (hauts plateaux de Vent) : une plume au sommet d'un cairn s'envole quand le héros la touche et se laisse porter de pose en pose par les rafales (wind.gd) le long d'un trajet fixe ; la suivre jusqu'au bout ouvre une cache sous une dalle, la perdre de vue la ramène au cairn.
##
## Entrée de regions/vent.json › curiosites : {"sorte": "plume", "trajet": [[x, y], …]} : les poses
## successives de la plume, en px depuis le cairn ; la dernière est la cache.
## Une rafale (Wind.active, en état « rafale ») emporte la plume vers la pose suivante si le héros est
## à moins de FOLLOW px ; au calme, elle se pose dans l'herbe et attend. Le réglage « Rafales » des
## options ne change rien à l'énigme : seule la poussée du héros en dépend.
extends Curiosite

const Wind = preload("res://scripts/wind.gd")
const Plateau = preload("res://scripts/decor_plateau.gd")
const O = preload("res://scripts/world_art/outils.gd")

## Distance où le héros touche la plume posée sur le cairn.
const TOUCH := 50.0
## Hauteur du sommet du cairn, où la plume est fichée (px).
const CAIRN_H := 34.0
## Rayon du cairn (obstacle).
const CAIRN_R := 15.0
## Vitesse de la plume pendant une rafale, au calme (elle finit sa course en planant) et au retour (px/s).
const GUST_SPEED := 150.0
const DRIFT_SPEED := 34.0
const BACK_SPEED := 330.0
## Une rafale n'emporte la plume plus loin que si le héros la suit à moins de FOLLOW px. Au-delà de
## LOST px pendant LOST_TIME s, elle est perdue de vue et rentre au cairn.
const FOLLOW := 380.0
const LOST := 660.0
const LOST_TIME := 3.0
## Hauteur de vol et hauteur posée dans l'herbe (px au-dessus de son ombre).
const FLY_H := 38.0
const REST_H := 5.0
## Force de rafale (0 à 1) à partir de laquelle la plume repart.
const LIFT := 0.3

## « pose » (sur le cairn), « vol » (portée vers la pose « leg »), « retour » (au cairn), « posee » (résolue).
var state := "pose"
var leg := 0
## Poses du trajet (local) : 0 = le cairn, la dernière = la cache.
var points: Array[Vector2] = []
## Point au sol sous la plume (local) et sa hauteur.
var feather := Vector2.ZERO
var height := CAIRN_H
var lost_t := 0.0
## Ouverture de la cache (0 → 1) et dérive de la plume (battement).
var open := 0.0
var spin := 0.0
var _etat := ""
## Le cairn (calque trié des acteurs : le héros passe devant ou derrière) et la plume (au-dessus).
var body: Node2D
var wing: Node2D


class Body extends Node2D:
	var owner_curio

	func _draw() -> void:
		owner_curio.draw_cairn(self)


class Wing extends Node2D:
	var owner_curio

	func _draw() -> void:
		owner_curio.draw_feather(self)


func setup() -> void:
	points = [Vector2.ZERO]
	for p in data.get("trajet", []):
		if p is Array and p.size() >= 2:
			points.append(Vector2(float(p[0]), float(p[1])))
	if points.size() < 2:
		points.append(Vector2(-120, -40))
	var layer: Node = main.get("actors_layer") if main != null else null
	body = Body.new()
	body.owner_curio = self
	wing = Wing.new()
	wing.owner_curio = self
	wing.z_index = 6
	if layer != null:
		body.position = position
		layer.add_child(body)
		tree_exiting.connect(func(): if is_instance_valid(body): body.queue_free())
	else:
		add_child(body)
	add_child(wing)


## Le cairn arrête le héros (pas un obstacle du décor : flora.bushes reste celui du décor cuit).
func _physics_process(delta: float) -> void:
	super(delta)
	if main == null or main.get("player") == null:
		return
	var p = main.player
	var d: Vector2 = p.position - position
	var m: float = CAIRN_R + p.radius
	if d.length_squared() < m * m:
		p.position = position + (d.normalized() if d.length() > 0.01 else Vector2.DOWN) * m


func restore() -> void:
	state = "posee"
	leg = points.size() - 1
	feather = points[leg]
	height = 0.0
	open = 1.0
	Redessin.une_fois(self)


func cache() -> Vector2:
	return points[points.size() - 1]


## Force de la rafale qui porte la plume (0 à 1), sans le réglage des options. Sans vent (tests,
## outils), une rafale de 2,5 s toutes les 8 s.
func gust() -> float:
	var w = Wind.active
	if w != null and is_instance_valid(w):
		return float(w.strength)
	return 1.0 if fmod(t, 8.0) > 5.5 else 0.0


func _quiver() -> float:
	var w = Wind.active
	return float(w.warn_ratio()) if w != null and is_instance_valid(w) else 0.0


func tick(delta: float, dist: float) -> void:
	var hero: Vector2 = main.player.position
	match state:
		"pose":
			height = CAIRN_H
			if dist < TOUCH:
				state = "vol"
				leg = 1
				lost_t = 0.0
				Sfx.play("vent_rafale", position)
		"vol":
			var g := gust()
			var target: Vector2 = points[leg]
			var speed := lerpf(DRIFT_SPEED, GUST_SPEED, clampf(g, 0.0, 1.0))
			feather = feather.move_toward(target, speed * delta)
			var arrived := feather.distance_to(target) < 0.5
			height = move_toward(height, REST_H if arrived and g < LIFT else FLY_H, 40.0 * delta)
			spin += delta * (1.0 + 3.0 * g)
			if arrived:
				if leg == points.size() - 1:
					_land()
					return
				if g >= LIFT and hero.distance_to(to_global(feather)) < FOLLOW:
					leg += 1
					Sfx.play("vent_lame", to_global(feather))
			# Perdue de vue : elle rentre au cairn.
			if hero.distance_to(to_global(feather)) > LOST:
				lost_t += delta
				if lost_t > LOST_TIME:
					state = "retour"
			else:
				lost_t = 0.0
		"retour":
			feather = feather.move_toward(Vector2.ZERO, BACK_SPEED * delta)
			height = move_toward(height, CAIRN_H, 60.0 * delta)
			spin += delta * 2.0
			if feather.length() < 0.5:
				feather = Vector2.ZERO
				state = "pose"
				leg = 0


## La plume se pose sur la dalle : la cache s'ouvre, la greffe en sort.
func _land() -> void:
	state = "posee"
	height = 0.0
	solve(to_global(cache()))


func _process(delta: float) -> void:
	if state == "posee" and open < 1.0:
		open = minf(1.0, open + delta / 1.2)
	if main == null or main.get("player") == null:
		return
	var hero: Vector2 = main.player.position
	var near := hero.distance_to(position) < 1500.0 or hero.distance_to(to_global(feather)) < 1500.0
	if near:
		Redessin.une_fois(self)
		Redessin.une_fois(wing)
		var e := _etat_at(position)
		if e != _etat:
			_etat = e
			Redessin.une_fois(body)


func _etat_at(p: Vector2) -> String:
	if main != null and main.get("flora") != null and main.flora.get("ground") != null:
		return "ravive" if main.flora.ground.life_at(p) > main.flora.ALIVE else "fletri"
	return "fletri"


# --- Dessin ---

## Au sol : la dalle de la cache (une plume gravée), son ouverture, et l'ombre de la plume en vol.
func _draw() -> void:
	var etat := _etat if _etat != "" else "fletri"
	var st: Dictionary = Plateau.P.pal(etat, "pierre")
	var c := cache()
	# Le creux sous la dalle.
	var hole := O.blob(c, 22.0, 10.0, 3.0, 0.1, 18)
	O.poly(self, hole, Color(0.04, 0.03, 0.05, 0.55 * open))
	if open > 0.0:
		O.poly(self, O.blob(c + Vector2(0, 2), 15.0, 6.0, 5.0, 0.1, 14), Color(Art.c("or"), 0.35 * open))
	# La dalle glisse sous le vent en s'ouvrant.
	var slide := Vector2(-30.0, -10.0) * Anim.ease_out(open)
	var slab := O.blob(c + slide, 26.0, 12.0, 7.0, 0.12, 20, -0.1)
	O.cast_shadow(self, c + slide + Vector2(0, 4), 46.0, 6.0, 0.28)
	O.part(self, slab, st, 1.2, 1.0, 0.5)
	# Plume gravée sur la dalle : le seul indice.
	var d := Vector2.from_angle(-0.5)
	var b := c + slide - d * 11.0
	O.brush(self, O.curve(b, b + d * 11.0 + d.orthogonal() * 2.0, b + d * 22.0, 6), 1.0, Color(st["ombre"].darkened(0.3), 0.85))
	for i in 4:
		var q := b + d * (6.0 + 4.0 * i)
		O.brush(self, PackedVector2Array([q, q + d.rotated(-2.3) * (5.0 - i)]), 0.8, Color(st["ombre"].darkened(0.3), 0.7))
		O.brush(self, PackedVector2Array([q, q + d.rotated(2.3) * (5.0 - i)]), 0.8, Color(st["ombre"].darkened(0.3), 0.7))
	# Ombre de la plume portée.
	if state == "vol" or state == "retour":
		var a := 0.22 * clampf(1.0 - height / 90.0, 0.3, 1.0)
		O.poly(self, O.blob(feather + Vector2(3, 2), 9.0, 3.0, spin, 0.1, 10, sin(spin) * 0.4), Color(0.04, 0.03, 0.05, a))


## Le cairn (calque trié) : pierres plates empilées, lichen.
func draw_cairn(ci: CanvasItem) -> void:
	var etat := _etat if _etat != "" else "fletri"
	var st: Dictionary = Plateau.P.pal(etat, "pierre")
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	O.cast_shadow(ci, Vector2.ZERO, 30.0, CAIRN_H, 0.36)
	var y := 0.0
	for i in 6:
		var u := i / 6.0
		var rx := (16.0 - 9.0 * u) * r.randf_range(0.9, 1.1)
		var ry := (4.4 - 1.4 * u) * r.randf_range(0.9, 1.1)
		var c := Vector2(r.randf_range(-1.5, 1.5), -y - ry)
		O.part(ci, O.blob(c, rx, ry, float(i) * 2.3, 0.14, 16, r.randf_range(-0.12, 0.12)), st, 1.2, 1.0, 0.5)
		if i % 2 == 1:
			O.poly(ci, O.blob(c + Vector2(-rx * 0.3, -ry * 0.3), rx * 0.25, ry * 0.4, c.x, 0.3, 8), Color(Plateau.P.pal(etat, "lichen"), 0.75))
		y += ry * 1.5
	var herbe: Dictionary = Plateau.P.pal(etat, "herbe")
	for i in 2:
		O.tuft(ci, Vector2((i * 2 - 1) * 14.0, 2.0), 9.0, herbe["clair"], herbe["ombre"], i + 3, etat != "ravive")


## La plume : fichée au sommet du cairn, battant en vol, posée à plat sur la dalle à la fin.
func draw_feather(ci: CanvasItem) -> void:
	var etat := "ravive"
	var p := feather + Vector2(0, -height)
	var q := _quiver() if state == "pose" else 0.0
	var a: float
	match state:
		"pose":
			a = -PI * 0.5 + 0.35 + sin(t * 30.0) * 0.12 * q + sin(t * 1.3) * 0.05
		"posee":
			a = -0.5
		_:
			a = -PI * 0.5 + sin(spin * 2.1) * 0.9 + 0.4
	var l := 26.0
	# Un halo pâle autour d'elle : l'œil la retrouve sur l'herbe.
	ci.draw_circle(p, 16.0, Color(Art.ec("vent", "clair"), 0.16))
	var base := p - Vector2.from_angle(a) * (2.0 if state == "pose" else l * 0.5)
	Plateau.P.feather(ci, base, a, l, etat, sin(spin * 1.7) * 0.2)
	# Un fil d'or quand elle attend une rafale en vol : où regarder.
	if state == "vol" and height < FLY_H * 0.5:
		ci.draw_arc(p, 12.0 + 2.0 * sin(t * 3.0), 0.0, TAU, 16, Color(Art.c("or"), 0.25), Art.TRAIT_FIN, true)
