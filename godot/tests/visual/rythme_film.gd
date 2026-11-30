## Film d'un combat de boss pour voir le rythme à l'image (jalon Vitrine V1, tools/rythme-film.sh) :
## le vrai jeu, le héros invulnérable mené par le robot de l'arène (il esquive comme un joueur). Il
## marche vers l'enceinte ouverte (l'approche du morceau quand le boss en a un), entre, puis des coups
## forcés font passer les phases (PHASE_TIME secondes chacune) jusqu'à la mort du boss.
## « -- --region=<région> » (ronce, spore, vent, seve, aube, racine) ou « -- --region=finale ».
## Les moments sont imprimés (« FILM ») : l'outil coupe la vidéo au début du combat. Rien n'est
## comparé. Lancer avec --write-movie (image et son calés ; le son est retiré ensuite : Steam lit les
## vidéos en muet).
extends Node

const MainScene = preload("res://scenes/main.tscn")

## Départ de la marche (px au-delà du mur) ; durée de chaque phase (s) avant le coup qui la termine.
const START_OUT := 1500.0
const PHASE_TIME := 12.0
const END_AFTER := 5.0

var main
var arena
var region := "ronce"
var t := 0.0
var step := 0
var _mark := 0.0
var _waited := false
var _last_phase := 3


## Marche vers l'arène, puis le robot de l'arène (la finale mène elle-même jusqu'au creux).
class FilmBot:
	var arena
	var finale := false

	func input(_m, p) -> Dictionary:
		if arena.in_combat() or finale:
			return arena.bot_input(p)
		var to: Vector2 = arena.center - p.position
		return {"move": to.normalized() * 0.55, "aim": p.position + to.normalized() * 50.0, "dash": false}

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
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--region="):
			region = a.substr(9)
	var bot := FilmBot.new()
	if region == "finale":
		arena = main.finale
		arena.autotest_begin()
		bot.finale = true
	else:
		arena = main.arenas[region]
		for h in main.region_hearts[region]:
			Game.flags[h.flag] = true
		Game.level = 8
		var out: Vector2 = (arena.entrance() - arena.center).normalized()
		var far := START_OUT if _has_track() else 260.0
		main.player.position = arena.center + out * (arena.max_radius + far)
		main.player.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.glyphs.hide()
	bot.arena = arena
	main.zone_bot = bot
	var cyc = get_node_or_null("/root/Cycles")
	if cyc != null and cyc.exalted():
		_last_phase = 4
	step = 1


func _has_track() -> bool:
	return load("res://scripts/boss_track.gd").has_track(region)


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
	var ready: bool = alive and not b.music_waiting() and float(b.get("intro") if b.get("intro") != null else 0.0) <= 0.0
	if alive and not ready:
		_waited = true
	if alive and step == 4:
		var lo: float = float(b.phase_limits[b.phase - 1]) if b.phase - 1 < b.phase_limits.size() else 0.0
		b.hp = maxf(b.hp, b.max_hp * (lo + 0.01))
	match step:
		1:
			if arena.in_combat():
				_log("entrée dans l'arène")
				step = 3
			elif t > 90.0:
				_log("ÉCHEC : pas de combat")
				get_tree().quit(1)
		3:
			if ready:
				_log("debut_combat")
				_mark = t
				step = 4
		4:
			if alive and t - _mark >= PHASE_TIME and not (b.has_method("airborne") and b.airborne()):
				if b.phase >= _last_phase:
					b.take_damage(b.hp + 1.0, false)
					_log("coup fatal")
					_mark = t
					step = 6
				else:
					var lim: float = float(b.phase_limits[b.phase - 1])
					b.take_damage(maxf(0.0, b.hp - b.max_hp * (lim - 0.02)), false)
					_log("coup : la vie passe sous %d %%" % int(lim * 100.0))
					_waited = false
					_mark = t
					step = 5
		5:
			# Sans morceau (Racine), pas d'attente de drop : la reprise suit la transformation.
			if ready and (_waited or t - _mark > 3.0):
				_log("reprise en phase %d" % b.phase)
				_mark = t
				step = 4
		6:
			if t - _mark >= END_AFTER:
				_log("fin du film")
				get_tree().quit(0)
	if t > 400.0:
		_log("ÉCHEC : trop long")
		get_tree().quit(1)
