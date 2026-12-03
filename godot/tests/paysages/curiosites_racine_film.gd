## Film des trouvailles de la forêt pétrifiée (curiosites/mandragore.gd, curiosites/bosquet.gd), image par image, pour les captures et GIF de la PR : la mandragore qui s'enterre puis file à sa racine creuse (mandragore), le bosquet qui reverdit arbre par arbre jusqu'au fruit (bosquet).
##   tools/godot.sh --xvfb --fixed-fps 60 --resolution 960x540 -s res://tests/paysages/curiosites_racine_film.gd -- --scene=mandragore --out=/chemin
extends SceneTree

var main
var scene := "mandragore"
var out := "/tmp/curiosites_racine"
var every := 3
var _n := 0
var _f := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _put(pos: Vector2) -> void:
	main.player.position = pos
	main.player.reset_physics_interpolation()


func _snap() -> void:
	var img: Image = main.get_viewport().get_texture().get_image()
	img.save_png("%s/%03d.png" % [out, _n])
	_n += 1


func _steps(n: int, shoot := true) -> void:
	for i in n:
		await physics_frame
		_f += 1
		if shoot and _f % every == 0:
			_snap()


func _find(id: String):
	for c in main.curiosites:
		if c.id == id:
			return c
	return null


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.autosave_enabled = false
	main.spawn_paused = true
	root.add_child(main)
	await _steps(5, false)
	for e in main.enemies:
		e.queue_free()
	main.player.invuln = 1.0e6
	match scene:
		"mandragore":
			var c = _find("racine_mandragore")
			var home: Vector2 = c.position
			var mid: Vector2 = home + c.den * 0.5
			_put(mid + Vector2(260, 120))
			main.camera.reset_smoothing()
			await _steps(30, false)
			await _steps(20)
			# Il arrive en marchant : elle s'enterre.
			var from: Vector2 = main.player.position
			var to: Vector2 = home + Vector2(70, 12)
			for i in 50:
				_put(from.lerp(to, (i + 1) / 50.0))
				await _steps(1)
			# Immobile à côté : elle ressort et file vers la racine creuse.
			await _steps(60 * 3 + 30)
			await _steps(60 * 3)
		"bosquet":
			var b = _find("racine_bosquet")
			_put(b.position + Vector2(40, 210))
			await _steps(30, false)
			await _steps(30)
			for i in 4:
				var foot: Vector2 = b.position + b.feet[i]
				for j in 4:
					main.ground.paint(foot + Vector2.from_angle(j * 1.7) * 20.0, 70.0, 0.3)
					main.flora.add_flower(foot + Vector2.from_angle(j * 1.7 + 0.4) * 30.0)
				await _steps(50)
			await _steps(60 * 3)
	print("CURIOSITES film : %d images dans %s" % [_n, out])
	quit(0)
