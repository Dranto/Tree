## Gardien de lisière (jalon Vitrine, lot G ; guardian_arena.gd, boss_ronce_jeune.gd) :
##   - la clairière est dans le roncier, sur le chemin du premier Cœur, libre de buissons, loin des
##     Cœurs, des sanctuaires et des autels ; fermée tant que le héros n'a pas « open_level », puis ouverte ;
##   - y entrer réveille la Jeune Ronce, plus petite que sa mère, d'une seule phase, sur le clip
##     « approche » de ronce.wav : invulnérable jusqu'à la mesure wake_bar, puis elle se bat au gré de
##     ses pauses pendant la montée, et sa partition part avec la batterie (mesure 8), sans coup sauté ;
##   - le fouet et la volée restent dans l'arène ;
##   - vaincue : drapeau, sève au sol, ni point d'arbre ni greffe, l'arène refleurit, le combat de
##     boss de la région reste fermé, et le Souffle compte à part ;
##   - au cycle 2, ni attaque nouvelle ni phase exaltée.
## Sans son (tests sans fenêtre) : la même grille sur le temps du jeu (boss_sync.gd).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/gardien_test.gd [-- --cycle=2]
## Ne lit ni n'écrit la sauvegarde.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")
const Assist = preload("res://scripts/assist.gd")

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
	var cycle: int = root.get_node("Cycles").current()
	print("Cycle %d" % cycle)
	_check_place()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _steps(3)
	main.spawn_timer = 1.0e9
	await _fight(cycle)
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _check_place() -> void:
	print("Clairière")
	var g := Regions.guardian("ronce")
	check(not g.is_empty(), "le roncier a un gardien de lisière")
	if g.is_empty():
		return
	var pos: Vector2 = g["pos"]
	var r: float = g["radius"]
	check(Regions.region_at(pos) == "ronce" and Regions.inside_distance(pos, "ronce") > r, "la clairière tient dans le secteur du roncier")
	for s in Regions.heart_spots("ronce"):
		check(pos.distance_to(s["pos"]) > r + float(s["zone"]) + 40.0, "loin de la zone du Cœur en %s" % str(s["pos"].round()))
	for key in ["sanctuaries", "altars"]:
		for s in Regions.def("ronce").get(key, []):
			check(pos.distance_to(Regions.place("ronce", s)) > r + 60.0, "loin de %s" % str(s.get("id", "")))
	for l in Regions.def("ronce").get("landmarks", []):
		check(pos.distance_to(Regions.place("ronce", l)) > r + 40.0, "le repère %s reste dehors" % str(l.get("kind", "")))
	check(pos.distance_to(Regions.arena_center("ronce")) > r + 470.0 + 200.0, "loin de l'arène de la Mère-Ronce")
	# Sur le chemin : plus près de la graine que le premier Cœur qu'on assiège.
	var great: Vector2 = Vector2.ZERO
	for s in Regions.heart_spots("ronce"):
		if s["great"]:
			great = s["pos"]
	check(pos.length() < great.length() and pos.distance_to(great) < 800.0, "entre la lisière et le Grand Cœur (%d px de la graine, %d du Cœur)" % [int(pos.length()), int(pos.distance_to(great))])


