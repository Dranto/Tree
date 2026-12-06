## Film du moment de la mort du héros (hero_fall.gd) : le héros tombe parmi des Flétris, au départ, avec un
## build de Spore, puis Spore et Ronce mêlées (couleurs de la voie). Chaque image est enregistrée (temps fixé)
## dans --out=<dossier>/<séquence>/ ; tools/mort-film.sh assemble les GIF.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 \
##   -s res://tests/mort_film.gd -- --out=/chemin/absolu
extends SceneTree

const SkillTree = preload("res://scripts/skill_tree.gd")
const TreePlanner = preload("res://scripts/tree_planner.gd")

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


## Apprend des nœuds de la branche « branch », chacun avec le plus court chemin qui y mène (tree_planner.gd),
## jusqu'à en avoir « count » de plus.
func _learn(branch: String, count: int) -> void:
	var bi := -1
	for i in SkillTree.BRANCHES.size():
		if str(SkillTree.BRANCHES[i].get("id", "")) == branch:
			bi = i
	var planner = TreePlanner.new(game)
	for k in count:
		var best: Array = []
		for id in game.tree.nodes.size():
			if int(game.tree.nodes[id].get("branch", -1)) != bi or game.allocated.has(id):
				continue
			var path: Array = planner.path_to(id)
			if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
				best = path
		if best.is_empty():
			return
		game.points += best.size()
		planner.learn_path(best)


## Une chute : le héros en « at », quelques Flétris autour, puis le coup mortel.
func _fall(name: String, at: Vector2) -> void:
	var p = main.player
	# Le héros ne tire pas : l'image ne montre que la chute (ses nuages et rayons couvriraient tout).
	p.set_physics_process(false)
	p.position = at
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	for i in 4:
		main.spawn_enemy_at(at + Vector2.from_angle(0.6 + i * 1.5) * 150.0, i % 2)
	await _frames(90, false)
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
	_learn("spore", 18)
	await _frames(20, false)
	print("mort_film : voie ", main.player.look.get("voie", {}))
	await _fall("spore", Vector2(-700, 900))
	# Ronce par-dessus : une voie mêlée, les morceaux prennent les deux couleurs.
	_learn("ronce", 18)
	await _frames(20, false)
	print("mort_film : voie ", main.player.look.get("voie", {}))
	await _fall("hybride", Vector2(-1100, 300))
	print("mort_film : fini")
	main.queue_free()
	await process_frame
	quit(0)
