## Captures des masques d'avant (secrets K), pour les joindre à une PR : planche des dix masques et du héros qui les porte, un masque caché près de sa trouvaille, les pierres de la Graine avec leurs masques accrochés, le héros masqué devant elles.
## Lancer : tools/godot.sh --xvfb --resolution 1280x720 -s res://tests/masques_captures.gd
## Les images vont dans godot/tests/visual/out/masques_*.png (dossier ignoré par git).
extends SceneTree

const Dessin = preload("res://scripts/creature_art/heros/masques_avant.gd")
const Esprit = preload("res://scripts/creature_art/heros/esprit.gd")
const OUT := "res://tests/visual/out"

var main
var game


class Planche extends Node2D:
	func _draw() -> void:
		var size := get_viewport_rect().size
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * size.x / 1280.0)
		draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Art.c("papier"))
		var ids: Array = Dessin.IDS
		for k in ids.size():
			var col := k % 5
			var row := k / 5
			var c := Vector2(140 + col * 250, 150 + row * 230)
			Dessin.draw(self, Transform2D(0.0, Vector2.ONE * 4.2, 0.0, c), Vector2.ZERO, 13.0, ids[k], {"t": 0.8, "glow": 0.4})
		# Le héros, masque du build puis trois masques d'avant.
		var looks := ["", "ronce", "aube", "fond"]
		for k in looks.size():
			var feet := Vector2(360 + k * 190, 700)
			Esprit.draw(self, feet, 150.0, {"t": 0.6, "voie": {"vent": 1.0}, "evol": 0.72, "masque": looks[k]})


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = root.get_node("Game")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var pl := Planche.new()
	root.add_child(pl)
	await _frames(3)
	await _shot("masques_planche")
	pl.queue_free()
	await _frames(2)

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

	# Chaque masque de surface, caché près de sa trouvaille.
	for mk in main.masques:
		_place(mk.position + Vector2(-90, 60))
		await _physics(20)
		await _shot("masques_monde_" + mk.id)

	# Les dix ramassés : à la Graine, ils s'accrochent aux pierres.
	for id in Masques.ids():
		game.flags[Masques.PREFIX + id] = true
	var sanct = main.sanctuary("graine")
	_place(sanct.position + Vector2(0, 30))
	await _physics(60 * 10)
	_place(sanct.position + Vector2(0, 150))
	await _physics(20)
	await _shot("masques_graine")
	var mg = main.masques_graine
	mg.wear("aube")
	_place(sanct.position + mg.spot_pos(mg.where["aube"][0]) + Vector2(-30, 40))
	await _physics(240)
	await _shot("masques_porte_aube")
	print("FIN")
	quit(0)


func _clear() -> void:
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()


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
