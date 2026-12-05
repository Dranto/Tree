## Film de la vie de la nappe (finitions D3) : le héros posé dans une chambre de l'étage III, à marée haute,
## une suite d'images pour un GIF (patineurs, bulles, gouttes des suintements, poussière dans les rais,
## papillons de nuit, rais qui respirent, poissons). Le héros ne bouge pas : seule la vie bouge.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/paysages/nappe_vie.gd -- --etage=3 --out=DOSSIER [--chambre=seve] [--images=60]
extends SceneTree

var main
var out := "user://nappe_vie"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	var room := "seve"
	var count := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--chambre="):
			room = a.substr(10)
		elif a.begins_with("--images="):
			count = int(a.substr(9))
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(3)
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.spawn_paused = true
	main.player.set_physics_process(false)
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	var em = main.etage_map
	for a in em.arenas:
		a.keep_asleep = true
	var law = em.law
	if law == null:
		push_error("nappe_vie : pas de marée")
		quit(1)
		return
	law.fixed = 0.9
	var rm: Dictionary = em.room(room)
	var p: Vector2 = rm["pos"] + Vector2(-float(rm["r"]) * 0.3, float(rm["r"]) * 0.25)
	main.player.position = p
	main.player.reset_physics_interpolation()
	await physics_frame
	main.camera.reset_smoothing()
	await _frames(240)
	for i in count:
		await _frames(3)
		root.get_texture().get_image().save_png("%s/vie_%03d.png" % [out, i])
	print("VIE ", count, " images dans ", out)
	quit(0)
