## Vues de l'étage II « Les galeries » (jalon 15 G) : le vrai jeu à l'étage II, le héros posé dans le puits, un couloir, une chambre, une porte qui se ferme et une haie, pour les captures de la PR et la comparaison avec la surface.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/descente/galeries_vues.gd -- --out=DOSSIER [--surface]
## « --surface » : une vue de surface (Ronce) au même cadrage, pour la paire de comparaison.
## « --chambres » : une vue de chaque chambre (gardiens tenus endormis), pour comparer leur décor.
## « --film » (avec --fixed-fps 30) : des images de chaque chambre en suivant (film_<chambre>_<n>.png),
## pour voir ce qui vit dans les chambres.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

var main
var murs
var out := "user://galeries_vues"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	var surface := false
	var chambres := false
	var film := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--surface":
			surface = true
		elif a == "--chambres":
			chambres = true
		elif a == "--film":
			film = true
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	murs = root.get_node("Murs")
	if not surface:
		root.get_node("Etages").forced = 2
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
	if surface:
		await _shot(Regions.place("ronce", {"dist": 1500.0, "side": -0.45}), "surface_ronce")
		quit(0)
		return
	var map = main.etage_map
	# Le décor commun (et les détails des galeries) cuit ses carreaux à l'arrivée.
	for i in 600:
		if map.decor.all_baked():
			break
		await process_frame
	murs.manual = true
	murs.beats = 0.0
	murs.measure = -1
	murs.advance(0.0)
	murs.settle()
	if film:
		for id in ["rhizome", "harfang"]:
			root.get_node("Game").flags["etage2_" + id] = true
		for rm in map.rooms:
			if str(rm["region"]) in ["spore", "seve", "aube", "vent"]:
				await _shot(rm["pos"] + Vector2(0, 60), "film_%s_000" % rm["id"])
				for k in range(1, 90):
					await process_frame
					await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("%s/film_%s_%03d.png" % [out, rm["id"], k])
		quit(0)
		return
	if chambres:
		# Les gardiens restent endormis (vaincus) : la chambre seule, sans combat.
		for id in ["rhizome", "harfang"]:
			root.get_node("Game").flags["etage2_" + id] = true
		for rm in map.rooms:
			if str(rm["region"]) != "":
				await _shot(rm["pos"] + Vector2(0, 60), "chambre_" + str(rm["id"]))
		quit(0)
		return
	await _shot(map.landing(), "puits")
	# Un couloir avec sa porte fermée, une chambre et sa haie levée.
	var gi := 0
	for i in murs.gates.size():
		if murs.closed[i]:
			gi = i
			break
	await _shot(murs.gates[gi]["mid"] + murs.gates[gi]["dir"] * 90.0, "porte_fermee")
	var h: Dictionary = murs.hedges[0]
	murs.hedge_up[0] = true
	murs.settle()
	await _shot(map.rooms[h["room"]]["pos"], "chambre_haie")
	# Annonce : 7e temps, une porte qui va changer frémit.
	murs.advance(murs.BEAT * 6.8)
	for i in murs.gates.size():
		if murs.warning(i) > 0.0:
			gi = i
			break
	await _shot(murs.gates[gi]["mid"] + murs.gates[gi]["dir"] * 90.0, "annonce")
	# Vue large de l'étage (zoom arrière).
	main.camera.zoom = Vector2.ONE * 0.22
	await _shot(map.landing() + Vector2(0, 60), "plan")
	quit(0)


func _shot(p: Vector2, name: String) -> void:
	main.player.position = p
	main.player.reset_physics_interpolation()
	await physics_frame
	main.camera.reset_smoothing()
	await _frames(20)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("VUE ", name)
