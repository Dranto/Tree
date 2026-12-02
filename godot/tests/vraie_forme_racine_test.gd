## Test de la Racine de la Flétrissure (jalon 15 V4, vraie_forme_racine.gd) : sa chambre au fond, réveil, cinq phases sur son morceau, chaque attaque jouée, lois mêlées, victoire et vraie fin due.
##   - le fond a sa chambre au nord du puits, et l'arène de la Racine y est posée (etages.json › 4) ;
##   - entrer dans la chambre la réveille, calée sur son morceau (racine_fletrissure.json, 5 phases) ;
##   - chaque phase joue sa partition (aucun coup sauté, chaque frappe sur un coup), toutes ses
##     attaques passent, la batterie attaque, et la charge monte d'une phase à l'autre ;
##   - un bras de plus s'éveille à chaque phase ; les lois des étages (nuit, haies, nappe) se posent par phase et partent
##     à la fin du combat ;
##   - vaincue : etage4_racine, le fond est fait (Etages.done(4), fond_vaincu), la fin est due.
## Sans son : la même grille sur le temps du jeu (boss_sync.gd).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/vraie_forme_racine_test.gd
## Ne lit ni n'écrit la sauvegarde.
extends SceneTree

const BossTrack = preload("res://scripts/boss_track.gd")
## Chargé à l'exécution (le script du boss lit des autoloads).
var Boss

var failures := 0
var main


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _steps(n: int) -> void:
	for i in n:
		await physics_frame


func _until(cond: Callable, limit := 900) -> bool:
	for i in limit:
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _run() -> void:
	Boss = load("res://scripts/vraie_forme_racine.gd")
	var game = root.get_node("Game")
	var etages = root.get_node("Etages")
	print("Morceau")
	var d := BossTrack.track_data("racine_fletrissure")
	check(not d.is_empty() and float(d["bpm"]) == 180.0, "racine_fletrissure.json : 180 BPM")
	for s in ["boucle_1", "boucle_2", "boucle_3", "boucle_4", "boucle_5", "drop_1", "drop_2", "drop_3", "drop_4"]:
		check(d.get("sections", {}).has(s), "section %s" % s)
	print("Partition (sur le papier)")
	_check_score_spacing()

	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _steps(3)
	for e in main.enemies:
		e.queue_free()
	main.spawn_paused = true
	etages.override_active = true
	game.flags[etages.WELL_OPEN] = true
	for n in [1, 2, 3]:
		for id in etages.requirements(n):
			game.flags[etages.flag(n, str(id))] = true
	game.etage_max = 4
	main.etage_map.go_to(4)
	await _steps(3)
	print("Le fond")
	var room: Dictionary = main.etage_map.room("racine")
	check(not room.is_empty() and room["pos"].y < main.etage_map.ORIGIN.y, "une chambre au nord du puits")
	var arena = main.etage_map.arena_of("racine")
	check(arena != null and arena.center == room["pos"], "l'arène de la Racine y est posée")
	check(etages.requirements(4).has("racine") and not etages.done(4), "le fond attend la Racine")
	if arena == null:
		_end()
		return
	var p = main.player
	p.position = arena.center + Vector2(0, arena.max_radius - 120.0)
	p.hp = 1.0e6
	p.invuln = 1.0e6
	await _steps(4)
	var boss = arena.boss
	check(is_instance_valid(boss) and boss.sync != null, "elle s'éveille, calée sur son morceau")
	if not is_instance_valid(boss):
		_end()
		return
	check(boss.position == arena.center + Boss.OFFSET, "le pivot se tient au nord du centre")
	check(boss.phase_limits.size() == 4, "cinq phases")
	var sync = boss.sync
	check(await _until(func(): return not boss.music_waiting(), int(12.0 * sync.bar * 60.0)), "le combat part sur le drop")
	var weights := {}
	for ph in [1, 2, 3, 4, 5]:
		if ph > 1:
			boss.hp = boss.max_hp * (float(boss.phase_limits[ph - 2]) - 0.02)
			check(await _until(func(): return boss.phase == ph, 600), "phase %d" % ph)
			check(await _until(func(): return not boss.music_waiting(), int(6.0 * sync.bar * 60.0)), "phase %d : reprise après le drop" % ph)
		var awake := 0
		for i in 6:
			if boss.arm_awake(i):
				awake += 1
		check(awake == Boss.AWAKE[ph].size(), "phase %d : %d bras éveillés" % [ph, awake])
		if boss.laws != null:
			var on: Array = boss.laws.on.duplicate()
			var want: Array = Boss.fond_law_for(ph).duplicate()
			on.sort()
			want.sort()
			check(on == want, "phase %d : lois %s" % [ph, Boss.fond_law_for(ph)])
			if "nuit" in want:
				check(load("res://scripts/etage_nuit.gd").active(), "phase %d : la nuit tombe sur le fond" % ph)
			var mar = load("res://scripts/etage_maree.gd")
			if "maree" in want:
				await _steps(2)
				check(mar.law() != null and mar.law().get_parent() == main.etage_map, "phase %d : la nappe monte au fond" % ph)
			else:
				check(mar.law() == null, "phase %d : pas de nappe" % ph)
			if "murs" in want:
				await _steps(40)
				var up: int = boss.laws.walls_up.count(true)
				check(up == (2 if ph >= 5 else 3), "phase %d : %d haies de racines levées" % [ph, up])
				var lifted := 0
				for i in boss.laws.walls_k.size():
					if boss.laws.walls_k[i] >= 1.0:
						lifted = i
						break
				var sg: Dictionary = boss.laws.wall_seg(lifted)
				main.player.position = sg["a"].lerp(sg["b"], 0.5)
				await _steps(2)
				var q := Geometry2D.get_closest_point_to_segment(main.player.position, sg["a"], sg["b"])
				check(main.player.position.distance_to(q) >= boss.laws.WALLS["half"], "phase %d : une haie repousse le héros" % ph)
				main.player.position = arena.center + Vector2(0, arena.max_radius * 0.5)
		await _play_phase(boss, ph, weights)
	for ph in weights:
		if weights.has(ph - 1):
			check(weights[ph] > weights[ph - 1], "phase %d plus chargée que la phase %d (%.2f > %.2f par temps)" % [ph, ph - 1, weights[ph], weights[ph - 1]])
	print("Victoire")
	var laws = boss.laws
	boss.take_damage(boss.max_hp * 4.0, false)
	await _steps(3)
	check(boss.dead and arena.state == "vaincue", "vaincue")
	check(laws == null or laws.on.is_empty(), "les lois des étages partent avec elle")
	await _steps(2)
	check(not load("res://scripts/etage_nuit.gd").active(), "la nuit se lève")
	check(load("res://scripts/etage_maree.gd").law() == null, "la nappe se retire")
	check(bool(game.flags.get(etages.flag(4, "racine"), false)) and etages.done(4), "etage4_racine : le fond est fait")
	await _steps(3)
	check(bool(game.flags.get(etages.FOND_WON, false)), "fond_vaincu : la vraie fin est due")
	_end()


