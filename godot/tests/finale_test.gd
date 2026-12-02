## Test de la finale de l'aventure, avec six régions (cinq du jeu et la région factice « essai »,
## tests/regions/, posée à la place de Racine, plus courte à jouer) : la finale reste fermée tant qu'une région n'est pas
## purifiée ; la dernière séquence de région annonce la retraite sous la graine ; brèche, descente
## et remontée ; combat (phases, mort du joueur, victoire) ; épilogue et générique ; sauvegarde
## (position sous la graine, drapeaux, migration d'une sauvegarde du format 4).
## La descente (jalon 15) est coupée ici (Etages.override_active) : ce test garde la fin à la surface,
## celle des parties d'avant la descente ; le puits et la fin au fond sont dans etages_test.gd.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/finale_test.gd
## Ne lit ni n'écrit la sauvegarde par défaut.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")
const Content = preload("res://scripts/content.gd")

var failures := 0
var main
var game
var objectives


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


func _place(pos: Vector2) -> void:
	main.player.position = pos
	main.player.reset_physics_interpolation()
	# Le test ne porte pas sur la survie du joueur.
	main.player.hp = game.stats["max_hp"]
	main.player.invuln = 1.0e6


## Cycle exalté (« -- --cycle=2 ») : l'Exaltation, quatrième phase, suite de la seconde forme sur
## boucle_3 (pas de drop), avec le reflux et la montée par phrase (boss_finale.gd › MONTEE).
func _exaltation(finale, boss, per_beat3: float, hits3: float) -> void:
	print("Exaltation (cycle %d)" % root.get_node("Cycles").current())
	var at: float = boss.phase_limits[boss.phase_limits.size() - 1]
	check(boss.phase_limits.size() == 3 and at < 0.33, "une phase de plus sous %d %% de vie (cycles.json › bosses › finale)" % roundi(at * 100.0))
	var p3_origin: float = boss.score_origin
	var radius_before: float = finale.radius
	var keep := func() -> void:
		main.player.hp = maxf(main.player.hp, 100.0)
		if is_instance_valid(boss):
			boss.hp = maxf(boss.hp, boss.max_hp * 0.05)
	boss.hp = minf(boss.hp, boss.max_hp * (at + 0.01))
	boss.take_damage(boss.max_hp * 0.02, false)
	check(await _until(func(): keep.call(); return boss.phase == 4, 900), "sous le seuil : l'Exaltation")
	await _steps(2)
	check(boss.exalted_phase_seen and boss.is_exalted_phase(), "elle est annoncée (BossBase._exalt_announce)")
	check(not boss.music_waiting() and not boss.transforming() and finale.sync.stage == "", "pas de drop ni de transformation : boucle_3 continue")
	check(finale.radius == radius_before, "l'île garde sa taille")
	var names: Array = finale.exalted_phase_names
	check(names.size() == 4 and finale.bar.visible, "la barre nomme la quatrième phase (« %s »)" % [names[3] if names.size() == 4 else ""])
	check(finale.bar.marks.size() == 3, "la barre marque le seuil de l'Exaltation")
	check(await _until(func(): keep.call(); return boss.transition <= 0.0 and boss.score_phase == 4, 600), "la reprise tombe sur une mesure du morceau")
	check(absf(fposmod(boss.beats_now(), finale.sync.beats)) < 0.1 or absf(fposmod(boss.beats_now(), finale.sync.beats) - finale.sync.beats) < 0.1,
		"reprise sur le premier temps d'une mesure (%.2f)" % boss.beats_now())
	check(boss.score_origin == p3_origin and boss.score_len == 160.0, "la partition reste calée sur boucle_3 (40 mesures)")
	var reflux0: int = boss.exalted_attacks
	var short_seen := 0
	var long_hits := 0
	var strikes: Array = []
	var off_score: Array = []
	var was: String = boss.stage
	var max_lvl := 0
	var lvl_sparks := {}
	for i in 1800:
		keep.call()
		for wv in boss.waves:
			if wv.get("inward", false) and not wv.has("seen"):
				wv["seen"] = true
				if wv.get("small", false):
					short_seen += 1
				else:
					long_hits += 1
		if boss.stage == "frappe" and was == "annonce":
			strikes.append(fposmod(boss.beats_now() + 0.5, 1.0) - 0.5)
			var local := fposmod(boss.beats_now() - boss.score_origin, boss.score_len)
			if not boss.score_hits.any(func(h): return absf(h["beat"] - local) < 0.1 or absf(h["beat"] - local + boss.score_len) < 0.1):
				off_score.append(snappedf(local, 0.01))
		max_lvl = maxi(max_lvl, boss.montee())
		was = boss.stage
		await physics_frame
	check(boss.exalted_attacks - reflux0 >= 3 and long_hits >= 3, "le reflux revient à chaque phrase (%d annoncés, %d anneaux)" % [boss.exalted_attacks - reflux0, long_hits])
	check(short_seen >= 4, "les grosses caisses douces lancent de petits reflux (%d)" % short_seen)
	check(strikes.size() >= 4 and strikes.all(func(x): return absf(x) < 0.08) and off_score.is_empty(), "les frappes tombent sur la partition (%s, hors partition : %s)" % [strikes.map(func(x): return snappedf(x, 0.01)), off_score])
	check(boss.score_skipped == 0, "aucun coup sauté (%d)" % boss.score_skipped)
	var per_beat4: float = boss.score_weight()
	var hits4: float = boss.score_hits.size() * 16.0 / boss.score_len
	check(per_beat4 > per_beat3 and hits4 >= hits3, "plus d'attaques qu'en seconde forme (charge %.1f contre %.1f par temps, %.1f frappes par phrase contre %.1f)" % [per_beat4, per_beat3, hits4, hits3])
	check(max_lvl == boss.MONTEE["roll"].size() - 1 and boss.deluge, "la densité monte à chaque phrase, jusqu'au déluge (cran %d)" % max_lvl)
	check(boss.danger_time(boss.anchor + Vector2(finale.radius - 20.0, 0.0)) < INF or not boss.waves.is_empty(), "le robot voit les reflux venir (danger_time)")
	check(is_instance_valid(boss) and not boss.dead and finale.state == "combat", "le combat continue")


