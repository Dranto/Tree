## Test du rejeu de la Mère-Ronce (jalon Vitrine, lot R) : la pierre de rejeu n'agit qu'une fois le boss
## vaincu, relance le combat, et ni la victoire ni la défaite ne touchent à la partie (drapeaux, points,
## sève, niveau, compteurs, sauvegarde), hors la note en pétales du meilleur rejeu (replay_score_test). Joué dans le jeu complet, puis dans la démo.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/replay_test.gd
## Ne lit ni n'écrit la sauvegarde par défaut.
extends SceneTree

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


## Ce que le rejeu ne doit pas changer.
func _snapshot(game) -> Dictionary:
	return {"flags": game.flags.duplicate(true), "points": game.points, "xp": game.xp, "level": game.level,
		"kills": game.kills, "inventory": game.graft_inventory.duplicate(true), "deaths": main.deaths,
		"allocated": game.allocated.size(), "ground": main.orbs_layer.get_child_count()}


## Attente où rien ne doit naître : plusieurs systèmes relèvent `spawn_paused` après la victoire (fin du
## grand moment, fin du rejeu), et sous charge un Flétri né pendant une longue attente est tué par le héros
## (kills, sève) et fausse les instantanés. On referme donc les naissances à chaque image.
func _steps_quiet(n: int) -> void:
	for i in n:
		_quiet()
		await physics_frame


## Pas de Flétri ordinaire pendant la mesure : un seul tué par le héros fausserait le compte.
func _quiet() -> void:
	for e in main.enemies:
		if is_instance_valid(e) and not e.dead:
			e.dead = true
			e.queue_free()
	main.enemies.clear()
	main.spawn_paused = true
	for o in main.orbs_layer.get_children():
		o.queue_free()


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a["flags"] == b["flags"] and a["points"] == b["points"] and is_equal_approx(a["xp"], b["xp"]) \
		and a["level"] == b["level"] and a["kills"] == b["kills"] and a["inventory"] == b["inventory"] \
		and a["deaths"] == b["deaths"] and a["allocated"] == b["allocated"]


