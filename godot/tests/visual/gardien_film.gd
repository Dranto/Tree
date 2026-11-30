## Film du gardien de lisière (jalon Vitrine, lot G) : la clairière fermée, son ouverture, l'éveil de la
## Jeune Ronce, le combat (le robot des boss joue), la batterie qui entre, puis sa mort et la clairière
## qui refleurit. Images PNG numérotées (une sur deux), pour une planche ou une vidéo. Outil, rien n'est
## comparé.
##   tools/godot.sh --xvfb --audio-driver Dummy --fixed-fps 60 --resolution 1920x1080 \
##     res://tests/visual/gardien_film.tscn -- --out=/tmp/gardien
extends Node

const MainScene = preload("res://scenes/main.tscn")
const BossArena = preload("res://scripts/boss_arena.gd")

var main
var out_dir := "res://tests/visual/out/gardien_film"
var shot := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	main = MainScene.instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	add_child(main)
	main.tree_ui.play_intro = false
	await _frames(3)
	main.autotest = false
	main.autosave_enabled = false
	main.spawn_timer = 1e9
	var arena = main.guardians.get("ronce")
	var p = main.player
	var gate: Vector2 = (arena.entrance() - arena.center).normalized()
	# Fermée : le héros (niveau 1) arrive du côté de la lisière.
	p.position = arena.center + gate * (arena.max_radius + 120.0)
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	await _frames(90)
	await _record("fermee", 40, Vector2.ZERO)
	# Le héros a le niveau : la brèche s'ouvre.
	BossArena.autotest_build(7, "ronce")
	await _record("ouverture", 100, Vector2.ZERO)
	# Il entre : la Jeune Ronce s'éveille, puis le robot des boss se bat.
	await _record("eveil", 260, -gate)
	var boss = arena.boss
	await _record("combat", 900, null)
	if is_instance_valid(boss) and not boss.dead:
		boss.take_damage(boss.hp + 1.0, false)
	await _record("mort", 260, null)
	print("FILM gardien : %d images" % shot)
	get_tree().quit(0)


## « walk » : direction de marche, ou null pour le robot des boss.
func _record(tag: String, n: int, walk) -> void:
	var p = main.player
	var arena = main.guardians.get("ronce")
	print("FILM %s à l'image %d" % [tag, shot])
	for f in n:
		p.invuln = maxf(p.invuln, 0.2)
		p.hp = maxf(p.hp, Game.stats["max_hp"] * 0.6)
		if walk != null:
			p.position += walk * 2.0
		elif arena.in_combat():
			var cmd: Dictionary = arena.bot_input(p)
			p.position += cmd["move"] * 3.2
		await _frames(1)
		if f % 2 == 0:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.save_png(ProjectSettings.globalize_path("%s/%04d.png" % [out_dir, shot]))
			shot += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
