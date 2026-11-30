## Film du départ (objectif à l'arrivée, tools/appel-film.sh) : le vrai jeu, au réveil près du
## sanctuaire de la Graine (les pierres des gardiens, le fil de la Ronce), puis la marche vers la
## clairière de la Jeune Ronce pendant que son appel monte, l'entrée et le début du combat. Le héros
## est invulnérable ; en combat, le robot de l'arène le mène. Rien n'est comparé. Lancer avec
## --write-movie (image et son calés : c'est le son qui compte ici).
extends Node

const MainScene = preload("res://scenes/main.tscn")

## Secondes à regarder les pierres avant de partir, de combat avant le coup final, après la victoire.
const LOOK := 6.0
const FIGHT := 14.0
const END_AFTER := 4.0
## Allure de la marche (part de la vitesse) : lente, pour entendre l'appel monter.
const WALK := 0.45

var main
var arena
var t := 0.0
var step := 0
var _mark := 0.0


class FilmBot:
	var arena
	var walk := false

	func input(_m, p) -> Dictionary:
		if arena.in_combat():
			return arena.bot_input(p)
		if not walk:
			return {"move": Vector2.ZERO, "aim": p.position + Vector2.UP * 50.0, "dash": false}
		var to: Vector2 = arena.center - p.position
		return {"move": to.normalized() * WALK, "aim": p.position + to.normalized() * 50.0, "dash": false}

	func step(_m, _delta: float) -> void:
		pass


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = MainScene.instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	add_child(main)
	main.tree_ui.play_intro = false
	await get_tree().process_frame
	await get_tree().process_frame
	main.spawn_timer = 1.0e9
	Game.level = 5
	arena = main.guardians["ronce"]
	# Au bord du cercle de la Graine, du côté de la Ronce.
	var dir: Vector2 = arena.center.normalized()
	main.player.position = dir * 150.0 + dir.orthogonal() * 40.0
	main.player.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.glyphs.hide()
	var bot := FilmBot.new()
	bot.arena = arena
	main.zone_bot = bot
	step = 1
	_log("réveil à la graine")


func _log(what: String) -> void:
	print("FILM vidéo %6.2f s  %s" % [Engine.get_process_frames() / 30.0, what])


func _physics_process(delta: float) -> void:
	if step == 0:
		return
	t += delta
	var p = main.player
	p.invuln = maxf(p.invuln, 1.0)
	p.hp = Game.stats["max_hp"]
	var b = arena.boss
	var alive: bool = b != null and is_instance_valid(b) and not b.dead
	if step <= 2 and int((t - delta) * 0.5) != int(t * 0.5):
		var h = Music.get("hand")
		_log("appel : %s, volume %.2f, à %d px du mur" % [str(h.state) if h != null else "?", float(h.approach_gain) if h != null else 0.0,
			int(p.position.distance_to(arena.center) - arena.max_radius)])
	match step:
		1:
			if t >= LOOK:
				main.zone_bot.walk = true
				_log("départ vers la clairière")
				step = 2
		2:
			if arena.in_combat():
				_log("entrée dans la clairière")
				_mark = t
				step = 3
			elif t > 120.0:
				_log("ÉCHEC : pas de combat")
				get_tree().quit(1)
		3:
			if alive and t - _mark >= FIGHT:
				b.take_damage(b.hp + 1.0, false)
				_log("coup final")
				_mark = t
				step = 4
		4:
			if t - _mark >= END_AFTER:
				_log("fin du film")
				get_tree().quit(0)
	if t > 200.0:
		_log("ÉCHEC : trop long")
		get_tree().quit(1)
