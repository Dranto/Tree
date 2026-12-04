## Captures des trouvailles de la nappe (secrets E3), pour les joindre à une PR : la cuvette à marée basse ordinaire puis à la grande marée basse, la perle portée ; la graine noyée échouée puis flottante ; le reflet d'un gardien de surface à marée haute et les ombres de poissons.
## Lancer : tools/godot.sh --xvfb --resolution 1280x720 -s res://tests/curiosites_nappe_captures.gd
## Les images vont dans godot/tests/visual/out/secrets_nappe_*.png (dossier ignoré par git).
extends SceneTree

const OUT := "res://tests/visual/out"

var main
var law
var Maree


func _initialize() -> void:
	_run.call_deferred()


func _find(id: String):
	for c in main.etage_map.curiosites:
		if is_instance_valid(c) and c.id == id:
			return c
	return null


func _run() -> void:
	Maree = load("res://scripts/etage_maree.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_node("Etages").forced = 3
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(5)
	main.autotest = false
	main.autosave_enabled = false
	main.spawn_paused = true
	main.spawn_timer = 1.0e9
	main.hud.glyphs.hide()
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.player.set_physics_process(false)
	var em = main.etage_map
	for a in em.arenas:
		a.keep_asleep = true
	law = Maree.law()
	for i in 300:
		if law.baked() and law.get_children().all(func(c): return not c.has_method("baked") or c.baked()):
			break
		await _frames(1)
	law.set_process(false)

	# La grande marée basse : la cuvette pleine à marée basse ordinaire, vide à la grande.
	var c = _find("nappe_maree_basse")
	var rim: Vector2 = c.position + Vector2(-c.r - 60.0, 90.0)
	_tide(2.0)
	_place(rim)
	await _physics(4)
	await _shot("secrets_nappe_cuvette_ordinaire")
	_tide(3.0)
	await _physics(4)
	await _shot("secrets_nappe_cuvette_grande_basse")
	_place(c.position)
	await _physics(3)
	_place(c.position + Vector2(-c.r * 0.55, 20.0))
	await _physics(3)
	await _shot("secrets_nappe_perle_portee")
	_place(c.position + Vector2(-c.r - 40.0, 30.0))
	await _physics(3)
	await _frames(20)
	await _shot("secrets_nappe_perle_trouvee")

	# La graine noyée : échouée à marée basse, flottante à marée haute.
	var g = _find("nappe_graine_noyee")
	_tide(5.0)
	await _physics(2)
	_place(g.position + Vector2(-140.0, 60.0))
	await _physics(3)
	await _shot("secrets_nappe_graine_echouee")
	_tide(5.6)
	await _physics(2)
	_place(g.position + Vector2(-120.0, 50.0))
	await _physics(3)
	await _shot("secrets_nappe_graine_flottante")

	# Détails : à marée haute, le reflet du gardien de surface de la chambre ; ombres de poissons.
	_tide(4.5)
	var refl = null
	for ch in law.get_children():
		if ch.get("under") == false:
			for k in ch.get_children():
				if k.get_script() == load("res://scripts/etage_nappe_reflets.gd"):
					refl = k
	if refl != null and refl._vp != null:
		refl._vp.get_texture().get_image().save_png(OUT + "/secrets_nappe_reflets_cuits.png")
	for room in ["ronce", "seve"]:
		var spot: Vector2 = em.room(room)["pos"]
		if refl != null:
			for s in refl.spots:
				if s["room"] == room:
					spot = s["pos"]
			refl._shown = 1.0
		_place(spot + Vector2(-260.0, 40.0))
		await _physics(3)
		var shadows: Array = law._decor._shadows
		for i in shadows.size():
			shadows[i]["pos"] = spot + Vector2(-120.0 + 90.0 * i, 150.0 + 30.0 * i)
			shadows[i]["k"] = 1.0
			shadows[i]["flee"] = 0.0
		await _frames(2)
		await _shot("secrets_nappe_reflet_" + room)
	quit(0)


## Marée posée à la main (basses aux entiers ; une sur quatre est une grande marée basse).
func _tide(x: float) -> void:
	law.fixed = -1.0
	law._blend = 0.0
	law.beats = x * float(law.cfg.get("temps_montee", 16.0)) * 2.0
	law._last_clock = root.get_node("Music").clock
	law._step(0.0)


func _place(pos: Vector2) -> void:
	main.player.position = pos
	main.player.hp = 1.0e6
	main.player.invuln = 1.0e6
	main.player.reset_physics_interpolation()
	main.camera.reset_smoothing()


func _frames(k: int) -> void:
	for i in k:
		await process_frame


func _physics(k: int) -> void:
	for i in k:
		await physics_frame


func _shot(shot_name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OUT, shot_name])
	print("CAPTURE ", shot_name)
