## Vues d'un étage de la descente (jalon 15, tâche N) : le vrai jeu, sans Flétris, le héros posé au pied
## du puits, dans chaque chambre et dans un couloir ; et, pour comparer, la même vue en surface. Avec
## « --nuit=0 », sans la loi de la nuit (le décor seul).
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/paysages/etage_vues.gd -- --etage=1 --out=DOSSIER [--surface] [--nuit=0]
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

var main
var out := "user://etage_vues"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	var surface := false
	var night := true
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--surface":
			surface = true
		elif a == "--nuit=0":
			night = false
		elif a.begins_with("--seule="):
			only = a.substr(8)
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
	if surface:
		for reg in Regions.ids():
			if only != "" and reg != only:
				continue
			var p: Vector2 = Regions.place(reg, {"dist": 1500.0, "side": -0.45})
			await _at(p)
			main.ground.paint(p, 700.0, 1.0)
			await _frames(25)
			_save("%s/surface_%s.png" % [out, reg])
		quit(0)
		return
	await _at(em.landing())
	_save("%s/etage%d_puits.png" % [out, em.built])
	for rm in em.rooms:
		if rm["kind"] != "chambre" or (only != "" and rm["id"] != only):
			continue
		await _at(rm["pos"] + Vector2(0, -rm["r"] * 0.3))
		_save("%s/etage%d_%s.png" % [out, em.built, rm["id"]])
	if only == "" and not em.corridors.is_empty():
		var co: Dictionary = em.corridors[0]
		await _at(co["a"].lerp(co["b"], 0.5))
		_save("%s/etage%d_couloir.png" % [out, em.built])
	quit(0)


func _at(p: Vector2) -> void:
	main.player.position = p
	main.player.reset_physics_interpolation()
	await physics_frame
	main.camera.reset_smoothing()
	await _frames(30)


func _save(path: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("VUE ", path)