func _run() -> void:
	var game = root.get_node("Game")
	var demo = load("res://scripts/demo.gd")
	for mode in [0, 1]:
		demo.forced = mode
		print("Partie " + ("complète" if mode == 0 else "de démo"))
		game.reset()
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		main.autosave_enabled = false
		await _steps(3)
		var arena = main.arena
		var stone = main.replay_stones[0] if main.replay_stones.size() > 0 else null
		check(stone != null and stone.arena == arena, "une pierre de rejeu est posée pour l'arène")
		if stone == null:
			main.queue_free()
			continue
		# Le sanctuaire de la région le plus proche de l'arène.
		var sanct = null
		for sc in main.sanctuaries:
			if sc.region == arena.region and (sanct == null or sc.position.distance_to(arena.center) < sanct.position.distance_to(arena.center)):
				sanct = sc
		print("   pierre à %.0f px du sanctuaire" % stone.position.distance_to(sanct.position))
		check(sanct != null and stone.position.distance_to(sanct.position) < 260.0 and stone.position.distance_to(sanct.position) > 60.0, "elle est à côté du sanctuaire voisin de l'arène")

		print("Avant la victoire")
		main.player.position = stone.position
		main.player.hp = 1.0e6
		await _steps(180)
		check(not stone.visible and arena.state == "fermee" and not game.replay, "boss pas vaincu : la pierre dort, rien ne se lance")

		print("Boss vaincu")
		game.flags[main.heart.flag] = true
		game.flags[arena.flag] = true
		root.get_node("Objectives").mark_ending_seen(arena.region)   # la reverdie n'a pas lieu pendant la mesure
		game.flags["renaissance"] = "lisiere"
		game.flags["sanctuaire_lisiere"] = true
		main.player.position = stone.position + Vector2(400, 0)
		await _steps(120)   # le temps que les objectifs et le monde réagissent aux drapeaux posés
		check(arena.state == "vaincue" and stone.visible, "arène vaincue : la pierre s'éveille")
		_quiet()
		await _steps(2)
		var before := _snapshot(game)
		print("   (avant : ", before["flags"].keys().size(), " drapeaux)")
		var level_before: int = game.level

		print("Rejeu gagné")
		main.player.position = stone.position
		main.player.hp = 1.0e6
		await _steps(int(60.0 * stone.REPLAY_HOLD) + 30)
		check(arena.state == "combat" and arena.replaying and game.replay, "tenir dans le cercle relance le combat")
		check(main.player.position.distance_to(arena.center) < arena.max_radius, "le héros est dans l'arène")
		check(arena.boss.hp == arena.boss.max_hp and arena.boss.phase == 1, "la Mère-Ronce a toute sa vie")
		await _steps(120)
		check(arena.replay_time > 1.5 and arena.bar.visible, "la durée court, la barre est affichée")
		var boss = arena.boss
		game.add_xp(500.0)
		check(is_equal_approx(game.xp, before["xp"]) and game.level == level_before, "pendant le rejeu, la sève ne s'ajoute pas")
		# Un coup du boss pendant le rejeu ne coûte pas de sève non plus (vu en CI sous charge : la Mère-Ronce
		# touchait le héros et vidait sa sève).
		game.xp = maxf(game.xp, 1.0)
		var xp_hit: float = game.xp
		main.player.invuln = 0.0
		main.player.hp = game.stats["max_hp"]
		main.player.take_hit(game.stats["max_hp"] * 0.3, boss)
		check(is_equal_approx(game.xp, xp_hit), "pendant le rejeu, un coup reçu ne coûte pas de sève")
		game.xp = before["xp"]
		main.player.hp = 1.0e6
		main.player.hp = 1.0e6
		await _until(func(): return not boss.music_waiting(), 600)
		boss.take_damage(boss.max_hp + 1.0, false)
		await _steps(5)
		check(boss.dead and arena.state == "vaincue" and not arena.replaying and not game.replay, "boss vaincu : l'arène redevient vaincue, le rejeu est fini")
		check(arena.replay_last > 1.5 and not main.spawn_paused, "la durée est gardée pour la pierre, les naissances reprennent")
		# Les naissances ont repris : les suspendre aussitôt, sinon un Flétri né pendant l'attente est tué par le
		# héros (kills, sève) et fausse l'instantané (échec vu en CI sous charge, comme dans « Rejeu perdu »).
		await _steps_quiet(60)
		_quiet()
		var after := _snapshot(game)
		# Seule trace permise : la note en pétales du meilleur rejeu (replay_score.gd), mise à part.
		check(after["flags"].has("rejeu_petales_ronce"), "la note du rejeu est gardée dans son drapeau")
		after["flags"].erase("rejeu_petales_ronce")
		for k in before:
			if str(before[k]) != str(after[k]):
				print("   diff ", k, " : ", before[k], " -> ", after[k])
		check(_same(before, after), "la victoire ne touche à rien d'autre : drapeaux, points, sève, niveau, morts, greffes")
		check(after["ground"] == before["ground"], "aucune greffe ni orbe de sève au sol")
		check(stone.visible, "la pierre reste utilisable")

		print("Rejeu perdu")
		# Le grand moment de la mort du boss (moments.gd : concentration, explosion, fondu) ralentit le
		# jeu quelques secondes réelles : le laisser finir avant de compter le temps de la pierre.
		# Les naissances ont repris à la victoire : sans les suspendre ici, sous charge (attente longue) un
		# Flétri naît, le héros le tue (kills, sève) et l'instantané « avant » ne vaut plus (échec vu en CI).
		_quiet()
		await _until(func(): _quiet(); return not main.moments.in_slowmo() and not main.moments.in_gather() and not main.moments.in_impact_frame(), 900)
		main.player.position = stone.position
		main.player.hp = 1.0e6
		_quiet()
		await _steps(int(60.0 * stone.REPLAY_HOLD) + 30)
		check(arena.state == "combat" and game.replay, "second rejeu lancé")
		# Référence de la défaite : l'état à l'instant où le rejeu commence. Pendant les 2 s de maintien
		# sur la pierre (avant le rejeu), des Flétris peuvent naître et tomber sous l'attaque du héros
		# (kills, sève) : sous charge cela fausse un instantané pris plus tôt. Ce n'est pas le rejeu.
		# Les orbes nées de ces kills d'avant le rejeu sont ramassées ensuite par le héros (sève) : les retirer.
		for o in main.orbs_layer.get_children():
			o.queue_free()
		await _steps(2)
		var start_snap := _snapshot(game)
		main.player.invuln = 0.0
		main.player.hp = 1.0
		main.player.take_hit(1.0e5, null)
		await _steps(5)
		check(arena.state == "vaincue" and not game.replay and not arena.replaying, "tomber arrête le rejeu")
		check(main.player.position.distance_to(arena.replay_from) < 10.0 and main.player.hp > 1.0, "le héros revient à la pierre avec toute sa vie")
		check(not arena.bar.visible and not main.spawn_paused and arena.radius == arena.max_radius, "barre cachée, arène à sa taille")
		await _steps_quiet(30)   # les naissances ont repris : voir _steps_quiet
		var lost_snap := _snapshot(game)
		for k in start_snap:
			if str(start_snap[k]) != str(lost_snap[k]):
				print("   diff ", k, " : ", start_snap[k], " -> ", lost_snap[k])
		check(_same(start_snap, lost_snap), "la défaite ne coûte rien : ni sève lâchée, ni mort comptée, ni drapeau")
		check(not game.flags.has("seve_perdue"), "pas de sève perdue au sol")

		print("Sauvegarde")
		main.autosave_enabled = true
		game.replay = true
		var stamp: int = FileAccess.get_modified_time("user://save.json") if FileAccess.file_exists("user://save.json") else 0
		main.save_game()
		check((FileAccess.get_modified_time("user://save.json") if FileAccess.file_exists("user://save.json") else 0) == stamp, "pendant un rejeu, rien n'est sauvegardé")
		game.replay = false
		main.autosave_enabled = false
		main.queue_free()
		await _steps(3)
	demo.forced = -1
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
