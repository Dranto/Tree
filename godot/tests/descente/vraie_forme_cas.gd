## Banc commun des tests de vraies formes (jalon 15, vague 2) : monte l'étage, réveille le gardien, le
## mène par ses cinq phases (le héros intouchable, des coups réguliers), suit l'arène si elle change de
## salle, et rend ce qui s'est passé (phases vues, frappes, batterie, attaques, drapeau).
extends RefCounted


## Joue le combat du gardien « id » de l'étage n ; « per_phase » : secondes de combat par phase.
static func play(tree: SceneTree, n: int, id: String, per_phase := 14.0, watch := Callable()) -> Dictionary:
	var game = tree.root.get_node("Game")
	var etages = tree.root.get_node("Etages")
	var m = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(m)
	m.autosave_enabled = false
	for i in 3:
		await tree.physics_frame
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	game.flags[etages.WELL_OPEN] = true
	m.etage_map.go_to(n)
	for i in 3:
		await tree.physics_frame
	var out := {"main": m, "phases": [], "kinds": {}, "travels": 0, "flag": false, "on_beat": 0, "off_beat": 0}
	var a = m.etage_map.arena_of(id)
	out["arena"] = a
	if a == null:
		return out
	m.player.position = a.center + Vector2(0, 60)
	for i in 10:
		await tree.physics_frame
	out["started"] = a.in_combat()
	var b = a.boss
	out["boss"] = b
	var frames := 0
	var limit := 60 * 60 * 8
	var last_phase := 0
	var phase_frames := 0
	var seen_strikes := 0
	var was_travelling := false
	# Seuls les coups du banc comptent (le héros frappe tout seul ce qui est proche).
	var hp_left: float = b.max_hp if b != null else 0.0
	while frames < limit and is_instance_valid(b) and not b.dead:
		frames += 1
		phase_frames += 1
		if b.hp > hp_left:
			hp_left = b.hp
		b.hp = hp_left
		m.player.invuln = 1.0
		m.player.hp = game.stats["max_hp"]
		if a.travelling:
			if not was_travelling:
				out["travels"] += 1
			m.player.position = m.player.position.move_toward(a.center, 9.0)
		was_travelling = a.travelling
		if b.phase != last_phase:
			last_phase = b.phase
			out["phases"].append(b.phase)
			phase_frames = 0
		if b.attack != "":
			out["kinds"][b.attack] = true
		if watch.is_valid():
			watch.call(b, a)
		if OS.has_environment("DEBUG_VF") and frames % 60 == 0:
			print("t=%d beats=%.2f phase=%d attack=%s stage=%s strike=%.2f end=%.2f origin=%.2f intro=%.2f trans=%.2f" % [frames / 60, b.beats_now(), b.phase, b.attack, b.stage, b.strike_at, b.end_at, b.origin, b.intro, b.transition])
		while seen_strikes < b.strikes.size():
			var s: float = b.strikes[seen_strikes]
			seen_strikes += 1
			var off := absf(s - roundf(s))
			if off < 0.06:
				out["on_beat"] += 1
			else:
				out["off_beat"] += 1
		# Chaque phase joue toute sa partition une fois, puis le héros la fait tomber en per_phase / 2 s.
		var sc: Dictionary = b.get_script().get_script_constant_map().get("SCORE", {})
		var loop_len: float = 16.0 * (sc[b.phase] as Array).size() if sc.has(b.phase) else 0.0
		var played: bool = b.origin >= 0.0 and b.beats_now() > b.origin + loop_len
		if b.intro <= 0.0 and b.transition <= 0.0 and not a.travelling and played:
			b.take_damage(b.max_hp * 0.2 / (per_phase * 60.0 * 0.5), false, true)
			hp_left = b.hp
		await tree.physics_frame
	for i in 20:
		await tree.physics_frame
	out["frames"] = frames
	out["flag"] = bool(game.flags.get(etages.flag(n, id), false))
	out["state"] = a.state
	return out
