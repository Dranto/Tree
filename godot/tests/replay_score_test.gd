## Test de la note des rejeux (points forts P4, scripts/replay_score.gd) : calcul des pétales, meilleur
## rejeu gardé dans un drapeau (sauvegardé, gardé au cycle suivant), pierres de rejeu des six gardiens de
## surface, et pour chacun un rejeu gagné qui note, garde la note et donne « Sans fausse note » à cinq
## pétales (faux Steam). Le rejeu perdu ne note rien.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/replay_score_test.gd
## Écrit la sauvegarde dans user:// : tools/unit-tests.sh l'isole dans son propre dossier.
extends SceneTree

const ReplayScore = preload("res://scripts/replay_score.gd")
const SteamFake = preload("res://tests/steam_fake.gd")

const GARDIENS := ["ronce", "spore", "vent", "seve", "aube", "racine"]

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


## Pas de Flétri ordinaire pendant la mesure (le boss, qui est aussi dans main.enemies, reste).
func _quiet() -> void:
	var keep: Array = []
	var bosses: Array = main.arenas.values().map(func(a): return a.boss)
	for e in main.enemies:
		if is_instance_valid(e) and e in bosses:
			keep.append(e)
		elif is_instance_valid(e) and not e.dead:
			e.dead = true
			e.queue_free()
	main.enemies.clear()
	main.enemies.append_array(keep)
	main.spawn_paused = true


func _run() -> void:
	_calcul()
	await _jeu()
	print("ÉCHECS : %d" % failures)
	quit(1 if failures > 0 else 0)


func _calcul() -> void:
	print("Calcul des pétales")
	var cfg := {"per_minute": 6.0, "dodge_min": 6, "dodge_share": 0.75, "hits_few": 4}
	var parfait := {"seconds": 120.0, "beat_dodges": 16, "beat_skills": 0, "dashes": 18, "hits": 0}
	check(ReplayScore.petals(parfait, true, cfg) == 5, "victoire, 8 gestes en mesure à la minute, 16 esquives sur 18 en mesure, aucun coup : 5 pétales")
	check(ReplayScore.petals(parfait, false, cfg) == 0, "une défaite ne note rien")
	check(ReplayScore.petals({"seconds": 120.0, "hits": 9}, true, cfg) == 1, "victoire seule, sans geste en mesure, 9 coups : 1 pétale")
	check(ReplayScore.petals({"seconds": 120.0, "beat_dodges": 6, "beat_skills": 6, "dashes": 20, "hits": 3}, true, cfg) == 3,
		"12 gestes en 2 min (assez), 6 esquives sur 20 en mesure (trop peu), 3 coups : 3 pétales")
	check(ReplayScore.petals({"seconds": 60.0, "beat_dodges": 5, "dashes": 5, "hits": 1}, true, cfg) == 2,
		"5 esquives seulement (moins que dodge_min, et 5 gestes à la minute) , 1 coup : 2 pétales")
	check(ReplayScore.petals({"seconds": 60.0, "beat_skills": 6, "hits": 0}, true, cfg) == 4, "les compétences en mesure comptent dans les gestes à la minute")
	var d := ReplayScore.delta({"beat_dodges": 3, "beat_skills": 1, "dashes": 10, "hits": 2}, {"beat_dodges": 7, "beat_skills": 1, "dashes": 15, "hits": 2}, 42.0)
	check(d == {"seconds": 42.0, "beat_dodges": 4, "beat_skills": 0, "dashes": 5, "hits": 0}, "delta : ce qui s'est passé pendant le rejeu")
	check(ReplayScore.counters(null) == {"beat_dodges": 0, "beat_skills": 0, "dashes": 0, "hits": 0}, "counters sans héros : tout à 0")

	print("Meilleur rejeu")
	var flags := {}
	check(ReplayScore.best(flags, "ronce") == 0, "jamais rejoué : 0")
	check(ReplayScore.record(flags, "ronce", 3) and ReplayScore.best(flags, "ronce") == 3, "première note gardée")
	check(not ReplayScore.record(flags, "ronce", 2) and ReplayScore.best(flags, "ronce") == 3, "une note plus basse ne remplace pas la meilleure")
	check(ReplayScore.record(flags, "ronce", 5) and ReplayScore.best(flags, "ronce") == 5, "une meilleure note la remplace")
	check(ReplayScore.best({ReplayScore.flag("vent"): 4.0}, "vent") == 4, "relue d'une sauvegarde (nombre JSON) : 4")
	check(root.get_node("Cycles").kept_flags({ReplayScore.flag("vent"): 4, "vent_boss_vaincu": true}) == {ReplayScore.flag("vent"): 4}, "la note est gardée au cycle suivant, pas la victoire")


