## Vues du fond de la descente (finitions D4, « le fond devient un lieu ») : le vrai jeu au fond, la Racine endormie, ses abords vus de près et de loin, l'arrivée au pied du puits, pour les captures avant/après de la PR.
## Avec « --film », filme aussi ce qui bouge (images film_<lieu>_NNN.png, une sur deux, 3 s par lieu).
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/descente/fond_vues.gd -- --out=DOSSIER [--film]
extends SceneTree

var main
var out := "user://fond_vues"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	var film := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--film":
			film = true
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var etages = root.get_node("Etages")
	etages.override_active = true
	etages.forced = 4
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(3)
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.spawn_paused = true
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	if main.hud != null:
		main.hud.visible = false
	var p = main.player
	p.hp = 1.0e9
	p.invuln = 1.0e9
	p.set_physics_process(false)
	var em = main.etage_map
	for ar in em.arenas:
		ar.frozen = true
	var arena = em.arena_of("racine")
	var c: Vector2 = arena.center
	var r: float = arena.max_radius
	main.moments.framing_instant = true
	await _shot(em.landing(), "arrivee")
	await _shot(c + Vector2(0, r * 0.45), "arene")
	await _shot(c + Vector2(-r * 0.8, -r * 0.1), "arene_ouest")
	await _shot(c + Vector2(r * 0.8, r * 0.2), "arene_est")
	await _shot(c + Vector2(0, -r * 0.75), "arene_nord")
	await _shot(em.ORIGIN + Vector2(-260, 60), "puits_ouest")
	# De loin : la caméra recule (comme l'option « large » poussée), pour voir les abords d'un coup.
	main.moments.framing = false
	main.moments.zoom_base = 0.42
	await _shot(c + Vector2(0, 260), "ensemble_arene")
	await _shot(em.ORIGIN + Vector2(0, -520), "ensemble_fond")
	if film:
		main.moments.zoom_base = 1.0
		await _film(c + Vector2(-r * 0.75, -r * 0.1), "ouest")
		await _film(em.ORIGIN + Vector2(-260, 60), "puits")
		await _film(c + Vector2(0, -r * 0.75), "nord")
	quit(0)


func _film(at: Vector2, name: String) -> void:
	await _shot(at, "film_" + name + "_000")
	for i in 90:
		await _frames(2)
		var img := root.get_texture().get_image()
		img.save_png("%s/film_%s_%03d.png" % [out, name, i + 1])


func _shot(at: Vector2, name: String) -> void:
	main.player.position = at
	main.player.reset_physics_interpolation()
	await physics_frame
	main.camera.reset_smoothing()
	# Les carreaux du décor cuisent quelques-uns par image : on attend ceux de l'écran.
	for i in 600:
		if main.etage_map.decor.tiles_ready():
			break
		await process_frame
	await _frames(12)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("VUE ", name)
