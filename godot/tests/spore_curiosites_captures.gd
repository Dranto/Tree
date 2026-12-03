## Captures des trouvailles du marais (le rond qui chante, la sporée fuyante) dans le jeu, flétries puis ravivées, pour les joindre à une PR.
## Lancer : tools/godot.sh --xvfb -s res://tests/spore_curiosites_captures.gd
## Les images vont dans godot/tests/visual/out/spore_curio_*.png (dossier ignoré par git).
extends SceneTree

const OUT := "res://tests/visual/out"

var main
var game


func _initialize() -> void:
	_run.call_deferred()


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
	var rond = _find("spore_rond")
	var sporee = _find("spore_sporee")
	# Le rond flétri, de près.
	await _go(rond.position + Vector2(0, 150))
	await _shot("spore_curio_rond_fletri")
	# Ravivé, pendant que le centre chante.
	main.revive(rond.position, 600.0, Art.c("or"), 1.0)
	await _frames(150)
	rond._update_etat()
	main.player.position = rond.position + Vector2(0, 40)
	await _frames(60)
	await _shot("spore_curio_rond_chant")
	await _frames(200)
	for i in 3:
		main.player.position = rond.position + rond.ring_pos(int(rond.phrase[i]))
		await _frames(8)
		main.player.position = rond.position + Vector2(0, 40)
		await _frames(8)
	main.player.position = rond.position + Vector2(-60, 150)
	await _shot("spore_curio_rond_rejoue")
	for i in range(3, rond.phrase.size()):
		main.player.position = rond.position + rond.ring_pos(int(rond.phrase[i]))
		await _frames(8)
		main.player.position = rond.position + Vector2(0, 40)
		await _frames(8)
	main.player.position = rond.position + Vector2(-60, 160)
	await _frames(200)
	await _shot("spore_curio_rond_tronc")
	# La sporée au premier roseau, puis en vol, puis au terrier.
	await _go(sporee.position + Vector2(-260, 60))
	for e in main.enemies:
		e.queue_free()
	sporee._reset()
	await _frames(20)
	await _shot("spore_curio_sporee_pose")
	main.player.position = sporee.position + sporee.ball + Vector2(-150, 0)
	await _frames(40)
	await _shot("spore_curio_sporee_vol")
	main.revive(sporee.position + sporee.terrier(), 500.0, Art.c("or"), 1.0)
	for k in 40:
		if sporee.done:
			break
		if sporee.state == "pose":
			var from: Vector2 = sporee.path[maxi(sporee.at_reed - 1, 0)] if sporee.at_reed > 0 else sporee.ball + Vector2(-200, 0)
			main.player.position = sporee.position + sporee.ball + (from - sporee.ball).normalized() * 150.0
		await _frames(30)
	main.player.position = sporee.position + sporee.terrier() + Vector2(-120, 140)
	await _frames(120)
	sporee._update_etat()
	await _shot("spore_curio_sporee_terrier")
	quit(0)


func _find(id: String):
	for c in main.curiosites:
		if c.id == id:
			return c
	return null


func _go(p: Vector2) -> void:
	main.player.position = p
	for e in main.enemies:
		e.queue_free()
	await _frames(90)


func _frames(k: int) -> void:
	for i in k:
		await process_frame


func _shot(shot_name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OUT, shot_name])
	print("CAPTURE ", shot_name)
