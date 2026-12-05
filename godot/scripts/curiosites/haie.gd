## Trouvaille « La haie forcée » (Ronce) : une clairière close d'une haie de buissons d'épines, une souche au milieu ; seule la charge d'un Chargeur qui la percute la brise, et un Chargeur rôde près.
##
## Entrée (regions/ronce.json › curiosites) : « haie » (rayon de la haie, 115), « rodeur » (distance de
## la clairière où le Chargeur apparaît, 420), « souche » (distance du héros à la souche pour la
## trouver, 46). La brèche est gardée dans le drapeau « curio_<id>_breche » (angle) : une partie
## rechargée retrouve la haie ouverte, même si la souche n'a pas encore été trouvée.
extends Curiosite

const Flora = preload("res://scripts/flora.gd")

## Écart entre deux buissons de la haie (px, le long du cercle) : assez serré pour ne rien laisser passer.
const PAS := 30.0
## Demi-ouverture de la brèche (radians) : trois buissons arrachés par la charge.
const BRECHE := 0.38
## Le Chargeur rôdeur ne revient qu'après ce délai (s) s'il a été tué.
const RETOUR := 20.0

var bushes: Array = []
## Buissons arrachés : {pos, seed}, dessinés en tiges brisées.
var broken: Array = []
var breach := NAN
var prowler = null
var prowl_wait := 0.0
## Dernier état connu des Chargeurs proches (instance -> état).
var _last_state := {}
var _last_draw := -1


func ring() -> float:
	return float(data.get("haie", 115.0))


func setup() -> void:
	var f = _flora()
	if f == null:
		return
	var r := ring()
	var n := maxi(8, int(ceil(TAU * r / PAS)))
	for i in n:
		var a := TAU * i / n
		var b = Flora.DecorBush.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([id, i])
		b.position = position + Vector2.from_angle(a) * r * rng.randf_range(0.93, 1.07)
		b.size = rng.randf_range(0.95, 1.3)
		b.radius = 21.0 + 6.0 * (b.size - 1.0) / 0.25
		b.tree_seed = rng.randi()
		b.alive = f.ground.life_at(b.position) > Flora.ALIVE if f.ground != null else false
		b.set_meta("angle", a)
		# Obstacle d'une trouvaille, pas du décor semé (tests/decor_test.gd le met à part).
		b.set_meta("curiosite", id)
		f.add_decor(b)
		f.add_obstacle(b)
		bushes.append(b)
	var saved = Game.flags.get(flag() + "_breche")
	if saved != null:
		open_breach(float(saved), true)


func _exit_tree() -> void:
	var f = _flora()
	for b in bushes:
		if is_instance_valid(b):
			if f != null:
				f.remove_obstacle(b)
				f.remove_tree(b)
			else:
				b.queue_free()
	bushes.clear()
	if is_instance_valid(prowler) and not prowler.dead:
		prowler.queue_free()


func _flora():
	if main == null or main.get("flora") == null:
		return null
	return main.flora


func is_open() -> bool:
	return not is_nan(breach)


func tick(delta: float, dist: float) -> void:
	# La lueur de la souche palpite : redessinée dix fois par seconde quand le héros est près.
	var tick10 := int(t * 10.0)
	if dist < 760.0 and tick10 != _last_draw:
		_last_draw = tick10
		Redessin.une_fois(self)
	# Les drapeaux font foi : une partie chargée après la création de la haie (Continuer, reprise)
	# la retrouve ouverte là où la charge l'avait brisée, sans qu'un Chargeur en ouvre une autre.
	if not is_open() and Game.flags.get(flag() + "_breche") != null:
		open_breach(float(Game.flags[flag() + "_breche"]), true)
	if is_open():
		# Haie brisée : la souche se trouve en y entrant.
		if dist < float(data.get("souche", 46.0)):
			solve(position)
		return
	_prowl(delta, dist)
	_watch_charges()


