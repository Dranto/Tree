## Vues de la Racine de la Flétrissure (jalon 15 V4) : le vrai jeu au fond, la Racine endormie, chacune de ses attaques annoncée phase par phase, sa mort, pour les captures de la PR.
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/descente/racine_vues.gd -- --out=DOSSIER
extends SceneTree

var main
var out := "user://racine_vues"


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
	var arena = main.etage_map.arena_of("racine")
	await _shot(arena.center + Vector2(0, arena.max_radius + 140.0), "endormie")
	p.position = arena.center + Vector2(60, 260)
	await _wait_physics(10)
	var boss = arena.boss
	for i in 900:
		if not boss.music_waiting() and boss.intro <= 0.0:
			break
		await physics_frame
	var plan := {1: ["rond", "poings"], 2: ["balayage"], 3: ["percee"], 4: ["ruee", "siphon"], 5: ["choeur"]}
	for ph in plan:
		if ph > 1:
			boss.hp = boss.max_hp * (float(boss.phase_limits[ph - 2]) - 0.02)
			for i in 900:
				if boss.phase == ph and not boss.music_waiting() and boss.transition <= 0.0:
					break
				p.hp = 1.0e9
				await physics_frame
		for kind in plan[ph]:
			await _attack(boss, kind, ph)
	boss.take_damage(boss.max_hp * 4.0, false)
	await _wait_physics(40)
	await _shot(p.position, "mort")
	await _wait_physics(200)
	await _shot(p.position, "vaincue")
	main.camera.zoom = Vector2.ONE * 0.3
	await _shot(main.etage_map.ORIGIN + Vector2(0, -500), "plan")
	quit(0)


func _wait_physics(n: int) -> void:
	for i in n:
		main.player.hp = 1.0e9
		await physics_frame


## Lance une attaque à la main (hors partition) et la photographie au milieu de l'annonce, puis à la frappe.
func _attack(boss, kind: String, ph: int) -> void:
	for i in 600:
		if boss.attack == "":
			break
		await physics_frame
	boss.sync = null
	boss._begin(kind)
	boss._set_timer(1.2)
	await _wait_physics(36)
	await _shot(main.player.position, "p%d_%s_annonce" % [ph, kind])
	for i in 120:
		if boss.stage == "frappe" or boss.attack == "":
			break
		await physics_frame
	await _wait_physics(4)
	await _shot(main.player.position, "p%d_%s_frappe" % [ph, kind])


func _shot(at: Vector2, name: String) -> void:
	main.player.position = at
	main.player.reset_physics_interpolation()
	await physics_frame
	main.camera.reset_smoothing()
	await _frames(12)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("VUE ", name)
