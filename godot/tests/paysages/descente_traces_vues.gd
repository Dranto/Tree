## Vues de « la descente marque la surface » (worldbuilding W1, 5/12) dans le vrai jeu, sans Flétris ni HUD : pour chaque région, son arène guérie avant (racine de cendre) et après la vraie forme (stade adulte), la Graine (pierres, stèles) dans les deux états ; ou la vraie forme d'un étage en combat (signe brûlé).
##   tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/paysages/descente_traces_vues.gd -- --out=DOSSIER [--seule=ronce]
##   … -- --out=DOSSIER --forme=2:rhizome   (la vraie forme, en combat, quelques secondes après l'éveil)
## Sur develop (sans les traces), les mêmes vues donnent le « avant » de la comparaison.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

var main
var out := "user://descente_traces"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var img: Image = main.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("VUE ", path)


func _at(p: Vector2, zoom := 0.62) -> void:
	main.player.position = p
	main.player.reset_physics_interpolation()
	main.camera.zoom = Vector2(zoom, zoom)
	main.camera.position = Vector2.ZERO
	main.camera.reset_smoothing()
	await _frames(60)


func _run() -> void:
	var only := ""
	var forme := ""
	var graine_only := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--seule="):
			only = a.substr(8)
		elif a.begins_with("--forme="):
			forme = a.substr(8)
		elif a == "--graine":
			graine_only = true
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	main = load("res://scenes/main.tscn").instantiate()
	main.autosave_enabled = false
	root.add_child(main)
	await _frames(3)
	main.spawn_paused = true
	main.spawn_timer = 1.0e9
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	if main.hud != null:
		main.hud.visible = false
	main.player.invuln = 1.0e9
	if forme != "":
		await _forme(game, int(forme.get_slice(":", 0)), forme.get_slice(":", 1))
		quit(0)
		return
	var regs: Array = Regions.ids().filter(func(r): return only == "" or r == only)
	# Toutes les régions libérées : chaque gardien vaincu, sa vraie forme pas encore.
	for reg in Regions.ids():
		game.flags[Regions.heart_flag(reg)] = true
		game.flags[Regions.boss_flag(reg)] = true
	game.flags["finale_vaincue"] = true
	for reg in regs:
		main.arenas[reg].state = "vaincue"
	await _frames(5)
	# Première mise en place de la caméra (son zoom se pose) : sinon la première vue est cadrée à part.
	await _at(Vector2(0, 60), 0.62)
	await _frames(60)
	for stage in ["avant", "apres"]:
		if stage == "apres":
			var traces = load("res://scripts/world_art/descente_traces.gd")
			for reg in regs:
				var f: String = traces.true_form_flag(reg) if traces != null else ""
				if f != "":
					game.flags[f] = true
		for reg in regs if not graine_only else []:
			var a = main.arenas[reg]
			var to_seed: Vector2 = (Vector2.ZERO - a.center).normalized()
			await _at(a.center + to_seed * 150.0, 0.62)
			_save("%s/%s_arene_%s.png" % [out, reg, stage])
			if stage == "avant":
				await _at(a.center.lerp(Vector2.ZERO, 0.5), 0.62)
				_save("%s/%s_chemin_%s.png" % [out, reg, stage])
			var st = null
			for s in main.steles:
				if s.region == reg:
					st = s
			if st != null:
				await _at(st.position + Vector2(-60, 20), 0.62)
				_save("%s/%s_stele_%s.png" % [out, reg, stage])
		if only == "":
			await _at(Vector2(0, 60), 0.62)
			_save("%s/graine_%s.png" % [out, stage])
			await _at(Vector2(0, 40), 0.62)
			_save("%s/graine_proche_%s.png" % [out, stage])
	quit(0)


## La vraie forme « id » de l'étage n, éveillée, quelques secondes de combat (le héros intouchable).
func _forme(game, n: int, id: String) -> void:
	var etages = root.get_node("Etages")
	game.flags[etages.WELL_OPEN] = true
	for k in range(1, n):
		for r in etages.requirements(k):
			game.flags[etages.flag(k, str(r))] = true
	main.etage_map.go_to(n)
	await _frames(5)
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	var a = main.etage_map.arena_of(id)
	if a == null:
		print("VUE pas d'arène pour ", id)
		return
	main.player.position = a.center + Vector2(0, 60)
	main.player.reset_physics_interpolation()
	for i in 240:
		await physics_frame
		main.player.hp = game.stats["max_hp"]
		main.player.invuln = 1.0
	var b = a.boss
	# Le signe peut être sous terre (Rhizome) : on attend qu'il affleure (10 s au plus).
	for i in 600:
		if b == null or not b.has_method("brand_point") or b.brand_point().is_finite():
			break
		await physics_frame
		main.player.hp = game.stats["max_hp"]
	var at: Vector2 = b.position if b != null else a.center
	main.player.position = at + Vector2(-150, 230)
	main.camera.zoom = Vector2(1.1, 1.1)
	main.camera.reset_smoothing()
	for i in 30:
		await physics_frame
		main.player.hp = game.stats["max_hp"]
		if b != null and b.has_method("brand_point") and not b.brand_point().is_finite():
			break
	if b != null:
		b.frozen = true
		print("VUE signe : ", b.get("brand_region"), " ", b.get("brand"), " ", b.brand_point() if b.has_method("brand_point") else null, " enfants ", b.get_children().map(func(c): return c.name))
	await _frames(4)
	_save("%s/forme_%d_%s.png" % [out, n, id])
