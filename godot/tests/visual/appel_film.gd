## Film du départ (objectif à l'arrivée, tools/appel-film.sh) : le vrai jeu, au réveil près du
## sanctuaire de la Graine (les pierres des gardiens, le fil de la Ronce, l'appel de la Mère-Ronce au
## loin), puis le tour des six stèles des gardiens : devant chacune, quelques mesures du morceau de son
## boss, le portrait en mesure. Le héros est invulnérable, rien ne naît. Rien n'est comparé. Lancer avec
## --write-movie (image et son calés : c'est le son qui compte ici).
extends Node

const MainScene = preload("res://scenes/main.tscn")

## Secondes à regarder les pierres avant de partir, devant chaque stèle, à la fin.
const LOOK := 5.0
const STAY := 6.0
const END_AFTER := 3.0
## Allure de la marche (part de la vitesse).
const WALK := 0.7

var main
var t := 0.0
var step := 0
var _mark := 0.0
var _stops: Array = []
var _k := 0


class FilmBot:
	var target := Vector2.ZERO
	var walk := false

	func input(_m, p) -> Dictionary:
		var to: Vector2 = target - p.position
		if not walk or to.length() < 8.0:
			return {"move": Vector2.ZERO, "aim": p.position + Vector2.UP * 50.0, "dash": false}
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
	main.player.position = Vector2(0, 60)
	main.player.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.glyphs.hide()
	# Devant chaque stèle (un peu en dessous : on voit le portrait), dans l'ordre des branches.
	for st in main.steles:
		_stops.append([st.region, st.position + Vector2(0, 34)])
	var bot := FilmBot.new()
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
	var bot = main.zone_bot
	p.invuln = maxf(p.invuln, 1.0)
	p.hp = Game.stats["max_hp"]
	if int((t - delta) * 0.5) != int(t * 0.5):
		var h = Music.get("hand")
		_log("morceau : %s %s%s, volume %.2f" % [str(h.boss_id) if h != null else "?", str(h.state) if h != null else "?",
			" (aperçu)" if h != null and h.preview else "", float(h.approach_gain) if h != null else 0.0])
	match step:
		1:
			if t >= LOOK:
				_next()
		2:
			if p.position.distance_to(bot.target) < 10.0:
				_log("devant la stèle : " + str(_stops[_k][0]))
				_mark = t
				step = 3
		3:
			if t - _mark >= STAY:
				_k += 1
				_next()
		4:
			if p.position.distance_to(bot.target) < 10.0 and t - _mark >= END_AFTER:
				_log("fin du film")
				get_tree().quit(0)
	if t > 200.0:
		_log("ÉCHEC : trop long")
		get_tree().quit(1)


func _next() -> void:
	var bot = main.zone_bot
	bot.walk = true
	if _k >= _stops.size():
		bot.target = Vector2(0, 60)
		_mark = t
		_log("retour à la graine")
		step = 4
		return
	bot.target = _stops[_k][1]
	_log("vers la stèle : " + str(_stops[_k][0]))
	step = 2
