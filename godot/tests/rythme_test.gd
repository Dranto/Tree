## Rythme à l'image pendant les boss (jalon Vitrine V1, scripts/beat_pulse.gd) : pour chaque boss de
## région et pour la Flétrissure,
##   - en combat, le rythme est actif et suit la grille du boss (morceau fait main, ou couche « boss »
##     du code) : la pulsation est haute juste après chaque temps, basse entre deux temps ;
##   - la grosse caisse vient de la partition (un coup de batterie de la boucle), et le cadre bat ;
##   - « Réduire les effets » adoucit les pulsations et arrête le battement du cadre ;
##   - hors combat (boss parti), plus rien ne pulse.
## Sans son : la même grille sur le temps du jeu (boss_sync.gd).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/rythme_test.gd
## Ne lit ni n'écrit la sauvegarde.
extends SceneTree

const BeatPulse = preload("res://scripts/beat_pulse.gd")
const Regions = preload("res://scripts/regions.gd")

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
		await process_frame


func _until(cond: Callable, limit := 900) -> bool:
	for i in limit:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _steps(3)
	check(not BeatPulse.active() and BeatPulse.strength() == 0.0, "hors combat : rien ne pulse")
	var ids: Array = main.arenas.keys()
	ids.sort()
	for id in ids:
		await _fight(main.arenas[id], id)
	if main.get("finale") != null:
		await _fight(main.finale, "finale")
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _fight(arena, id: String) -> void:
	print("Boss : %s" % id)
	var settings = root.get_node("Settings")
	settings.reduce_effects = false
	arena.autotest_begin()
	var p = main.player
	p.hp = 1.0e6
	p.invuln = 1.0e6
	if not await _until(func():
		if arena.state != "combat":
			p.position = arena.center + Vector2(0, 120)
		return arena.state == "combat" and is_instance_valid(arena.boss), 1200):
		check(false, "%s : le combat commence" % id)
		return
	var boss = arena.boss
	boss.hp = boss.max_hp * 1000.0
	boss.max_hp = boss.hp
	check(await _until(func(): return (boss.sync == null or boss.on_music_grid()) and not boss.music_waiting(), 3000), "%s : le combat est lancé (sur la grille du morceau)" % id)
	await _steps(2)
	check(BeatPulse.active() and BeatPulse.region == id, "%s : le rythme suit ce boss" % id)
	var on_hand: bool = boss.sync != null
	check(absf(BeatPulse.beat_len - boss.beat_len()) < 0.001 if on_hand else absf(BeatPulse.beat_len - BeatPulse.LOOP_BEAT) < 0.001,
		"%s : un temps dure %.3f s (%s)" % [id, BeatPulse.beat_len, "morceau fait main" if on_hand else "couche boss du code"])
	if on_hand:
		check(absf(BeatPulse.beats - boss.beats_now()) < 0.1, "%s : même grille que le boss (%.3f / %.3f)" % [id, BeatPulse.beats, boss.beats_now()])
	var hi_ok := 0
	var hi_n := 0
	var lo_ok := 0
	var lo_n := 0
	var kicks := 0
	var kick_in_score := true
	var zoom_seen := 0.0
	var last_kick := -INF
	var future := 0
	var src: Array = boss.kick_source()
	var frames := int(4.0 * BeatPulse.beat_len * 60.0) + 60
	for i in frames:
		await process_frame
		if not BeatPulse.active():
			continue
		var f := fposmod(BeatPulse.beats, 1.0)
		var e := BeatPulse.beat_env()
		if f < 0.06:
			hi_n += 1
			hi_ok += int(e > 0.7)
		elif f > 0.55 and f < 0.7:
			lo_n += 1
			lo_ok += int(e < 0.3)
		if BeatPulse.kick_at != last_kick:
			last_kick = BeatPulse.kick_at
			kicks += 1
			if not src.is_empty() and float(src[0]) >= 0.0:
				var rel := fposmod(last_kick - float(src[0]), float(src[1]))
				var found := false
				for d in src[2]:
					if d["kind"] in boss.KICK_KINDS and absf(float(d["beat"]) - rel) < 0.01:
						found = true
				kick_in_score = kick_in_score and found
		future += int(BeatPulse.kick_at > BeatPulse.beats + 0.001)
		zoom_seen = maxf(zoom_seen, main.moments._beat_zoom)
	check(hi_n > 0 and hi_ok == hi_n, "%s : la pulsation est haute sur chaque temps (%d/%d)" % [id, hi_ok, hi_n])
	check(lo_n > 0 and lo_ok == lo_n, "%s : et retombe entre deux temps (%d/%d)" % [id, lo_ok, lo_n])
	check(future == 0, "%s : la grosse caisse retenue n'est jamais à venir" % id)
	check(kicks >= 2, "%s : la grosse caisse frappe (%d coups en %d images)" % [id, kicks, frames])
	check(kick_in_score, "%s : chaque coup de grosse caisse vient de la partition%s" % [id, "" if not src.is_empty() else " (pas de partition : temps 1 et 3)"])
	check(zoom_seen > 0.001, "%s : le cadre bat sur la grosse caisse (zoom +%.4f)" % [id, zoom_seen])
	settings.reduce_effects = true
	var reduced_zoom := 0.0
	var reduced_k := 0.0
	for i in 40:
		await process_frame
		reduced_zoom = maxf(reduced_zoom, main.moments._beat_zoom)
		reduced_k = maxf(reduced_k, BeatPulse.strength())
	check(reduced_zoom == 0.0 and reduced_k > 0.0 and reduced_k < 0.5, "%s : effets réduits : pulsations adoucies (%.2f), cadre immobile" % [id, reduced_k])
	settings.reduce_effects = false
	# Le héros sort (sinon l'arène réveille un nouveau boss), puis le boss part.
	p.position = arena.center + Vector2(arena.max_radius + 600.0, 0.0)
	p.reset_physics_interpolation()
	boss.queue_free()
	check(await _until(func(): return arena.state != "combat", 120), "%s : le combat s'arrête" % id)
	await _steps(3)
	check(not BeatPulse.active(), "%s : hors combat, plus rien ne pulse" % id)
	main.moments._step_camera(0.016)
	check(main.moments._beat_zoom == 0.0, "%s : le cadre revient à sa place" % id)
	if id == "finale":
		return
	root.get_node("Game").flags[Regions.boss_flag(id)] = true
	await _steps(2)