func _fight(cycle: int) -> void:
	var game = root.get_node("Game")
	var arena = main.guardians.get("ronce")
	check(arena != null, "l'arène du gardien est posée")
	if arena == null:
		return
	var p = main.player
	var bushes := 0
	for o in main.flora.bushes:
		if is_instance_valid(o) and o.position.distance_to(arena.center) < arena.max_radius + 30.0:
			bushes += 1
	check(bushes == 0, "pas de buisson d'épines dans la clairière (%d)" % bushes)
	var gate: Vector2 = (arena.entrance() - arena.center).normalized()
	check(game.level < arena.open_level and arena.state == "fermee", "fermée au niveau %d (elle s'ouvre au niveau %d)" % [game.level, arena.open_level])
	p.position = arena.center + gate * 60.0
	await _steps(2)
	check(p.position.distance_to(arena.center) > arena.max_radius and main.active_arena() == null, "fermée, son mur repousse le héros")
	while game.level < arena.open_level:
		game.add_xp(game.xp_to_next())
	await _steps(2)
	check(arena.state == "ouverte" and main.arenas["ronce"].state == "fermee", "au niveau %d, elle s'ouvre ; l'arène de la Mère-Ronce reste fermée" % game.level)
	check(main.active_arena() == null, "pas de combat avant d'entrer")
	check(gate.dot((Regions.guardian("ronce")["gate"] - arena.center).normalized()) > 0.99, "la brèche s'ouvre du côté d'où l'on arrive")

	print("Éveil")
	p.position = arena.center + gate * (arena.max_radius - 100.0)
	p.hp = 1.0e6
	p.invuln = 1.0e6
	await _steps(3)
	var boss = arena.boss
	check(arena.in_combat() and main.active_arena() == arena and is_instance_valid(boss), "y entrer réveille la gardienne")
	if not is_instance_valid(boss):
		return
	var mother = load("res://scripts/boss_ronce.gd")
	check(boss.radius < mother.RADIUS * 0.7 and boss.body_scale < 0.7, "plus petite que sa mère (rayon %d)" % int(boss.radius))
	check(boss.phase_limits.is_empty() and boss.phase == 1, "une seule phase")
	check(not boss.exalted, "ni attaque nouvelle ni phase exaltée%s" % (" au cycle %d" % cycle if cycle > 1 else ""))
	var sync = boss.sync
	check(sync != null and sync.intro_clip == "approche", "sur le clip « approche » de ronce.wav (les seize premières mesures)")
	if sync == null:
		return
	check(sync.resume_bar == int(arena.wake_bar) and boss.music_waiting(), "elle sort de terre jusqu'à la mesure %d" % int(arena.wake_bar))
	var hp0: float = boss.hp
	boss.take_damage(200.0, false)
	check(boss.hp == hp0, "pas de coups pendant qu'elle sort de terre")
	check(await _until(func(): return not boss.music_waiting(), int(4.0 * sync.bar * 60.0)), "puis elle se bat")
	check(absf(sync.bars_now() - float(arena.wake_bar)) < 0.05, "à la mesure %d (%.2f)" % [int(arena.wake_bar), sync.bars_now()])
	check(not boss.on_music_grid(), "pendant la montée, pas encore de partition")
	boss.take_damage(10.0, false)
	check(boss.hp < hp0, "elle prend des coups dès son éveil")
	var lb: int = boss.loop_bar()
	check(lb == 8, "la batterie entre à la mesure 8")
	check(await _until(func(): return boss.drums_in, int((lb - arena.wake_bar + 1) * sync.bar * 60.0)), "la batterie entre : sa partition prend la main")
	check(absf(sync.bars_now() - float(lb)) < 0.1, "sur la mesure %d (%.2f)" % [lb, sync.bars_now()])
	var score = boss.score
	# Deux tours de boucle : chaque frappe sur un coup, aucun coup sauté, les fouets restent dedans.
	var reach_ok := true
	var t_end := int(2.0 * 8.0 * sync.bar * 60.0)
	for i in t_end:
		await physics_frame
		if boss.dead:
			break
		if boss.whip_length + boss.radius * 0.6 > arena.radius + 30.0:
			reach_ok = false
		boss.hp = maxf(boss.hp, boss.max_hp * 0.5)
	check(score.origin == float(lb * sync.beats), "la boucle de la partition commence à la mesure %d" % lb)
	check(score.played >= 10 and score.skipped == 0, "%d coups joués, aucun sauté" % score.played)
	check(int(score.drums_played.get("aiguille", 0)) > 0 and int(score.drums_played.get("pouls", 0)) + int(score.drums_played.get("onde", 0)) > 0, "la batterie attaque (%s)" % str(score.drums_played))
	check(reach_ok, "son fouet reste dans l'arène")

	print("Victoire")
	var points0: int = game.points
	var orbs0: int = main.orbs_layer.get_child_count()
	game.flags["souffle_boss_ronce"] = 2
	boss.take_damage(boss.hp + 10.0, false)
	check(await _until(func(): return arena.state == "vaincue", 300), "vaincue, l'arène refleurit")
	await _steps(5)
	check(bool(game.flags.get("ronce_gardien_vaincu", false)), "drapeau ronce_gardien_vaincu")
	check(not game.flags.get("ronce_boss_vaincu", false) and main.arenas["ronce"].state == "fermee", "la Mère-Ronce, elle, attend toujours")
	check(game.points == points0, "pas de point d'arbre")
	var grafts := 0
	var orbs := 0
	for c in main.orbs_layer.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("graft_pickup.gd"):
			grafts += 1
		elif c.get("value") != null:
			orbs += 1
	check(grafts == 0, "pas de greffe")
	check(main.orbs_layer.get_child_count() > orbs0 and orbs > 0, "sa sève reste au sol")
	check(int(game.flags.get("souffle_boss_ronce", 0)) == 2, "le Souffle de la Mère-Ronce n'est pas touché")
	check(Assist.boss_key(arena) == "souffle_boss_ronce_gardien", "le gardien a son propre compte du Souffle")
	check(arena.replay_data().is_empty() and not arena.can_replay(), "pas de rejeu")
	check(main.active_arena() == null and not main.spawn_paused, "le combat est fini, les Flétris reviennent")
