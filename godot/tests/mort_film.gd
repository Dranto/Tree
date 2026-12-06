## Film du moment de la mort du héros (hero_fall.gd) : le héros tombe parmi des Flétris, au départ, avec un
## build de Spore, puis Spore et Ronce mêlées (couleurs de la voie). Chaque image est enregistrée (temps fixé)
## dans --out=<dossier>/<séquence>/ ; tools/mort-film.sh assemble les GIF.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 \
##   -s res://tests/mort_film.gd -- --out=/chemin/absolu
extends SceneTree

const BuildBot = preload("res://scripts/build_bot.gd")

var main
var game
var out := ""
var seq := ""
var n := 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(k: int, record := true) -> void:
	for i in k:
		await process_frame
		if record and seq != "":
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.save_png("%s/%s/%03d.png" % [out, seq, n])
			n += 1


func _begin(name: String) -> void:
	seq = name
	n = 0
	DirAccess.make_dir_recursive_absolute("%s/%s" % [out, seq])


## Le build appris jusqu'au niveau 20 (data/builds.json), comme le robot d'équilibrage.
func _learn(build: String) -> void:
	var b: Dictionary = BuildBot.load_all()[build]
	var bot = BuildBot.new()
	bot.name = build
	bot.branch = str(b.get("branch", "ronce"))
	bot.choices = b.get("choices", {})
	bot.targets = b.get("opening", []) + b.get("targets", [])
	bot.start_level = 20
	bot.spend(game)


## Une chute : le héros en « at », quelques Flétris autour, puis le coup mortel.
func _fall(name: String, at: Vector2) -> void:
	var p = main.player
	p.position = at
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	for i in 4:
		main.spawn_enemy_at(at + Vector2.from_angle(0.6 + i * 1.5) * 150.0, i % 2)
	await _frames(40, false)
	_begin(name)
	await _frames(15)
	p.invuln = 0.0
	p.take_hit(1.0e6, null)
	await _frames(int((HeroFall.duration() + 1.0) * 60.0))
	seq = ""
	await _frames(int(HeroFall.mask_stay() * 60.0), false)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	if out == "":
		printerr("--out=<dossier> manquant")
		quit(2)
		return
	game = root.get_node("Game")
	var settings = root.get_node("Settings")
	settings.reduce_effects = false
	settings.damage_numbers = "aucun"
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(2, false)
	main.autotest = false
	main.autosave_enabled = false
	main.spawn_timer = 1.0e9
	main.hud.glyphs.hide()

	await _fall("depart", Vector2(-900, 500))
	_learn("contagion")
	await _frames(20, false)
	await _fall("spore", Vector2(-700, 900))
	# Ronce par-dessus : une voie mêlée, les morceaux prennent les deux couleurs.
	_learn("epines")
	await _frames(20, false)
	await _fall("hybride", Vector2(-1100, 300))
	print("mort_film : fini")
	main.queue_free()
	await process_frame
	quit(0)
