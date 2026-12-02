## Test du socle des arènes de gardien d'étage (jalon 15, vague 2, etage_arene.gd) : arènes créées depuis
## etages.json › gardiens_cfg, réveil à l'entrée de la chambre, mur de racines, mort du héros (rendormi,
## renaissance au pied du puits, objets d'arène effacés), victoire (drapeau etage<n>_<id>, signal
## Etages.guardian_defeated), ordre « apres », relocate, arènes retirées à la remontée.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/etage_arene_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var etages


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
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	# Deux gardiens d'essai (le socle BossBase, sans attaque) à l'étage II : B attend A.
	var e2: Dictionary = etages._data["etages"]["2"]
	e2["gardiens_cfg"] = {
		"essai_a": {"script": "res://scripts/boss_base.gd", "nom": "Essai A", "chambre": "ronce",
			"phases": ["un", "deux", "trois"]},
		"essai_b": {"script": "res://scripts/boss_base.gd", "nom": "Essai B", "chambre": "vent",
			"rayon": 260.0, "apres": ["essai_a"]},
	}
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	game.flags[etages.WELL_OPEN] = true
	m.etage_map.go_to(2)
	await _frames(2)
	print("Arènes de l'étage II")
	check(m.etage_map.arenas.size() == 2, "une arène par gardien décrit")
	var a = m.etage_map.arena_of("essai_a")
	var b = m.etage_map.arena_of("essai_b")
	check(a != null and a.center == m.etage_map.room("ronce")["pos"], "l'arène A est au centre de sa chambre")
	check(b != null and is_equal_approx(b.max_radius, 260.0), "le rayon de gardiens_cfg est repris")
	check(a.flag == "etage2_essai_a" and a.state == "ouverte", "drapeau etage<n>_<id>, arène ouverte")
	check(not etages.requirements(2).has("essai_a"), "gardiens_cfg seul ne bloque pas l'étage (ids de « gardiens » à part)")

	print("Ordre « apres »")
	m.player.position = b.center
	await _frames(5)
	check(b.state == "ouverte" and not m.in_boss_fight(), "B dort tant que A n'est pas vaincu")

	print("Réveil, mort du héros")
	var resets := []
	a.reset.connect(func(won): resets.append(won))
	m.player.position = a.center + Vector2(40.0, 0.0)
	await _frames(5)
	check(a.in_combat() and is_instance_valid(a.boss), "entrer dans la chambre réveille le gardien")
	check(m.active_arena() == a, "main.active_arena voit l'arène d'étage")
	var prop := Node2D.new()
	a.props.add_child(prop)
	await _frames(40)
	m.player.position = a.center + Vector2(a.radius + 200.0, 0.0)
	await _frames(2)
	check(m.player.position.distance_to(a.center) < a.radius, "le mur de racines tient le héros")
	m.player_died()
	await _frames(5)
	check(a.state == "ouverte" and resets == [false], "le héros tombe : le gardien se rendort (reset perdu)")
	check(not is_instance_valid(prop) or prop.is_queued_for_deletion(), "les objets d'arène sont effacés")
	check(m.player.position.distance_to(m.etage_map.landing()) < 60.0, "renaissance au pied du puits de l'étage")
	check(m.in_etage(), "toujours dans l'étage")

	print("Victoire")
	var won := []
	etages.guardian_defeated.connect(func(n, id): won.append([n, id]))
	m.player.position = a.center + Vector2(40.0, 0.0)
	await _frames(5)
	check(a.in_combat(), "le combat repart")
	for i in 400:
		if not is_instance_valid(a.boss) or a.state == "vaincue":
			break
		if a.boss.intro <= 0.0 and not a.boss.dead:
			a.boss.take_damage(a.boss.hp + 10.0, false)
		await physics_frame
	await _frames(5)
	check(a.state == "vaincue" and bool(game.flags.get("etage2_essai_a", false)), "vaincu : drapeau posé")
	check(won == [[2, "essai_a"]], "signal Etages.guardian_defeated(2, essai_a)")
	check(resets.back() == true, "reset gagné")
	# La mort de A se joue jusqu'au bout (death_time) avant d'aller réveiller B.
	await _frames(150)
	m.player.position = b.center
	await _frames(5)
	check(b.in_combat(), "B s'éveille une fois A vaincu")
	var to: Vector2 = b.center + Vector2(300.0, 0.0)
	b.relocate(to, 200.0)
	check(b.center == to and is_equal_approx(b.radius, 200.0), "relocate déplace l'arène")
	m.player_died()
	await _frames(3)
	check(b.state == "ouverte" and not is_instance_valid(b.boss), "B se rendort aussi")

	print("Remontée")
	m.etage_map.go_to(0)
	await _frames(3)
	check(m.etage_map.arenas.is_empty(), "les arènes partent avec l'étage")
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
