## Vues des vraies formes de l'étage II (jalon 15 V2) : le Rhizome et le Harfang terré en vrai jeu, à quelques moments de chaque phase, pour les captures de la PR.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/descente/vraies_formes_vues.gd -- --out=DOSSIER [--garde=rhizome|harfang]
extends SceneTree

var main
var out := "user://vraies_formes_vues"
var only := ""


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--garde="):
			only = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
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
	for id in ["rhizome", "harfang"]:
		if only == "" or only == id:
			await _fight(id)
	quit(0)


func _fight(id: String) -> void:
	var a = main.etage_map.arena_of(id)
	if a == null:
		print("pas d'arène ", id)
		return
	await _shot(a.center + Vector2(0, 220), "%s_0_endormi" % id, 1)
	main.player.position = a.center + Vector2(0, 160)
	await _frames(6)
	var b = a.boss
	if b == null:
		print("pas de combat ", id)
		return
	var hp_for := [1.0, 0.75, 0.55, 0.35, 0.15]
	for ph in 5:
		b.hp = b.max_hp * hp_for[ph]
		var keep: float = b.hp
		# Attendre la fin du trajet éventuel (phases 3-5) et quelques temps de combat.
		for i in 900:
			main.player.invuln = 2.0
			main.player.hp = root.get_node("Game").stats["max_hp"]
			b.hp = minf(b.hp, keep) if b.phase < ph + 1 else keep
			if a.travelling:
				main.player.position = main.player.position.move_toward(a.center + Vector2(0, 160), 12.0)
			await physics_frame
			if not is_instance_valid(b):
				print("FIN boss libéré, arène ", a.state, " joueur ", main.player.position, " centre ", a.center, " hp ", main.player.hp)
				return
			if i % 60 == 0:
				print("P5 ", i, " travel ", a.travelling, " d ", main.player.position.distance_to(a.center), " phase ", b.phase, " hp ", b.hp, " ", b.attack, " ", b.stage, " now ", b.beats_now(), " strike ", b.strike_at, " end ", b.end_at, " trans ", b.transition)
			if b.phase == ph + 1 and not a.travelling and b.transition <= 0.0 and b.attack != "" and b.stage == "geste":
				break
		await _shot(main.player.position, "%s_%d_geste" % [id, ph + 1], 0)
		for i in 60:
			main.player.invuln = 2.0
			b.hp = keep
			await physics_frame
			if b.stage == "suite":
				break
		await _shot(main.player.position, "%s_%d_frappe" % [id, ph + 1], 0)
	b.hp = 1.0
	b.take_damage(10.0, false, true)
	for i in 200:
		main.player.invuln = 2.0
		await physics_frame
	await _shot(main.player.position, "%s_6_vaincu" % id, 0)


func _shot(p: Vector2, name: String, settle := 20) -> void:
	main.player.position = p
	main.player.reset_physics_interpolation()
	main.camera.reset_smoothing()
	await _frames(maxi(1, settle))
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("VUE ", name)
