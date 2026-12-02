## Captures en jeu des vraies formes de l'étage III (jalon 15 V3, Buveur de nappe et Socle) : chaque phase, sur
## une attaque annoncée, dans sa chambre, avec la marée.
## Lancer : tools/godot.sh --xvfb -s res://tests/bestiaire/descente/combat_nappe.gd -- DOSSIER [buveur|socle]
extends SceneTree

var m
var out := "user://combat_nappe"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var only: Array = []
	for a in args:
		if a.begins_with("/") or a.begins_with("user://"):
			out = a
		elif not a.begins_with("--"):
			only.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var game = root.get_node("Game")
	var etages = root.get_node("Etages")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	game.flags[etages.WELL_OPEN] = true
	m.etage_map.go_to(3)
	m.screen_fx.fade(Color(0, 0, 0), 0.0, 0.0, 0.01)
	await _frames(30)
	for id in ["buveur", "socle"]:
		if only.is_empty() or id in only:
			await _boss(id)
	quit(0)


func _boss(id: String) -> void:
	var a = m.etage_map.arena_of(id)
	var p = m.player
	p.position = a.center + Vector2(0.0, a.radius * 0.4)
	await _frames(3)
	await _shot("%s_0_dort" % id)
	for i in 600:
		if is_instance_valid(a.boss) and a.boss.intro <= 0.0:
			break
		p.hp = 1.0e5
		await process_frame
	var b = a.boss
	for ph in range(1, 6):
		if ph > 1:
			b.hp = b.max_hp * (float(b.phase_limits[ph - 2]) - 0.01)
		var shots := 0
		var last := ""
		for i in 60 * 30:
			p.hp = 1.0e5
			if not is_instance_valid(b):
				return
			var hi: float = float(b.phase_limits[ph - 2]) if ph > 1 else 1.0
			var lo: float = float(b.phase_limits[ph - 1]) if ph < 5 else 0.0
			b.hp = clampf(b.hp, b.max_hp * (lo + 0.02), b.max_hp * (hi - 0.01))
			# Le héros se tient devant le gardien, pour que le cadre les prenne tous les deux.
			p.position = p.position.move_toward(b.anchor + Vector2(0, 330), 4.0)
			if b.phase == ph and b.attack != "" and b.attack != last and b.stage == "annonce" and b._announce_k() > 0.7:
				last = b.attack
				await _shot("%s_p%d_%s" % [id, ph, b.attack])
				shots += 1
				if shots >= 3:
					break
			await process_frame


func _shot(name: String) -> void:
	m.camera.reset_smoothing()
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("capture ", name)
