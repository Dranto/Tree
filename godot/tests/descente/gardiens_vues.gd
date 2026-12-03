## Captures des vraies formes de l'étage I (jalon 15 V1, Mycélium et Nymphe) en jeu, nuit comprise : chaque gardien en phases 1, 3 et 5, au moment d'une annonce.
##   tools/godot.sh --xvfb -s res://tests/descente/gardiens_vues.gd -- --out=DOSSIER [--sans-nuit] [id …]
## Écrit DOSSIER/<id>_phase<k>.png (1600×900). Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var m
var out := "user://gardiens"
var night := true


func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		if m != null and is_instance_valid(m.player):
			m.player.hp = maxf(m.player.hp, 80.0)
		await physics_frame


func _run() -> void:
	var ids: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--sans-nuit":
			night = false
		elif not a.begins_with("--"):
			ids.append(a)
	if ids.is_empty():
		ids = ["mycelium", "nymphe"]
	DirAccess.make_dir_recursive_absolute(out)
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
	m.etage_map.go_to(1)
	await _frames(30)
	if not night and m.etage_map.nuit != null:
		m.etage_map.nuit.disabled = true
	for id in ids:
		var a = m.etage_map.arena_of(id)
		m.player.position = a.center + Vector2(-a.radius * 0.45, a.radius * 0.45)
		m.player.reset_physics_interpolation()
		await _frames(10)
		m.player.set_physics_process(false)
		var b = a.boss
		while b.intro > 0.0 or b.transition > 0.0:
			await _frames(1)
		for ph in [1, 3, 5]:
			if ph > 1:
				var want: float = b.max_hp * (float(b.phase_limits[ph - 2]) - 0.02)
				var k: float = 1.0 if b.get("HEART_ARMOR") == null else float(b.HEART_ARMOR)
				b.take_damage((b.hp - want) / k, false)
			# Laisser la phase s'installer, puis attendre une annonce à mi-chemin.
			for i in 240:
				await _frames(1)
			for i in 600:
				if b.stage == "annonce" and b.announce_k() > 0.5:
					break
				await _frames(1)
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var path := out.path_join("%s_phase%d%s.png" % [id, ph, "" if night else "_jour"])
			img.save_png(path)
			print("capture ", path, " (", b.attack, ")")
		# Le gardien vaincu, pour passer au suivant.
		b.take_damage(b.hp * 10.0 + 1e6, false)
		await _frames(200)
		m.player.set_physics_process(true)
	quit(0)