func _end() -> void:
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


## Sur le papier : dans chaque phrase, une attaque qui dure finit au moins deux temps avant le coup
## suivant (annonce comprise), sinon boss_score.gd la sauterait.
func _check_score_spacing() -> void:
	var dur := {"poings": float(Boss.POINGS_MORE - 1) + Boss.POINGS["lead"], "balayage": Boss.BALAYAGE_BEATS, "siphon": Boss.SIPHON_BEATS}
	for ph in Boss.SCORE:
		var hits: Array = []
		var phrases: Array = Boss.SCORE[ph]["phrases"]
		for i in phrases.size():
			for h in phrases[i]["coups"]:
				hits.append([i * 16.0 + float(h[0]), str(h[1])])
		var bad: Array = []
		var total := phrases.size() * 16.0
		for i in hits.size():
			var h: Array = hits[i]
			var nx: Array = hits[(i + 1) % hits.size()]
			var next_at: float = nx[0] + (total if i + 1 >= hits.size() else 0.0)
			var extra := 1.0 if ph >= 5 and h[1] == "poings" else 0.0
			var end: float = h[0] + float(dur.get(h[1], 0.0)) + extra
			if next_at - end < 2.0:
				bad.append("%s@%d" % [h[1], h[0]])
		check(bad.is_empty(), "phase %d : chaque attaque finit deux temps avant la suivante %s" % [ph, bad])


## Joue deux phrases de la phase : chaque frappe sur la partition, aucun coup sauté, ses attaques passent.
func _play_phase(boss, ph: int, weights: Dictionary) -> void:
	var sync = boss.sync
	var sc = boss.score
	check(await _until(func(): return sc.phase == ph and sc.origin >= 0.0, 600),  "phase %d : la partition mène le combat" % ph)
	if sc.phase != ph:
		return
	weights[ph] = sc.weight()
	var skipped0: int = sc.skipped
	var drums0: Dictionary = sc.drums_played.duplicate()
	var off: Array = []
	var seen := {}
	var was: String = boss.stage
	var phrases: int = (Boss.SCORE[ph]["phrases"] as Array).size()
	var frames := int(4.0 * (phrases + 1) * sync.bar * 60.0) + 30
	var keep: float = boss.hp
	for i in frames:
		main.player.hp = 1.0e6
		boss.hp = maxf(boss.hp, keep)
		if boss.phase != ph:
			break
		if boss.stage == "frappe" and was == "annonce":
			var local := fposmod(boss.beats_now() - sc.origin, sc.length)
			if not sc.hits.any(func(h): return absf(h["beat"] - local) < 0.1 or absf(h["beat"] - local + sc.length) < 0.1):
				off.append(snappedf(local, 0.01))
		if boss.attack != "":
			seen[boss.attack] = true
		if boss.strike_flash >= 0.0:
			seen[boss.flash_kind] = true
		was = boss.stage
		await physics_frame
	check(off.is_empty() and sc.skipped == skipped0, "phase %d : chaque frappe sur un coup, aucun sauté (hors partition : %s, sautés : %d)" % [ph, off, sc.skipped - skipped0])
	var want := {}
	for phrase in Boss.SCORE[ph]["phrases"]:
		for h in phrase["coups"]:
			want[str(h[1])] = true
	var missing := want.keys().filter(func(k): return not seen.has(k))
	check(missing.is_empty(), "phase %d : toutes ses attaques passent (%s)" % [ph, ", ".join(want.keys())] + ("" if missing.is_empty() else " — manquent %s" % [missing]))
	var played := {}
	for k in sc.drums_played:
		played[k] = int(sc.drums_played[k]) - int(drums0.get(k, 0))
	check(played.get("pouls", 0) + played.get("onde", 0) > 0, "phase %d : la batterie attaque (%s)" % [ph, played])
