## Socle des tests des vraies formes (jalon 15, vague 2) : partie neuve à l'étage, entrée dans la chambre du gardien, cinq phases atteintes une à une sur la musique, puis la mort et son drapeau.
## Un test de gardien hérite de ce script, pose ETAGE et ID dans _setup_ids et ajoute ses contrôles
## dans _phase_checks(boss, phase) et _end_checks(boss).
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var etages
var m
var etage := 1
var id := ""
## Physiques (1/60 s) jouées dans chaque phase avant de passer à la suivante (16 temps = 12 s).
var frames_per_phase := 980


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
		_keep_alive()
		await physics_frame


## Le héros ne meurt pas pendant le test (on veut voir les cinq phases).
func _keep_alive() -> void:
	if m != null and is_instance_valid(m.player):
		m.player.hp = maxf(m.player.hp, 60.0)


func _setup_ids() -> void:
	pass


func _phase_checks(_b, _phase: int) -> void:
	pass


func _end_checks(_b) -> void:
	pass


func _run() -> void:
	_setup_ids()
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	game.flags[etages.WELL_OPEN] = true
	m.etage_map.go_to(etage)
	await _frames(3)
	var a = m.etage_map.arena_of(id)
	check(a != null, "arène de %s posée à l'étage %d" % [id, etage])
	if a == null:
		_finish()
		return
	m.player.position = a.center + Vector2(0.0, a.radius - 90.0)
	await _frames(5)
	check(a.in_combat() and is_instance_valid(a.boss), "entrer dans la chambre réveille le gardien")
	# Le héros reste planté là (il ne frappe pas de lui-même : la vie du boss ne bouge que par le test).
	m.player.set_physics_process(false)
	var b = a.boss
	check(b.has_method("beat_clock") and b.phase_limits.size() == 4, "le gardien est une vraie forme (cinq phases)")
	for i in 600:
		if b.intro <= 0.0:
			break
		await _frames(1)
	for ph in range(1, 6):
		if ph > 1:
			# Juste sous le seuil de la phase.
			var lim: float = float(b.phase_limits[ph - 2])
			var want: float = b.max_hp * (lim - 0.02)
			if b.hp > want:
				b.take_damage((b.hp - want) / _armor(b), false)
		for i in frames_per_phase:
			await _frames(1)
			if b.phase >= ph and b.transition <= 0.0 and i > frames_per_phase / 2 and b.phase == ph:
				pass
		print("    phase %d : coups %s, batterie %d, temps %.1f" % [b.phase, b.kinds_seen, b.drums_played, b.beat_clock()])
		check(b.phase == ph, "phase %d atteinte" % ph)
		check(b.drums_played > 0, "la batterie joue (phase %d)" % ph)
		await _phase_checks(b, ph)
	_end_checks(b)
	# Mort.
	for i in 300:
		if not is_instance_valid(b) or b.dead:
			break
		b.take_damage((b.hp + 10.0) / _armor(b), false)
		await _frames(1)
	await _frames(5)
	check(bool(game.flags.get(etages.flag(etage, id), false)), "vaincu : drapeau %s posé" % etages.flag(etage, id))
	check(a.state == "vaincue", "l'arène est vaincue")
	_finish()


## Part des coups de face que prend le boss (cuirasse du Mycélium).
func _armor(b) -> float:
	return 1.0 if b.get("HEART_ARMOR") == null or b.heart_exposed() else float(b.HEART_ARMOR)


func _finish() -> void:
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
