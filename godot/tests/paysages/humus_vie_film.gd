## Film de la vie de l'humus (finitions D1) : le héros posé dans une chambre, une image tous les quelques pas de jeu, pour un GIF des fils qui se balancent, des gouttes, des bestioles et des lueurs.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/paysages/humus_vie_film.gd -- --etage=1 --out=DOSSIER [--chambre=ronce] [--nuit=0] [--images=60] [--pas=4] [--zoom=1.6]
extends SceneTree

var main
var out := "user://humus_vie"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	var room := "ronce"
	var night := true
	var count := 60
	var step := 4
	var zoom := 1.6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--chambre="):
			room = a.substr(10)
		elif a == "--nuit=0":
			night = false
		elif a.begins_with("--images="):
			count = int(a.substr(9))
		elif a.begins_with("--pas="):
			step = int(a.substr(6))
		elif a.begins_with("--zoom="):
			zoom = float(a.substr(7))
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
	main.player.set_physics_process(false)
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	if main.hud != null:
		main.hud.visible = false
	var em = main.etage_map
	var nuit = em.get("nuit") if em != null else null
	if nuit != null and not night:
		nuit.disabled = true
	var at: Vector2 = em.landing()
	for rm in em.rooms:
		if rm["id"] == room:
			at = rm["pos"] + Vector2(0, -rm["r"] * 0.45)
	main.player.position = at
	main.player.reset_physics_interpolation()
	await physics_frame
	main.camera.zoom = Vector2(zoom, zoom)
	main.camera.reset_smoothing()
	await _frames(40)
	for i in count:
		await _frames(step)
		root.get_texture().get_image().save_png("%s/f%03d.png" % [out, i])
	print("FILM ", out)
	quit(0)
