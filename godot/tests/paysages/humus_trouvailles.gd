## Captures des trouvailles de l'humus pour la PR (curiosites/fente.gd, curiosites/lucioles.gd, détails d'etage_paint.gd) : racines de surface et fossiles des chambres sans la nuit, puis dans le noir la fente cachée, révélée, ouverte, une luciole égarée et les six allumant le puits.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/paysages/humus_trouvailles.gd -- --out=DOSSIER
extends SceneTree

var main
var out := "user://humus_trouvailles"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _find(em, id: String):
	for c in em.curiosites:
		if is_instance_valid(c) and c.id == id:
			return c
	return null


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var game = root.get_node("Game")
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
	_clear()
	if main.hud != null:
		main.hud.visible = false
	game.flags["puits_ouvert"] = true
	var em = main.etage_map
	em.go_to(1)
	await _frames(10)
	_clear()
	# Le décor seul : racines de surface au nord et fossile au sud-est des chambres sans gardien.
	em.nuit.disabled = true
	for id in ["ronce", "seve", "vent", "racine"]:
		var rm: Dictionary = em.room(id)
		await _at(rm["pos"] + Vector2(0, -rm["r"] * 0.45))
		_save("decor_%s" % id)
	em.nuit.disabled = false
	var f = _find(em, "humus_fente")
	# Dans le noir, de loin : les traces luisent sur la paroi.
	await _at(f.position + Vector2(320, 60))
	_save("fente_traces")
	# Au pied, immobile : le masque baisse, la fente se montre.
	await _at(f.position + Vector2(30, 40))
	for i in 400:
		await physics_frame
		if f.state == "visible":
			break
	await _frames(20)
	_save("fente_revelee")
	for i in 3:
		if f.target != null:
			f.target.take_damage(10.0, false)
		await _frames(14)
	await _frames(40)
	_save("fente_ouverte")
	var l = _find(em, "humus_lucioles")
	# Celle de la chambre de la Nymphe, cachée dans le couloir voisin.
	var fly: Dictionary = l.flies[0]
	for fl in l.flies:
		if fl["chambre"] == "aube":
			fly = fl
	await _at(fly["pos"] + Vector2(-220, 40))
	_save("luciole_egaree")
	# Les six ramenées (sans traverser les arènes des gardiens) : comme si le héros les avait prises.
	for fl in l.flies:
		fl["etat"] = "suit"
		game.flags[l.FLAG + str(fl["chambre"])] = true
	l._apply_gain()
	await _at(em.shaft_point() + Vector2(0, 140))
	await _frames(40)
	_save("lucioles_suivent")
	await _frames(160)
	_save("lucioles_puits")
	quit(0)


func _clear() -> void:
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []


func _at(p: Vector2) -> void:
	main.player.position = p
	main.player.reset_physics_interpolation()
	await physics_frame
	main.camera.reset_smoothing()
	await _frames(30)


func _save(name: String) -> void:
	var path := "%s/%s.png" % [out, name]
	root.get_texture().get_image().save_png(path)
	print("VUE ", path)
