## Captures des trouvailles de Ronce (secrets R1), pour les joindre à une PR : la haie forcée fermée avec son Chargeur, brisée par une charge, la souche trouvée ; le nid aîné endormi, réveillé, ouvert en églantier ; les traces d'une charge et l'arme enlacée près du sanctuaire de l'Épine.
## Lancer : tools/godot.sh --xvfb --resolution 1280x720 -s res://tests/curiosites_ronce_captures.gd
## Les images vont dans godot/tests/visual/out/secrets_ronce_*.png (dossier ignoré par git).
extends SceneTree

const Details = preload("res://scripts/world_art/ronce_details.gd")
const OUT := "res://tests/visual/out"

var main
var game


func _initialize() -> void:
	_run.call_deferred()


func _find(id: String):
	for c in main.curiosites:
		if c.id == id:
			return c
	return null


func _clear() -> void:
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()


func _run() -> void:
	game = root.get_node("Game")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(5)
	main.autotest = false
	main.autosave_enabled = false
	main.spawn_paused = true
	main.hud.glyphs.hide()
	_clear()

	# La haie forcée : fermée, le Chargeur rôde à côté.
	var h = _find("ronce_haie")
	var out := Vector2.from_angle(0.9)
	_place(h.position + out * (h.ring() + 150.0))
	main.spawn_paused = false
	await _physics(3)
	main.spawn_paused = true
	await _physics(40)
	if is_instance_valid(h.prowler):
		h.prowler.position = h.position + out.rotated(-0.9) * 300.0
	await _physics(4)
	await _shot("secrets_ronce_haie_fermee")
	# La charge l'a brisée.
	_clear()
	h.prowl_wait = 1.0e6
	var b0 = h.bushes[0]
	var dir: Vector2 = (b0.position - h.position).normalized()
	var c = main.spawn_enemy_kind("chargeur", b0.position + dir * 140.0, 1.0)
	c.state = "charge"
	c.attack_dir = -dir
	_place(h.position + dir * (h.ring() + 230.0) + dir.orthogonal() * 80.0)
	await _physics(24)
	await _shot("secrets_ronce_haie_breche")
	_clear()
	_place(h.position + Vector2(8, 0))
	await _physics(70)
	_place(h.position + dir * 90.0 + Vector2(0, 40))
	await _physics(10)
	await _shot("secrets_ronce_haie_souche")

	# Le nid aîné : endormi, réveillé, ouvert.
	_clear()
	var n = _find("ronce_nid_aine")
	_place(n.position + Vector2(n.roots_radius() + 140.0, 60))
	await _physics(20)
	await _shot("secrets_ronce_nid_dort")
	_place(n.position + Vector2(n.roots_radius() * 0.75, 40))
	await _physics(int(60 * 0.4 * 3.6))
	await _shot("secrets_ronce_nid_eveil")
	for i in 60 * 30:
		await physics_frame
		main.player.hp = 1.0e6
		for y in n.young:
			if is_instance_valid(y) and not y.dead:
				y.take_damage(1.0e6, false)
		if n.done:
			break
	_place(n.position + Vector2(n.roots_radius() * 0.9, 60))
	await _physics(80)
	await _shot("secrets_ronce_nid_ouvert")

	# Détails : un couloir de charge dans les ronces, et l'arme enlacée près de l'Épine.
	_clear()
	var life = main.world_fx.life
	Details.ensure(life)
	var arme = Details._arme
	_place(arme.position + Vector2(-120, 50))
	var a: Vector2 = arme.position + Vector2(-330, -40)
	for i in 14:
		Details.trace(life, a + Vector2(i * 22.0, i * 4.0))
	await _physics(20)
	await _shot("secrets_ronce_details")
	print("FIN")
	quit(0)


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
