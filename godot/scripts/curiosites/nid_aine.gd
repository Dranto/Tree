## Trouvaille « Le nid aîné » (Ronce) : un Nid de ronces géant endormi loin des chemins, ses racines étalées autour ; marcher dessus le réveille, il lâche trois vagues de Rejetons, puis s'ouvre en églantier ; mourir le rendort.
##
## Entrée (regions/ronce.json › curiosites) : « racines » (rayon des racines qui le réveillent, 170),
## « vagues » (Rejetons par vague, [4, 6, 8]), « hauteur » (taille du dessin, 150).
## Rien n'est sauvé en cours de combat : une partie rechargée le retrouve endormi.
extends Curiosite

const NidArt = preload("res://scripts/creature_art/ronce/nid.gd")
const Gueri = preload("res://scripts/creature_art/ronce/vie/gueri.gd")

## Écart entre deux Rejetons d'une même vague (s), et repos entre deux vagues (s).
const PONTE := 0.4
const REPOS := 1.8
## Le héros qui s'éloigne au-delà le laisse se rendormir (px).
const OUBLI := 1500.0

## « dort », « vague » (il pond), « attend » (entre deux vagues), « ouvert ».
var state := "dort"
var wave := 0
var to_lay := 0
var timer := 0.0
var young: Array = []
## Morts du héros au réveil : une mort de plus le rendort.
var deaths_at := 0
## Annonce de ponte (0 → 1), pour le dessin.
var k := 0.0
var _roots: Array = []
## Le nid lui-même, dans le calque trié du décor (il passe devant ou derrière le héros et les rochers) ;
## les racines restent au sol, dessinées par la trouvaille.
var body: Node2D = null
var _last_draw := -1


class Body extends Node2D:
	var nid

	func _draw() -> void:
		nid.draw_body(self)


func waves() -> Array:
	return data.get("vagues", [4, 6, 8])


func roots_radius() -> float:
	return float(data.get("racines", 170.0))


func setup() -> void:
	if main != null and main.get("flora") != null and main.flora.trees_parent != null:
		# Place nette autour du nid : le décor composé qui le cacherait s'en va.
		for d in main.flora.decor_near(position, 110.0):
			if not main.flora.bushes.has(d) and not main.flora.landmarks.has(d):
				main.flora.remove_tree(d)
		body = Body.new()
		body.nid = self
		body.position = position
		main.flora.trees_parent.add_child(body)
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	# Racines : de grosses tiges qui ondulent vers l'extérieur, en éventail tout autour.
	var n := 9
	for i in n:
		var a := TAU * i / n + r.randf_range(-0.2, 0.2)
		var pts := PackedVector2Array()
		var l := roots_radius() * r.randf_range(0.85, 1.05)
		var wob := r.randf_range(-0.35, 0.35)
		for j in 7:
			var f := j / 6.0
			var dir := Vector2.from_angle(a + wob * sin(f * PI * 1.4))
			pts.append(Vector2(dir.x, dir.y * 0.62) * (26.0 + (l - 26.0) * f))
		_roots.append({"pts": pts, "w": r.randf_range(4.0, 6.5)})


func _exit_tree() -> void:
	if is_instance_valid(body):
		body.queue_free()


func _redraw() -> void:
	queue_redraw()
	if is_instance_valid(body):
		body.queue_redraw()


func tick(delta: float, dist: float) -> void:
	# Endormi, il respire lentement : redessiné dix fois par seconde ; éveillé, à chaque pas.
	var tick10 := int(t * 10.0)
	if dist < 900.0 and (state != "dort" or tick10 != _last_draw):
		_last_draw = tick10
		_redraw()
	young = young.filter(func(y): return is_instance_valid(y) and not y.dead)
	match state:
		"dort":
			k = 0.0
			# Marcher sur ses racines le réveille (pas de loin, pas en le frappant).
			if dist < roots_radius() and dist > 30.0:
				_wake()
		"vague", "attend":
			if _lost(dist):
				sleep()
				return
			if state == "vague":
				timer -= delta
				k = clampf(1.0 - timer / PONTE, 0.0, 1.0)
				if timer <= 0.0:
					_lay()
					to_lay -= 1
					timer = PONTE
					if to_lay <= 0:
						state = "attend"
						k = 0.0
			elif young.is_empty():
				timer -= delta
				if timer <= 0.0:
					wave += 1
					if wave >= waves().size():
						_open()
					else:
						_start_wave()
			else:
				timer = REPOS


