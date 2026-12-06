## Esquive en mesure (jalon Vitrine E, player.gd › _dash_on_beat, beat_pulse.gd › on_beat) :
##   - hors combat de boss, une esquive reste une esquive (pas d'éclat, pas de bonus) ;
##   - en combat (Mère-Ronce : morceau fait main ; Racine : couche « boss » du code), une esquive sur un
##     temps fait jaillir l'éclat d'encre et prolonge l'invulnérabilité de invuln_bonus ; à contretemps, rien ;
##   - la fenêtre est celle de data/difficulty.json › esquive_mesure (window), « enabled » la coupe ;
##   - aucun bonus de dégâts (les statistiques ne bougent pas) ;
##   - la note « esquive_mesure » tombe dans la gamme de chaque région et de chaque morceau de boss.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/esquive_mesure_test.gd
## Ne lit ni n'écrit la sauvegarde.
extends SceneTree

const BeatPulse = preload("res://scripts/beat_pulse.gd")
const Difficulty = preload("res://scripts/difficulty.gd")
const Harmony = preload("res://scripts/harmony.gd")
const RegionAudio = preload("res://scripts/region_audio.gd")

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
	_harmony()
	var cfg := Difficulty.beat_dodge()
	check(bool(cfg.get("enabled", false)), "réglage présent et actif (difficulty.json › esquive_mesure)")
	check(float(cfg.get("window", 0.0)) > 0.0 and float(cfg.get("window", 0.0)) <= 0.15, "fenêtre large mais pas tout le temps (%.2f s)" % float(cfg.get("window", 0.0)))
	check(float(cfg.get("invuln_bonus", 0.0)) > 0.0, "invulnérabilité un peu plus longue (%.2f s)" % float(cfg.get("invuln_bonus", 0.0)))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _steps(3)
	var p = main.player
	p.invuln = 0.0
	check(not p._dash_on_beat() and p.beat_dodges == 0, "hors combat : pas d'esquive en mesure")
	check(not p._skill_on_beat("graine") and p.beat_skills == 0, "hors combat : pas d'accent de compétence")
	for id in ["ronce", "racine"]:
		if main.arenas.has(id):
			await _fight(main.arenas[id], id)
		else:
			check(false, "arène %s trouvée" % id)
	main.queue_free()
	await _steps(2)
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


## La note de l'esquive en mesure, accordée comme Sfx l'accorde, tombe dans la gamme de chaque région
## (musique du code) et de chaque morceau de boss fait main.
func _harmony() -> void:
	for snd in ["esquive_mesure", "competence_mesure"]:
		_harmony_of(snd)


func _harmony_of(snd: String) -> void:
	var notes := Harmony.notes_of(snd)
	check(not notes.is_empty(), "le son « %s » a des notes (%d)" % [snd, notes.size()])
	for id in ["ronce", "spore", "vent", "seve", "aube", "racine", "finale"]:
		var ctxs := {"zone": Harmony.context(Harmony.region(id))}
		var ht := Harmony.hand_track(id)
		if not ht.is_empty():
			ctxs["morceau"] = Harmony.context(ht)
		for what in ctxs:
			var ctx: Dictionary = ctxs[what]
			var s := Harmony.best_shift(notes, ctx)
			check(Harmony.out_of_scale(notes, s, ctx["scale"]) == 0, "%s : %s (%s) : la note tombe dans la gamme (transposée de %d)" % [snd, id, what, s])


