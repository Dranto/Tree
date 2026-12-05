## Vues des Flétris terrés (W7) : dans un étage (« -- --etage=N »), une dizaine de Flétris figés autour du héros, une chambre après l'autre ; « --avant » les remet à la variante de surface pour comparer.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/descente/fletris_terres_vues.gd -- --etage=1 --out=DOSSIER [--avant] [--nuit=0] [--seule=spore] [--zoom=1.8] [--distance=110 (loin : yeux dans le noir)]
extends SceneTree


var main
var out := "user://fletris_terres"
var before := false
var zoom := 1.8
var dist := 110.0


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	var night := true
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--zoom="):
			zoom = float(a.substr(7))
		elif a.begins_with("--distance="):
			dist = float(a.substr(11))
		elif a == "--avant":
			before = true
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
	main.spawn_paused = true
	main.player.set_physics_process(false)
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	if main.hud != null:
		main.hud.visible = false
	var em = main.etage_map
	var nuit = em.get("nuit")
	if nuit != null and not night:
		nuit.disabled = true
	await _frames(5)
	for rm in em.rooms:
		if rm["kind"] != "chambre" or (only != "" and rm["id"] != only):
			continue
		var kinds: Array = main.region_spawn.get(rm.get("region", ""), {}).get("kinds", {}).keys()
		for k in 3:
			kinds.append(main._ordinary_kind())
		var center: Vector2 = rm["pos"] + Vector2(0, -rm["r"] * 0.3)
		main.player.position = center
		main.player.reset_physics_interpolation()
		var made: Array = []
		for i in kinds.size():
			var ang := TAU * i / maxf(1.0, kinds.size()) + 0.3
			var pos := center + Vector2.from_angle(ang) * (dist + 35.0 * (i % 2))
			var e = main.spawn_enemy_kind(kinds[i], pos, 1.0)
			e.set_physics_process(false)
			made.append(e)
		await physics_frame
		main.camera.zoom = Vector2(zoom, zoom)
		main.camera.reset_smoothing()
		await _frames(20)
		if before:
			for e in made:
				e.etage_look = 0
				e._sprite.material = load("res://scripts/sprite_bake.gd").material(e.elite, 0)
				e._over.queue_redraw()
			await _frames(5)
		var img := root.get_texture().get_image()
		img.save_png("%s/etage%d_%s.png" % [out, em.built, rm["id"]])
		print("VUE ", rm["id"], " ", kinds)
		for e in made:
			e.queue_free()
		main.enemies = main.enemies.filter(func(x): return not made.has(x))
		await _frames(3)
	quit(0)