func _wake() -> void:
	state = "vague"
	wave = 0
	deaths_at = int(main.get("deaths")) if main.get("deaths") != null else 0
	if main.get("fx") != null:
		main.fx.ring(position, 30.0, roots_radius() + 30.0, 0.7, Art.bc("braise"), 4.0)
	if main.get("world_fx") != null:
		main.world_fx.react("heavy", position, 1.2)
	Sfx.play("annonce", position)
	_start_wave()


func _start_wave() -> void:
	state = "vague"
	to_lay = int(waves()[wave])
	timer = PONTE


func _lay() -> void:
	if not main.has_method("spawn_enemy_kind"):
		return
	var a := randf() * TAU
	var at: Vector2 = position + Vector2(cos(a), sin(a) * 0.6) * 46.0
	var pwr: float = main.threat(at) if main.has_method("threat") else 1.0
	var e = main.spawn_enemy_kind("rejeton", at, pwr)
	if e != null:
		young.append(e)


## Le héros est tombé (ou parti) : la poche se referme.
func _lost(dist: float) -> bool:
	if main.get("deaths") != null and int(main.deaths) > deaths_at:
		return true
	return dist > OUBLI


## Il se rendort : vagues remises à zéro, ses petits encore en vie s'en vont.
func sleep() -> void:
	state = "dort"
	wave = 0
	to_lay = 0
	k = 0.0
	for y in young:
		if is_instance_valid(y) and not y.dead:
			y.queue_free()
	young.clear()
	_redraw()


func _open() -> void:
	state = "ouvert"
	k = 0.0
	solve(position + Vector2(0, 30))


func on_solved() -> void:
	state = "ouvert"
	_redraw()


func restore() -> void:
	state = "ouvert"
	_redraw()


func _draw() -> void:
	var ink := Art.c("contour")
	var awake := state == "vague" or state == "attend"
	var wood := Art.c("decor").lerp(Art.ec("racine", "sombre"), 0.5)
	if state == "ouvert":
		wood = wood.lerp(Art.c("decor_vivant"), 0.35)
	var glow := 0.0 if not awake else 0.45 + 0.35 * sin(t * 6.0)
	for r in _roots:
		var pts: PackedVector2Array = r["pts"]
		draw_polyline(pts, ink, r["w"] + 2.4)
		draw_polyline(pts, wood, r["w"])
		if glow > 0.0:
			draw_polyline(pts, Color(Art.bc("braise"), glow * 0.55), maxf(1.0, r["w"] * 0.3))
		# Quelques épines le long de chaque racine.
		for j in [2, 4]:
			var p: Vector2 = pts[j]
			var d: Vector2 = (pts[j + 1] - pts[j]).normalized()
			var nrm := d.orthogonal()
			draw_colored_polygon(PackedVector2Array([p + d * 3.0, p + nrm * 8.0, p - d * 3.0]), Art.ec("epine", "sombre"))
	if body == null:
		draw_body(self)


func draw_body(ci: CanvasItem) -> void:
	var awake := state == "vague" or state == "attend"
	var h := float(data.get("hauteur", 150.0))
	if state == "ouvert":
		Gueri.draw(ci, Vector2.ZERO, h * 0.95, {"sp": "nid", "t": t})
	else:
		NidArt.draw(ci, Vector2.ZERO, h, {"t": t if awake else t * 0.35, "k": k, "state": "windup" if state == "vague" else ""})