## Un Chargeur rôde près de la clairière tant que le héros est dans les parages.
func _prowl(delta: float, dist: float) -> void:
	if is_instance_valid(prowler) and not prowler.dead:
		return
	prowler = null
	prowl_wait -= delta
	# Pas pendant un combat de boss (ni quand plus rien ne doit naître), et seulement tout près.
	if prowl_wait > 0.0 or dist > 650.0 or dist < ring() + 20.0 or main.get("spawn_paused") == true or not main.has_method("spawn_enemy_kind"):
		return
	# À côté de la clairière, jamais dans le dos de la haie : le héros doit l'attirer pour qu'elle serve.
	var side: float = (main.player.position - position).angle() + PI * 0.5
	var at: Vector2 = position + Vector2.from_angle(side) * float(data.get("rodeur", 420.0))
	if main.get("flora") != null:
		at = main.flora.push_out(at, 24.0)
	var pwr: float = main.threat(at) if main.has_method("threat") else 1.0
	prowler = main.spawn_enemy_kind("chargeur", at, pwr)
	prowl_wait = RETOUR


## Une charge de Chargeur qui finit contre la haie l'ouvre.
func _watch_charges() -> void:
	var seen := {}
	for e in main.enemies:
		if not is_instance_valid(e) or e.dead or e.behavior != "charger":
			continue
		if e.position.distance_squared_to(position) > pow(ring() + 120.0, 2):
			continue
		var key: int = e.get_instance_id()
		seen[key] = true
		var last: String = _last_state.get(key, "")
		_last_state[key] = e.state
		if e.state != "charge" and last != "charge":
			continue
		for b in bushes:
			if is_instance_valid(b) and e.position.distance_to(b.position) <= b.radius + e.radius + 6.0:
				open_breach(float(b.get_meta("angle")), false, e)
				return
	for k in _last_state.keys():
		if not seen.has(k):
			_last_state.erase(k)


## Ouvre la brèche à cet angle (depuis le centre) ; « quiet » : partie rechargée, sans bruit ni éclat.
func open_breach(angle: float, quiet: bool, charger = null) -> void:
	if is_open():
		return
	breach = angle
	Game.flags[flag() + "_breche"] = angle
	var f = _flora()
	var keep: Array = []
	for b in bushes:
		if not is_instance_valid(b):
			continue
		if absf(angle_difference(float(b.get_meta("angle")), angle)) <= BRECHE:
			broken.append({"pos": b.position - position, "seed": b.tree_seed, "size": b.size})
			if f != null:
				f.remove_obstacle(b)
				f.remove_tree(b)
			else:
				b.queue_free()
		else:
			keep.append(b)
	bushes = keep
	Redessin.une_fois(self)
	if quiet or main == null:
		return
	var at: Vector2 = position + Vector2.from_angle(angle) * ring()
	# La charge s'écrase dans les épines : le Chargeur reste sonné un peu plus longtemps.
	if charger != null and is_instance_valid(charger):
		charger.state_t += 0.8
	if main.get("fx") != null:
		main.fx.ring(at, 12.0, 120.0, 0.6, Art.ec("epine"), 4.0)
	if main.get("world_fx") != null:
		main.world_fx.disturb(at, 90.0, Vector2.from_angle(angle + PI), 1.6)
		main.world_fx.react("heavy", at, 1.4)
	Sfx.play("impact", at)


func on_solved() -> void:
	Redessin.une_fois(self)


func restore() -> void:
	# Résolue : la brèche notée (partie chargée après la création de la haie), sinon (vieille partie)
	# du côté de la graine.
	if not is_open():
		var saved = Game.flags.get(flag() + "_breche")
		open_breach(float(saved) if saved != null else (-position).angle(), true)
	Redessin.une_fois(self)


# --- Dessin : la souche au milieu, les buissons arrachés de la brèche ---

