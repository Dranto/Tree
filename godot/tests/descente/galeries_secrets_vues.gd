## Vues des trouvailles des galeries (étage II : curiosites/seizieme.gd, curiosites/fouisseur.gd) et de leurs détails (etage_galeries.gd), pour les captures de la PR : niche fermée puis ouverte, le Fouisseur qui guette, file sous terre et arrive au nid, terriers qui soufflent, racines en fleur.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/descente/galeries_secrets_vues.gd -- --out=DOSSIER
extends SceneTree

var main
var murs
var out := "user://galeries_secrets_vues"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _find(id: String):
	for c in main.etage_map.curiosites:
		if is_instance_valid(c) and c.id == id:
			return c
	return null


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	murs = root.get_node("Murs")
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
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	if main.hud != null:
		main.hud.visible = false
	var map = main.etage_map
	for i in 600:
		if map.decor.all_baked():
			break
		await process_frame
	murs.manual = true
	var s = _find("etage2_seizieme")
	var f = _find("etage2_fouisseur")
	# Niche : dixième mesure (dix nœuds allumés), puis la note, puis la porte ouverte.
	var cyc := (floori(murs.measure / 16.0) + 1) * 16
	_to(cyc + 9, 1.0)
	await _shot(s.position + s.door_dir * 170.0, "niche_fermee", s.position)
	_to(cyc + 14, 6.5)
	await _shot(s.position + s.door_dir * 170.0, "niche_note", s.position)
	_to(cyc + 15, 1.0)
	await _frames(30)
	await _shot(s.position + s.door_dir * 170.0, "niche_ouverte", s.position)
	# Fouisseur : il guette au premier terrier, puis file sous terre.
	main.player.position = f.position + Vector2(0, 260)
	await _frames(40)
	await _shot(f.position + Vector2(0, 260), "fouisseur_guette", f.position + Vector2(0, 90))
	main.player.position = f.position + Vector2(0, 120)
	await _frames(55)
	await _shot(f.position + Vector2(0, 120), "fouisseur_file", f.beast_position())
	# Le nid (vu de près, la bête dedans).
	f.at_hole = f.holes.size() - 1
	f.at = f.nest()
	f.state = "nid"
	f.under = 0.0
	await _shot(f.global_position + f.nest() + Vector2(0, 260), "fouisseur_nid", f.global_position + f.nest())
	# Terriers qui soufflent après une porte qui claque ; racines en fleur après la Greffe tenue.
	var art = murs.art
	var b: Dictionary = art.burrows[0]
	var g: int = b["gate"]
	murs.closed[g] = true
	murs.settle()
	await _shot(murs.gates[g]["mid"] + murs.gates[g]["dir"] * 160.0, "terriers_avant", b["pos"])
	art.slam(g)
	await _frames(6)
	root.get_texture().get_image().save_png("%s/terriers_soufflent.png" % out)
	print("VUE terriers_soufflent")
	root.get_node("Game").flags["etage2_greffe"] = true
	await _frames(40)
	await _shot(murs.gates[g]["mid"] + murs.gates[g]["dir"] * 160.0, "racines_en_fleur", murs.gates[g]["mid"] + murs.gates[g]["dir"] * 60.0)
	quit(0)


func _to(m: int, beat: float) -> void:
	var want: float = m * murs.temps + beat
	if want > murs.beats:
		murs.advance((want - murs.beats) * murs.BEAT)


func _shot(p: Vector2, name: String, look = null, wait := 20) -> void:
	main.player.position = p
	main.player.reset_physics_interpolation()
	await physics_frame
	if look != null:
		main.camera.global_position = look
	main.camera.reset_smoothing()
	await _frames(wait)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("VUE ", name)
