## Ombre du Harfang (détail vivant des hauts plateaux) : tant que le Harfang de cendre n'est pas vaincu, son ombre immense glisse de temps en temps sur le plateau, dans le sens du vent, en passant près du héros.
##
## Posée par decor_plateau.gd (enfant de flora, sous les personnages), réglée par « decor › ombre » de
## regions/vent.json : « every » [min, max] s entre deux passages, « speed » px/s, « span » envergure.
## Aucune récompense, aucun son : on lève les yeux, rien de plus.
extends Node2D

const Regions = preload("res://scripts/regions.gd")
const Wind = preload("res://scripts/wind.gd")
const O = preload("res://scripts/world_art/outils.gd")

## Contour d'une aile (la droite ; la gauche en miroir) : x en travers, y vers l'avant, en envergures.
const WING := [Vector2(0.04, 0.06), Vector2(0.12, 0.10), Vector2(0.22, 0.115), Vector2(0.32, 0.11), Vector2(0.40, 0.09), Vector2(0.46, 0.06), Vector2(0.50, 0.03), Vector2(0.47, 0.02), Vector2(0.505, -0.01), Vector2(0.465, -0.01), Vector2(0.495, -0.05), Vector2(0.45, -0.04), Vector2(0.47, -0.085), Vector2(0.42, -0.065), Vector2(0.38, -0.09), Vector2(0.33, -0.075), Vector2(0.28, -0.095), Vector2(0.22, -0.08), Vector2(0.16, -0.095), Vector2(0.10, -0.075), Vector2(0.04, -0.06)]

var main
var region := "vent"
var cfg: Dictionary = {}
var rng := RandomNumberGenerator.new()
## Temps avant le prochain passage, et passage en cours (-1 : aucun).
var wait := 12.0
var pass_t := -1.0
var pass_len := 4.0
var from := Vector2.ZERO
var dir := Vector2.LEFT
var t := 0.0
var _drawn := false


func _ready() -> void:
	rng.seed = hash(region + "_ombre")
	wait = _next()


func _next() -> float:
	var e: Array = cfg.get("every", [35.0, 70.0])
	return rng.randf_range(float(e[0]), float(e[1]))


## Vrai quand l'ombre peut passer : héros dans la région, Harfang pas encore vaincu, pas de combat de boss.
func allowed() -> bool:
	if main == null or main.get("player") == null:
		return false
	if Game.flags.get(Regions.boss_flag(region), false):
		return false
	if main.has_method("in_boss_fight") and main.in_boss_fight():
		return false
	return Regions.weight(main.player.position, region) > 0.8


## Lance un passage : l'ombre part au vent du héros et passe à côté de lui (tests : appelé directement).
func start() -> void:
	var w = Wind.active
	dir = w.base_dir if w != null and is_instance_valid(w) else Vector2.from_angle(Regions.angle_of(region) + 1.75)
	var speed := float(cfg.get("speed", 420.0))
	var reach := 900.0
	var side := dir.orthogonal() * rng.randf_range(-160.0, 160.0)
	from = main.player.position - dir * reach + side
	pass_len = 2.0 * reach / speed
	pass_t = 0.0


func _physics_process(delta: float) -> void:
	t += delta
	if pass_t >= 0.0:
		pass_t += delta
		if pass_t > pass_len:
			pass_t = -1.0
			wait = _next()
		return
	if not allowed():
		return
	wait -= delta
	if wait <= 0.0:
		start()


func _process(_delta: float) -> void:
	# Redessinée pendant un passage, et une fois après pour s'effacer.
	if pass_t >= 0.0 or _drawn:
		queue_redraw()


func position_now() -> Vector2:
	return from + dir * float(cfg.get("speed", 420.0)) * maxf(pass_t, 0.0)


func _draw() -> void:
	_drawn = pass_t >= 0.0
	if not _drawn:
		return
	var span := float(cfg.get("span", 230.0))
	var c := position_now()
	var k := pass_t / pass_len
	var a := 0.24 * clampf(minf(k, 1.0 - k) * 6.0, 0.0, 1.0)
	if Settings.reduce_effects:
		a *= 0.6
	var col := Color(0.03, 0.03, 0.06, a)
	var fwd := dir
	var side := fwd.orthogonal()
	# Battement lent : les ailes se replient un peu.
	var flap := 0.9 + 0.1 * sin(t * 2.2)
	# Ailes larges aux rémiges écartées, corps, tête ronde, queue en éventail (repère : x en travers,
	# y vers l'avant, en envergures).
	for sx: float in [-1.0, 1.0]:
		var wing := PackedVector2Array()
		for q in WING:
			wing.append(c + side * sx * q.x * span * flap + fwd * q.y * span * 1.3)
		O.poly(self, wing, col)
	O.poly(self, O.blob(c - fwd * span * 0.02, span * 0.14, span * 0.06, 1.0, 0.06, 18, fwd.angle()), col)
	O.poly(self, O.blob(c + fwd * span * 0.15, span * 0.065, span * 0.065, 2.0, 0.04, 14), col)
	var tail := PackedVector2Array()
	for q in [Vector2(-0.04, -0.1), Vector2(-0.08, -0.24), Vector2(-0.025, -0.26), Vector2(0.025, -0.26), Vector2(0.08, -0.24), Vector2(0.04, -0.1)]:
		tail.append(c + side * q.x * span + fwd * q.y * span)
	O.poly(self, tail, col)