func _draw() -> void:
	var ink := Art.c("contour")
	var wood := Art.c("decor").lerp(Art.ec("racine", "sombre"), 0.5)
	# Souche coupée : ombre, flanc, plateau aux cernes.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
	draw_circle(Vector2(0, 14), 30.0, Color(ink, 0.35))
	draw_set_transform(Vector2.ZERO)
	var side := PackedVector2Array([Vector2(-22, -6), Vector2(22, -6), Vector2(25, 10), Vector2(-25, 10)])
	draw_colored_polygon(side, wood.darkened(0.3))
	for i in 5:
		var x := -20.0 + i * 10.0
		draw_line(Vector2(x, -4), Vector2(x * 1.12, 10), Color(ink, 0.5), 1.4)
	draw_line(Vector2(-25, 10), Vector2(-36, 15), wood.darkened(0.4), 4.0)
	draw_line(Vector2(24, 10), Vector2(35, 14), wood.darkened(0.4), 4.0)
	draw_set_transform(Vector2(0, -6), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 22.0, wood.lightened(0.15))
	draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 28, ink, 2.0)
	for k in [15.0, 9.0, 4.0]:
		draw_arc(Vector2.ZERO, k, 0.0, TAU, 20, Color(ink, 0.45), 1.2)
	draw_set_transform(Vector2.ZERO)
	if done:
		# Trouvée : la souche s'est fendue, une pousse verte en sort.
		draw_line(Vector2(-2, -14), Vector2(4, 4), ink, 2.0)
		var leaf := Art.ec("seve")
		draw_line(Vector2(0, -8), Vector2(2, -30), leaf.darkened(0.2), 2.4)
		draw_colored_polygon(PackedVector2Array([Vector2(2, -26), Vector2(14, -34), Vector2(4, -22)]), leaf)
		draw_colored_polygon(PackedVector2Array([Vector2(1, -20), Vector2(-11, -26), Vector2(-1, -16)]), leaf.darkened(0.1))
	else:
		# Une lueur d'or au cœur de la souche, qui palpite doucement : quelque chose y dort.
		var k := 0.5 + 0.5 * sin(t * 2.2)
		draw_set_transform(Vector2(0, -6), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 6.0 + 2.0 * k, Color(Art.c("or"), 0.35 + 0.35 * k))
		draw_set_transform(Vector2.ZERO)
	_draw_broken(ink)


func _draw_broken(ink: Color) -> void:
	var stem := Art.c("decor").lerp(Art.ec("racine", "sombre"), 0.45)
	var thorn := Art.ec("epine", "sombre")
	for b in broken:
		var r := RandomNumberGenerator.new()
		r.seed = int(b["seed"])
		var p: Vector2 = b["pos"]
		var s: float = b["size"]
		draw_set_transform(p + Vector2(0, 6), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 18.0 * s, Color(ink, 0.25))
		draw_set_transform(Vector2.ZERO)
		# Tiges arrachées, couchées dans le sens de la charge (vers le centre), bouts cassés.
		var inward := (-p).normalized()
		for i in 6:
			var a := inward.angle() + r.randf_range(-1.1, 1.1)
			var l := r.randf_range(14.0, 30.0) * s
			var from := p + Vector2(r.randf_range(-8, 8), r.randf_range(-4, 4))
			var mid := from + Vector2.from_angle(a) * l * 0.55 + Vector2(0, -r.randf_range(2, 7))
			var to := from + Vector2.from_angle(a + r.randf_range(-0.6, 0.6)) * l
			draw_polyline(PackedVector2Array([from, mid, to]), ink, 3.6)
			draw_polyline(PackedVector2Array([from, mid, to]), stem, 2.0)
			var d := (to - mid).normalized()
			draw_colored_polygon(PackedVector2Array([mid + d.orthogonal() * 1.6, mid + d.orthogonal() * 5.0 + d * 2.0, mid - d.orthogonal() * 0.4]), thorn)
		# Chicots restés plantés.
		for i in 2:
			var q := p + Vector2(r.randf_range(-10, 10), r.randf_range(-3, 3))
			draw_line(q, q + Vector2(r.randf_range(-3, 3), -r.randf_range(8, 14)), ink, 3.0)
