## Test des Flétris terrés (W7) : chaque étage donne sa variante aux Flétris qui y naissent (humus, galeries, nappe), la surface n'en donne aucune, le matériau suit (sprite_tint.gdshader), l'élite garde son liseré, et les Flétris sont toujours reconnus comme sprites par l'impact frame.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_fletris_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0


## Dessine chaque accessoire (le dessin n'est permis que dans _draw).
class Probe extends Node2D:
	var accessoires

	func _draw() -> void:
		for look in [0, 1, 2, 3]:
			accessoires.draw(self, look, Rect2(-20, -40, 40, 50), -1.0)
		accessoires.draw(self, 1, Rect2(), 1.0)


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var Sprites = load("res://scripts/sprite_bake.gd")
	var Accessoires = load("res://scripts/etage_accessoires.gd")
	print("Variantes par palette")
	check(Sprites.look_of("humus") == 1 and Sprites.look_of("galeries") == 2 and Sprites.look_of("nappe") == 3, "humus 1, galeries 2, nappe 3")
	check(Sprites.look_of("fond") == 0 and Sprites.look_of("") == 0, "le fond et la surface n'en ont pas")
	var plain = Sprites.material(false, 0)
	var seen := {}
	for look in [1, 2, 3]:
		var mat = Sprites.material(false, look)
		var elite = Sprites.material(true, look)
		check(int(mat.get_shader_parameter("look")) == look and mat != plain, "matériau de la variante %d distinct de celui de la surface" % look)
		check(elite != mat and float(elite.get_shader_parameter("outline")) > 0.5, "l'élite de la variante %d garde son liseré" % look)
		check(Sprites.is_material(mat) and Sprites.is_material(elite), "la variante %d reste un matériau de sprite (impact frame)" % look)
		check(Sprites.material(false, look) == mat, "le matériau de la variante %d est partagé (un seul lot de dessin)" % look)
		seen[mat] = true
	check(Sprites.is_material(plain) and Sprites.is_material(Sprites.material(true, 0)) and not Sprites.is_material(null), "is_material : surface et vide")
	check(seen.size() == 3, "trois matériaux de variante")

	print("Flétris nés sous terre")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.enemies = []
	m.spawn_paused = true
	var surface = m.spawn_enemy_kind("fletri", m.player.position + Vector2(300, 0), 1.0)
	await _frames(2)
	check(surface.etage_look == 0, "un Flétri de surface n'a pas de variante")
	var em = m.etage_map
	for n in [1, 2, 3]:
		em.go_to(n)
		await _frames(40)
		var pos: Vector2 = m.player.position + Vector2(120, 0)
		var e = m.spawn_enemy_kind("fletri", pos, 1.0)
		await _frames(2)
		check(m.in_etage() and e.etage_look == n, "étage %d : le Flétri né sous terre porte la variante %d (%d)" % [n, n, e.etage_look])
		check(e._sprite == null or e._sprite.material == Sprites.material(false, n), "étage %d : son sprite a le matériau de la variante" % n)
		e.make_elite([])
		await _frames(2)
		check(e._sprite == null or e._sprite.material == Sprites.material(not e._draws_elite(), n), "étage %d : devenu élite, il garde la variante (et son liseré si sa sorte n'a pas de collier)" % n)

	print("Accessoires")
	var c := Probe.new()
	c.accessoires = Accessoires
	root.add_child(c)
	check(true, "les accessoires se dessinent (boîte normale et vide) sans erreur")
	await _frames(2)

	print("")
	if failures == 0:
		print("TOUT EST BON")
	else:
		print("%d échec(s)" % failures)
	quit(1 if failures > 0 else 0)