func _fight(arena, id: String) -> void:
	print("Boss : %s" % id)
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
	check(await _until(func(): return (boss.sync == null or boss.on_music_grid()) and not boss.music_waiting(), 3000), "%s : le combat est lancé" % id)
	await _steps(2)
	var cfg := Difficulty.beat_dodge()
	var window := float(cfg["window"])
	var bonus := float(cfg["invuln_bonus"])
	var stats_before: Dictionary = root.get_node("Game").stats.duplicate()
	# Sur le temps.
	check(await _until(func(): return BeatPulse.active() and BeatPulse.beat_offset() < window * 0.5, 240), "%s : un temps arrive" % id)
	p.invuln = 0.0
	var n: int = p.beat_dodges
	var fx_before := _count_fx("esquive_mesure")
	var ok: bool = p._dash_on_beat()
	check(ok and p.beat_dodges == n + 1, "%s : esquive sur le temps (écart %.3f s) : en mesure" % [id, BeatPulse.beat_offset()])
	check(p.invuln >= p.DASH_TIME + 0.08 + bonus - 0.001, "%s : invulnérabilité prolongée (%.2f s)" % [id, p.invuln])
	check(_count_fx("esquive_mesure") == fx_before + 1, "%s : l'éclat d'encre jaillit" % id)
	var e := _last_fx("esquive_mesure")
	check(e.get("col") is Color and e["col"] == arena.bar_color, "%s : l'éclat prend la couleur du liseré de l'arène" % id)
	# À contretemps (au milieu de deux temps).
	check(await _until(func(): return BeatPulse.active() and BeatPulse.beat_offset() > window + 0.04, 240), "%s : un contretemps arrive" % id)
	p.invuln = 0.0
	n = p.beat_dodges
	check(not p._dash_on_beat() and p.beat_dodges == n and p.invuln == 0.0, "%s : esquive à contretemps (écart %.3f s) : esquive normale" % [id, BeatPulse.beat_offset()])
	# Coupée par le réglage.
	check(await _until(func(): return BeatPulse.active() and BeatPulse.beat_offset() < window * 0.5, 240), "%s : un autre temps arrive" % id)
	var data: Dictionary = Difficulty.data()
	data["esquive_mesure"]["enabled"] = false
	check(not p._dash_on_beat(), "%s : enabled false : plus d'esquive en mesure" % id)
	data["esquive_mesure"]["enabled"] = true
	# Accent d'encre d'une compétence : sur le temps, il compte, éclate et sonne ; à contretemps ou coupé, rien.
	var scfg := Difficulty.beat_skill()
	check(bool(scfg.get("enabled", false)) and float(scfg.get("min_gap", 0.0)) > 0.0, "%s : réglage competence_mesure présent (plafond %.2f s)" % [id, float(scfg.get("min_gap", 0.0))])
	check(await _until(func(): return BeatPulse.active() and BeatPulse.beat_offset() < float(scfg["window"]) * 0.5, 240), "%s : un temps arrive pour la compétence" % id)
	p._beat_skill_ms = -100000
	var ns: int = p.beat_skills
	var sfx_before := _count_fx("competence_mesure")
	check(p._skill_on_beat("graine") and p.beat_skills == ns + 1, "%s : compétence sur le temps : comptée" % id)
	check(_count_fx("competence_mesure") == sfx_before + 1, "%s : l'éclat d'encre de la compétence jaillit" % id)
	check(p._skill_on_beat("graine") and p.beat_skills == ns + 2 and _count_fx("competence_mesure") == sfx_before + 1, "%s : deux lancers rapprochés : comptés, un seul éclat (plafond)" % id)
	check(await _until(func(): return BeatPulse.active() and BeatPulse.beat_offset() > float(scfg["window"]) + 0.04, 240), "%s : un contretemps arrive pour la compétence" % id)
	p._beat_skill_ms = -100000
	ns = p.beat_skills
	sfx_before = _count_fx("competence_mesure")
	check(not p._skill_on_beat("graine") and p.beat_skills == ns and _count_fx("competence_mesure") == sfx_before, "%s : compétence à contretemps : rien" % id)
	# Pas de bonus de dégâts.
	var same := true
	for k in stats_before:
		same = same and root.get_node("Game").stats.get(k) == stats_before[k]
	check(same, "%s : aucune statistique ne change (pas de bonus de dégâts)" % id)
	# Le héros sort, le boss part.
	p.position = arena.center + Vector2(arena.max_radius + 600.0, 0.0)
	p.reset_physics_interpolation()
	boss.queue_free()
	await _until(func(): return arena.state != "combat", 120)
	await _steps(3)
	p.invuln = 0.0
	check(not p._dash_on_beat(), "%s : après le combat, plus d'esquive en mesure" % id)
	check(not p._skill_on_beat("graine"), "%s : après le combat, plus d'accent de compétence" % id)
	root.get_node("Game").flags[load("res://scripts/regions.gd").boss_flag(id)] = true
	await _steps(2)


func _count_fx(id: String) -> int:
	var k := 0
	for e in main.skill_fx.effects:
		k += int(e["id"] == id)
	return k


func _last_fx(id: String) -> Dictionary:
	for i in range(main.skill_fx.effects.size() - 1, -1, -1):
		if main.skill_fx.effects[i]["id"] == id:
			return main.skill_fx.effects[i]
	return {}