func _jeu() -> void:
	var game = root.get_node("Game")
	var bridge = root.get_node("SteamBridge")
	var save = root.get_node("SaveGame")
	var steam = SteamFake.new()
	bridge.attach(steam)
	game.reset()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _steps(3)
	print("Pierres de rejeu")
	var by_region := {}
	for s in main.replay_stones:
		by_region[s.arena.region] = s
	check(by_region.keys().size() == GARDIENS.size(), "une pierre par gardien de surface (%s)" % ", ".join(by_region.keys()))
	for r in GARDIENS:
		var stone = by_region.get(r)
		if stone == null:
			check(false, "%s : pierre posée" % r)
			continue
		var arena = stone.arena
		print(r)
		var sanct = null
		for sc in main.sanctuaries:
			if sc.region == r and (sanct == null or sc.position.distance_to(arena.center) < sanct.position.distance_to(arena.center)):
				sanct = sc
		var dist: float = stone.position.distance_to(sanct.position) if sanct != null else -1.0
		check(dist > 60.0 and dist < 260.0, "%s : pierre à côté du sanctuaire voisin de l'arène (%.0f px)" % [r, dist])
		game.flags[arena.heart.flag] = true
		for h in main.region_hearts.get(r, []):
			game.flags[h.flag] = true   # un Cœur voisin en siège bloque la pierre (can_replay)
		game.flags[arena.flag] = true
		root.get_node("Objectives").mark_ending_seen(r)
		main.player.position = stone.position + Vector2(400, 0)
		main.player.reset_physics_interpolation()
		await _steps(30)
		_quiet()
		check(arena.state == "vaincue" and arena.can_replay(), "%s : vaincue, la pierre peut relancer le combat" % r)
		arena.start_replay(stone.position + Vector2(0, 30))
		await _steps(5)
		check(arena.replaying and game.replay and arena.boss != null, "%s : rejeu lancé" % r)
		if arena.boss == null:
			continue
		# Un rejeu parfait : seize esquives en mesure sur dix-huit, aucun coup reçu.
		main.player.hp = 1.0e6
		main.player.beat_dodges += 16
		main.player.dashes += 18
		var boss = arena.boss
		await _until(func(): _quiet(); main.player.hp = 1.0e6; return not boss.has_method("music_waiting") or not boss.music_waiting(), 900)
		if boss.has_method("airborne"):
			await _until(func(): return not boss.airborne(), 900)
		boss.take_damage(boss.max_hp + 1.0, false)
		await _until(func(): return not arena.replaying, 300)
		check(not arena.replaying and not game.replay and arena.state == "vaincue", "%s : rejeu gagné et fini" % r)
		check(arena.replay_petals == 5 and ReplayScore.best(game.flags, r) == 5, "%s : cinq pétales, gardés dans le drapeau (%d)" % [r, arena.replay_petals])
		check(bridge.note_achievement(r) in steam.achievements, "%s : succès « Sans fausse note » (%s)" % [r, bridge.note_achievement(r)])
		await _until(func(): _quiet(); return not main.moments.in_slowmo() and not main.moments.in_gather() and not main.moments.in_impact_frame(), 900)

	print("Rejeu moins bon, rejeu perdu")
	var stone = by_region.get("ronce")
	if stone != null:
		var arena = stone.arena
		arena.start_replay(stone.position + Vector2(0, 30))
		await _steps(5)
		main.player.invuln = 0.0
		main.player.hp = 1.0e6
		var hits_before: int = main.player.hits
		main.player.take_hit(10.0, arena.boss)
		check(main.player.hits == hits_before + 1, "un coup reçu est compté")
		var boss = arena.boss
		await _until(func(): _quiet(); main.player.hp = 1.0e6; return not boss.music_waiting(), 900)
		boss.take_damage(boss.max_hp + 1.0, false)
		await _until(func(): return not arena.replaying, 300)
		check(arena.replay_petals < 5 and ReplayScore.best(game.flags, "ronce") == 5, "rejeu moins bon (%d pétales) : la meilleure note reste" % arena.replay_petals)
		await _until(func(): _quiet(); return not main.moments.in_slowmo() and not main.moments.in_gather() and not main.moments.in_impact_frame(), 900)
		game.flags.erase(ReplayScore.flag("ronce"))
		var shown: int = arena.replay_petals
		arena.start_replay(stone.position + Vector2(0, 30))
		await _steps(5)
		main.player.invuln = 0.0
		main.player.hp = 1.0
		main.player.take_hit(1.0e5, null)
		await _steps(5)
		check(not arena.replaying and ReplayScore.best(game.flags, "ronce") == 0 and arena.replay_petals == shown, "rejeu perdu : rien n'est noté")

	print("Sauvegarde")
	game.flags[ReplayScore.flag("aube")] = 4
	check(save.save_now(main), "la partie s'écrit")
	var data = JSON.parse_string(FileAccess.get_file_as_string(save.DEFAULT_PATH))
	var flags: Dictionary = data.get("game", {}).get("flags", {}) if data is Dictionary else {}
	check(ReplayScore.best(flags, "aube") == 4, "la note est écrite dans la sauvegarde, relue en nombre")
	bridge.attach(null)
	main.queue_free()
	await _steps(2)