func _run() -> void:
	game = root.get_node("Game")
	objectives = root.get_node("Objectives")
	root.get_node("Etages").override_active = false
	var save = root.get_node("SaveGame")
	Regions.set_extra_dirs(["res://tests/regions/"], ["racine"])
	print("Régions : ", Regions.ids())
	check(Regions.ids().size() == 6 and "essai" in Regions.ids(), "six régions : cinq du jeu (Racine écartée le temps du test) et la région factice à sa place")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _steps(3)
	var finale = main.finale
	var q = main.quest_ui

	print("Avant la finale")
	check(finale != null and finale.state == "fermee", "la finale est fermée en début de partie")
	check(not finale.holds(Vector2.ZERO) and finale.holds(finale.center), "l'arène est hors du monde, sous la graine")
	for id in Regions.ids():
		if id != "essai":
			game.flags[Regions.heart_flag(id)] = true
			game.flags[Regions.boss_flag(id)] = true
			game.flags[Regions.ending_flag(id)] = true
	await _steps(3)
	check(finale.state == "fermee" and not game.flags.get("finale_ouverte", false), "une région reste à purifier : toujours fermée")
	check(str(objectives.current().get("id", "")) != "finale", "l'objectif de la finale n'existe pas encore")
	_place(finale.descent_point())
	await _steps(90)
	check(not finale.holds(main.player.position), "pas de descente tant que la brèche est fermée")

	print("La dernière région")
	_place(Vector2(-300, 300))
	game.flags[Regions.heart_flag("essai")] = true
	game.flags[Regions.boss_flag("essai")] = true
	check(objectives.ending_region() == "essai", "la dernière reverdie est due")
	await _steps(3)
	check(finale.state == "ouverte" and game.flags.get("finale_ouverte", false), "toutes les régions purifiées : la brèche s'ouvre")
	q.start_ending()
	check(q.fanfare.active and not game.flags.has("fin_aventure_vue"), "la reverdie de région n'est pas la fin de l'aventure")
	check(q.fanfare.last and q.fanfare.duration == q.fanfare.DURATION_LONG, "la cendre reflue vers la graine, sans texte")
	var ash_before: int = main.fx.particles.size()
	q.fanfare._process(0.5)
	check(main.fx.particles.size() > ash_before, "des flocons de cendre dérivent vers la graine")
	q.fanfare.finish()
	await _steps(2)
	check(not objectives.ending_due() and not objectives.epilogue_due(), "plus de séquence due, pas d'épilogue avant la finale")
	objectives.check()
	var cur: Dictionary = objectives.current()
	check(str(cur.get("id", "")) == "finale" and objectives.followed().get("id", "") == "finale", "l'objectif principal est la finale")
	check(objectives.target_pos(cur) == finale.descent_point(), "la flèche pointe vers la brèche au pied de la graine")

	print("Descente et remontée")
	main.spawn_timer = 0.0
	for i in 3:
		main.spawn_enemy_at(Vector2(200 + 40 * i, 200), 0)
	_place(finale.descent_point())
	await _steps(30)
	check(not finale.holds(main.player.position) and finale.hold > 0.0, "se tenir dans la brèche : l'anneau se remplit")
	# Descente calée sur le morceau de la Flétrissure (boss_sync.gd) : sans son, la même grille sur le
	# temps du jeu. L'intro : 8 mesures (9-16 du morceau), plongée sur la première moitié.
	check(await _until(func(): return finale.descending, 120), "après une seconde, la descente commence")
	check(finale.sync != null and finale.sync.intro_clip == "intro", "l'intro du morceau")
	await _steps(2)
	check(main.enemies.is_empty(), "les Flétris du monde ne suivent pas")
	check(not main.in_boss_fight() and main.player.invuln > 0.0, "pendant la plongée : pas de combat, rien ne blesse le héros")
	var bar: float = finale.sync.bar
	check(await _until(func(): return finale.holds(main.player.position), int(3.0 * bar * 60.0)), "à mi-plongée (2 mesures), le héros passe sous la graine")
	check(main.underground(), "sous la graine")
	check(await _until(func(): return main.in_boss_fight(), int(3.0 * bar * 60.0)), "au fond du puits (4 mesures), la Flétrissure s'éveille")
	check(absf(finale.sync.bars_now() - 4.0) < 0.05, "l'éveil tombe sur la 5e mesure (%.2f mesures)" % finale.sync.bars_now())
	check(main.player.position.distance_to(finale.landing()) < 2.0 and main.player.is_physics_processing(), "le héros a pied au fond du puits et reprend la main")
	check(objectives.target_pos(cur) == finale.center, "sous la graine, la flèche montre la Flétrissure")
	var wake_boss = finale.boss
	var hp0: float = wake_boss.hp
	wake_boss.take_damage(500.0, false)
	check(wake_boss.hp == hp0 and wake_boss.music_waiting(), "pendant l'invocation, elle ne prend pas de coups")
	check(await _until(func(): return not wake_boss.music_waiting(), int(5.0 * bar * 60.0)), "puis le combat commence")
	check(absf(finale.sync.bars_now() - 8.0) < 0.05, "à l'entrée de la batterie, 9e mesure (%.2f mesures)" % finale.sync.bars_now())
	wake_boss.take_damage(500.0, false)
	check(wake_boss.hp < hp0, "elle prend des coups dès la batterie")
	# Fin de ce combat (sans compter d'essai) : la remontée se teste hors combat.
	wake_boss.queue_free()
	await _steps(2)
	game.flags.erase("stat_finale_essais")
	finale.defeats = 0
	finale.descend()
	await _steps(2)
	check(finale.state == "ouverte" and not main.in_boss_fight(), "descente directe (sans morceau en cours) : pas de combat dès l'arrivée")
	main.player.hp = 100.0
	await _steps(200)
	check(main.enemies.is_empty(), "rien ne naît sous la graine")
	var far: Vector2 = finale.center + Vector2(0, finale.max_radius + 150.0)
	main.player.position = far
	await _steps(2)
	check(main.player.position.distance_to(finale.center) < finale.max_radius, "le mur de racines tient le joueur dans le creux")
	check(main.region_at(main.player.position) == "" and main.map_position(main.player.position) == finale.descent_point(), "sous la graine : aucune région, la carte montre la brèche")
	var entry: Dictionary = save.capture(main)["world"]["player"]
	check(Vector2(entry["x"], entry["y"]).distance_to(finale.entrance()) < 1.0, "sauvegardé sous la graine, le joueur reprendra au pied de la graine")
	_place(finale.landing() + Vector2(120, 0))
	await _steps(3)
	_place(finale.landing())
	check(await _until(func(): return not finale.holds(main.player.position), 120), "revenir dans le puits de lumière fait remonter")
	check(main.player.position.distance_to(finale.entrance()) < 5.0, "le joueur remonte à côté de la brèche")

	print("Combat")
	finale.descend()
	await _steps(2)
	_place(finale.center + Vector2(0, 200))
	await _steps(5)
	var boss = finale.boss
	check(finale.state == "combat" and is_instance_valid(boss) and main.in_boss_fight(), "s'avancer réveille la Flétrissure")
	check(boss.has_method("_fight_step") and boss in main.enemies and finale.bar.visible, "un boss BossBase, inscrit dans les ennemis, avec sa barre")
	check(main.active_arena() == finale, "main.active_arena() renvoie la finale")
	check(finale.sync.intro_bars == 8, "entrée directe dans l'arène : la même intro (8 mesures)")
	check(await _until(func(): return not boss.music_waiting(), 900), "l'invocation dure l'intro")
	check(await _until(func(): return boss.attack != "" and boss.stage == "annonce"), "une attaque est annoncée avant de frapper")
	var seen := {}
	# Au rythme du morceau : chaque frappe tombe sur un temps (boss_base.gd › beat_target).
	var strikes: Array = []
	var off_score: Array = []
	var was: String = boss.stage
	var waves_seen := 0
	var rolls_seen := 0
	var sparks_seen := 0
	var pricks_seen := 0
	var wave_n: int = boss._wave_count
	for i in 600:
		main.player.hp = maxf(main.player.hp, 100.0)
		if boss.attack != "":
			seen[boss.attack] = true
		if boss.stage == "frappe" and was == "annonce":
			strikes.append(fposmod(boss.beats_now() + 0.5, 1.0) - 0.5)
			# La partition (boss_finale.gd › SCORE) : la frappe tombe sur un de ses coups.
			var local := fposmod(boss.beats_now() - boss.score_origin, boss.score_len)
			if not boss.score_hits.any(func(h): return absf(h["beat"] - local) < 0.1 or absf(h["beat"] - local + boss.score_len) < 0.1):
				off_score.append(snappedf(local, 0.01))
		for s in boss.thorns:
			if s.get("roll", false) and not s.has("seen"):
				s["seen"] = true
				rolls_seen += 1
			if s.get("spark", false) and not s.has("seen"):
				s["seen"] = true
				sparks_seen += 1
		for r in boss.pricks:
			if not r.has("seen"):
				r["seen"] = true
				pricks_seen += 1
		was = boss.stage
		await physics_frame
	waves_seen = boss._wave_count - wave_n
	check(strikes.size() >= 2 and strikes.all(func(x): return absf(x) < 0.08), "les frappes tombent sur les temps du morceau (%s)" % [strikes.map(func(x): return snappedf(x, 0.01))])
	check(off_score.is_empty() and boss.score_skipped == 0, "phase 1 : chaque frappe tombe sur la partition, aucun coup sauté (hors partition : %s, sautés : %d)" % [off_score, boss.score_skipped])
	check(boss.score_len == 64.0, "la partition de la phase 1 suit boucle_1 (16 mesures)")
	# Chaque percussion relevée dans la boucle porte une attaque.
	var coups: Dictionary = finale.sync.data["sections"]["boucle_1"]["coups"]
	var total := 0
	for k in coups:
		for m in coups[k]:
			total += m.size()
	check(boss.score_drums.size() == total, "aucune percussion de boucle_1 sans attaque (%d attaques pour %d coups)" % [boss.score_drums.size(), total])
	var per_beat1: float = boss.score_weight()
	var hits_per_phrase1: float = boss.score_hits.size() * 16.0 / boss.score_len
	check(sparks_seen >= 10 and pricks_seen >= 4, "les petites attaques suivent les drums discrets : étincelles sur les charlestons, piqûres sur les caisses douces (%d étincelles, %d piqûres)" % [sparks_seen, pricks_seen])
	check(waves_seen >= 2 and rolls_seen >= 2, "les ondes de choc partent sur les grosses caisses, les roulements d'épines sur les caisses claires (%d ondes, %d épines)" % [waves_seen, rolls_seen])
	check(seen.has("epines") and seen.has("spores"), "phase 1 : épines et spores (%s)" % ", ".join(seen.keys()))
	var hp_before: float = boss.hp
	boss.take_damage(boss.max_hp * 0.4, false)
	check(await _until(func(): return boss.phase == 2), "sous 66 % de vie : phase 2")
	await _steps(2)
	# La mue dure le drop : jusqu'au premier temps de boucle_2, à la mesure près.
	var drop_end: int = finale.sync.resume_bar
	check(boss.music_waiting() and boss.mue_k >= 0.0, "phase 2 : elle mue pendant le drop")
	hp_before = boss.hp
	boss.take_damage(200.0, false)
	check(boss.hp == hp_before, "invulnérable pendant la mue")
	check(await _until(func(): return not boss.music_waiting(), 600), "la mue s'achève")
	check(absf(finale.sync.bars_now() - drop_end) < 0.05 and drop_end - finale.sync.bars_now() >= -0.05,
		"le combat reprend au retour de la batterie (mesure %d, %.2f)" % [drop_end + 1, finale.sync.bars_now()])
	seen = {}
	for i in 900:
		if boss.attack != "":
			seen[boss.attack] = true
		await physics_frame
	check(seen.has("siphon") and seen.has("rafale"), "phase 2 : la sève et le vent (%s)" % ", ".join(seen.keys()))
	check(boss.score_skipped == 0, "phase 2 : aucun coup de la partition sauté (%d)" % boss.score_skipped)
	var per_beat2: float = boss.score_weight()
	var hits_per_phrase2: float = boss.score_hits.size() * 16.0 / boss.score_len
	check(per_beat2 > per_beat1 * 1.2 and hits_per_phrase2 > hits_per_phrase1, "phase 2 : plus d'attaques qu'en phase 1 (charge %.1f contre %.1f par temps, %.1f frappes par phrase contre %.1f)" % [per_beat2, per_beat1, hits_per_phrase2, hits_per_phrase1])
	boss.take_damage(boss.max_hp * 0.3, false)
	check(await _until(func(): return boss.phase == 3), "sous 33 % de vie : phase 3")
	await _steps(2)
	check(boss.unbound and boss.transforming(), "sous 33 % : elle prend sa seconde forme")
	hp_before = boss.hp
	boss.take_damage(500.0, false)
	check(boss.hp == hp_before, "invulnérable pendant la transformation")
	var drop2_end: int = finale.sync.resume_bar
	check(await _until(func(): return finale.radius < finale.max_radius), "le creux s'effondre autour d'elle")
	check(await _until(func(): return not boss.transforming() and finale.radius == finale.collapse_radius and finale.collapse_k == 1.0), "il ne reste qu'une île de radius_collapse au-dessus du gouffre")
	check(boss.form_k() == 1.0, "la transformation est finie")
	check(not boss.music_waiting() and absf(finale.sync.bars_now() - drop2_end) < 0.1, "elle dure tout le drop (%.2f mesures, reprise à %d)" % [finale.sync.bars_now(), drop2_end])
	seen = {}
	for i in 1500:
		main.player.hp = maxf(main.player.hp, 100.0)
		if boss.attack != "":
			seen[boss.attack] = true
		await physics_frame
	var per_beat3: float = boss.score_weight()
	var hits_per_phrase3: float = boss.score_hits.size() * 16.0 / boss.score_len
	check(per_beat3 > per_beat2 * 1.2 and hits_per_phrase3 > hits_per_phrase2, "seconde forme : encore plus d'attaques (charge %.1f contre %.1f par temps, %.1f frappes par phrase contre %.1f)" % [per_beat3, per_beat2, hits_per_phrase3, hits_per_phrase2])
	check(boss.score_len == 160.0 and boss.score_skipped == 0, "seconde forme : la partition suit boucle_3 (40 mesures), aucun coup sauté (%d)" % boss.score_skipped)
	check(seen.has("lumiere") and seen.has("racines"), "seconde forme : la lumière et les racines (%s)" % ", ".join(seen.keys()))
	check(seen.has("tempete") and seen.has("floraison") and seen.has("aurore"), "seconde forme : les attaques combinées des six gardiens (%s)" % ", ".join(seen.keys()))
	if boss.exalted:
		await _exaltation(finale, boss, per_beat3, hits_per_phrase3)
	else:
		check(boss.phase_limits.size() == 2 and boss.phase == 3, "cycle 1 : pas d'Exaltation (deux seuils, la seconde forme est la dernière phase)")

	print("Mort face à la Flétrissure")
	main.player_died()
	await _steps(5)
	check(finale.state == "ouverte" and not main.in_boss_fight() and not main.spawn_paused, "le combat s'arrête, la brèche reste ouverte")
	check(not finale.holds(main.player.position), "le joueur renaît dans le monde")
	check(int(game.flags.get("stat_finale_essais", 0)) == 1, "l'essai perdu est compté")
	if game.flags.has("seve_perdue_x"):
		check(Vector2(game.flags["seve_perdue_x"], game.flags["seve_perdue_y"]).distance_to(finale.entrance()) < 1.0, "la sève attend près de la brèche")

	print("Victoire")
	finale.descend()
	await _steps(2)
	_place(finale.center + Vector2(0, 200))
	await _steps(5)
	boss = finale.boss
	check(finale.state == "combat" and boss.hp == boss.max_hp and boss.phase == 1, "la Flétrissure revient avec toute sa vie")
	check(await _until(func(): return not boss.music_waiting(), 900), "après l'invocation")
	var points: int = game.points
	boss.take_damage(boss.max_hp + 1.0, false)
	check(boss.dead and game.flags.get("finale_vaincue", false), "Flétrissure vaincue : drapeau finale_vaincue")
	check(game.points == points + int(Content._load("finale")["boss"]["reward"]["points"]), "les points de la finale sont donnés")
	await _steps(3)
	check(objectives.is_done("finale") and objectives.epilogue_due(), "objectif accompli, l'épilogue est dû")
	var ending = q.world_ending
	check(not ending.active, "la fin attend que le creux refleurisse")
	# Le dernier coup (moments.gd › _final_blow) ralentit le jeu à 5 % pendant 3,4 s réelles.
	check(await _until(func(): return ending.active, int(q.EPILOGUE_DELAY * 60.0) + 60 + 260), "puis la fin se joue dans le monde")
	check(not paused and game.flags.get("fin_aventure_vue", false), "sans pause ni écran : fin de l'aventure notée")
	# Remontée sans coupure : le geyser de sève, l'éclair, puis il sort de la brèche.
	check(finale.ascending and finale.holds(main.player.position), "un geyser de sève le soulève dans le creux")
	check(await _until(func(): return not finale.ascending, int(finale.ASCENT * 60.0) + 30), "il sort de la brèche")
	check(not finale.holds(main.player.position) and main.player.position.distance_to(finale.entrance()) < 2.0 and main.player.is_physics_processing(), "le joueur est remonté au pied de la graine")
	check(ending.title == Loc.game_name() and ending.title != "", "le générique : le seul nom du jeu")
	check(ending.title_k() < 1.0, "le nom pousse peu à peu dans l'herbe")
	ending.set_time(ending.duration() + 1.0)
	main.ground.finish_waves()
	check(main.ground.life_at(Regions.center("aube")) > 0.9 and main.ground.life_at(Regions.center("essai")) > 0.9, "le monde entier reverdit")
	check(not ending.active and ending.title_k() == 1.0 and not main.spawn_paused, "le nom est écrit, le jeu continue")
	await _steps(int(q.EPILOGUE_DELAY * 60.0) + 30)
	check(not ending.active and not objectives.epilogue_due(), "la fin ne revient pas")
	finale.descend()
	await _steps(5)
	check(finale.state == "vaincue" and not main.in_boss_fight() and finale.bloom > 0.99, "après la fin, le creux reste fleuri et paisible")

	print("Sauvegarde")
	var data: Dictionary = JSON.parse_string(JSON.stringify(save.capture(main)))
	check(int(data["version"]) == save.VERSION, "format %d" % save.VERSION)
	for k in ["finale_ouverte", "finale_vaincue", "fin_aventure_vue"]:
		check(data["game"]["flags"].get(k, false) == true, "drapeau « %s » sauvegardé" % k)
	# Une sauvegarde du format 4 qui avait vu l'ancienne fin (toutes les régions, texte de fin) :
	# l'épilogue n'est pas marqué vu, la finale s'ouvre au chargement.
	var old := {"format": "seve-save", "version": 4, "game": {"level": 22, "flags": {"fin_aventure_vue": true}}, "tree": {}, "world": {}}
	for id in Regions.ids():
		old["game"]["flags"][Regions.boss_flag(id)] = true
		old["game"]["flags"][Regions.heart_flag(id)] = true
		old["game"]["flags"][Regions.ending_flag(id)] = true
	var migrated: Dictionary = save._migrate(old.duplicate(true))
	check(int(migrated["version"]) == save.VERSION and not migrated["game"]["flags"].has("fin_aventure_vue"), "format 4 → %d : l'ancienne fin n'est plus « l'aventure finie »" % save.VERSION)
	save.apply(migrated, main)
	await _steps(3)
	check(finale.state == "ouverte" and game.flags.get("finale_ouverte", false), "la finale s'ouvre au chargement")
	var won := {"format": "seve-save", "version": 4, "game": {"flags": {"fin_aventure_vue": true, "finale_vaincue": true}}}
	check(save._migrate(won)["game"]["flags"].get("fin_aventure_vue", false), "une partie déjà finie le reste")

	Regions.set_extra_dirs([])
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
