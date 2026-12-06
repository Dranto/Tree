## Test de la difficulté (jalon 4, tâche A) : la menace suit le niveau, la zone et les Cœurs
## purifiés mais jamais le temps passé ; plafonds d'apparition par zone ; courbe d'expérience ;
## choix Facile / Normal / Difficile.
## Lancer : tools/godot.sh --headless -s res://tests/difficulty_test.gd
extends SceneTree

const Difficulty = preload("res://scripts/difficulty.gd")
const Regions = preload("res://scripts/regions.gd")

var failures := 0
var main
var game
var settings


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


func _run() -> void:
	game = root.get_node("Game")
	settings = root.get_node("Settings")
	var saved_difficulty: String = settings.difficulty
	settings.difficulty = "normal"
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true      # ni sauvegarde lue ni écrite
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _steps(2)
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.player.set_physics_process(false)
	main.player.invuln = 1.0e9
	var deep: Vector2 = Vector2.from_angle(Regions.angle_of("ronce")) * 2400.0

	print("Menace")
	# Les vérifications ci-dessous portent sur la menace au niveau ; la menace sur les points d'arbre
	# (threat › points, activée dans les données) est vérifiée plus bas.
	var points_on: bool = bool(Difficulty.data()["threat"]["points"]["enabled"])
	Difficulty.data()["threat"]["points"]["enabled"] = false
	game.level = 20
	main.elapsed = 0.0
	var t0: float = main.threat(Vector2.ZERO)
	main.elapsed = 3600.0
	check(is_equal_approx(main.threat(Vector2.ZERO), t0), "une heure de jeu ne change pas la menace (%.2f)" % t0)
	check(is_equal_approx(main.power(), main.threat()), "power() reste un alias de threat() à la position du joueur")
	game.level = 1
	var t1: float = main.threat(Vector2.ZERO)
	check(is_equal_approx(t1, float(Difficulty.data()["threat"]["base"])), "au niveau 1 près de la graine, la menace vaut la base (%.2f)" % t1)
	check(t0 > t1, "la menace monte avec le niveau (%.2f → %.2f)" % [t1, t0])
	# Menace sur les points d'arbre (threat › points) : sans effet tant qu'elle est désactivée.
	var th: Dictionary = Difficulty.data()["threat"]
	check(points_on, "menace sur les points : activée dans les données")
	check(is_equal_approx(Difficulty.threat(20, 0.0, 0, 40), Difficulty.threat(20, 0.0, 0)), "désactivée : les points n'ont aucun effet")
	th["points"]["enabled"] = true
	var p12: float = Difficulty.threat(1, 0.0, 0, 12)
	var p30: float = Difficulty.threat(1, 0.0, 0, 30)
	var p45: float = Difficulty.threat(1, 0.0, 0, 45)
	check(is_equal_approx(p12, 1.0 + 0.1 * 11), "activée : jusqu'à « free » points la pente est linéaire (%.2f)" % p12)
	check(p30 - p12 > 0.1 * 18 and p45 - p30 > p30 - p12, "activée : la menace accélère au-delà de « free » (%.2f, %.2f, %.2f)" % [p12, p30, p45])
	var t999: float = Difficulty.threat(1, 1.0, 9, 999)
	if float(th["points"].get("soft", 0.0)) > 0.0:
		check(t999 > float(th["points"]["max"]) and t999 < 1.0 + 0.1 * 998 + float(th["points"]["quad"]) * 987.0 * 987.0, "activée : plafond doux, la menace monte encore au-delà de points › max, moins vite (%.1f)" % t999)
		check(Difficulty.threat(1, 1.0, 9, 80) - Difficulty.threat(1, 1.0, 9, 70) > 0.0, "activée : la menace monte encore entre 70 et 80 points")
	else:
		check(t999 <= float(th["points"]["max"]) + 0.001, "activée : plafond propre (points › max)")
	check(is_equal_approx(Difficulty.threat(50, 0.0, 0), 1.0 + 0.1 * 49), "activée sans points connus : retombe sur le niveau")
	# Expérience (scaling › xp_points, 5/12) : le surplus de menace dû aux points ne donne pas d'expérience.
	var p40: float = Difficulty.threat(30, 0.0, 0, 40)
	var l30: float = 1.0 + 0.1 * 29
	var share := float(Difficulty.data()["scaling"].get("xp_points", 1.0))
	check(Difficulty.points_surplus(40, 30) > 0.0, "40 points au niveau 30 : surplus de menace dû aux points (%.2f)" % Difficulty.points_surplus(40, 30))
	if share <= 0.0:
		check(is_equal_approx(Difficulty.xp_factor(p40, 40, 30), 1.0 + float(Difficulty.data()["scaling"]["xp"]) * (l30 - 1.0)), "l'expérience suit le niveau, pas les points (%.2f)" % Difficulty.xp_factor(p40, 40, 30))
	check(Difficulty.xp_factor(p40, 40, 30) <= 1.0 + float(Difficulty.data()["scaling"]["xp"]) * (p40 - 1.0) + 0.001, "l'expérience ne dépasse jamais celle de la menace")
	check(int(Difficulty.section("siege").get("wave_max", 0)) > 0 and int(Difficulty.section("siege").get("alive_max", 0)) > 0, "plafonds des sièges présents (siege › wave_max, alive_max)")
	th["points"]["enabled"] = false

	game.level = 20
	var t_deep: float = main.threat(deep)
	check(t_deep > t0, "la menace est plus forte au fond du roncier (%.2f) qu'à la graine (%.2f)" % [t_deep, t0])
	game.flags["ronce_coeur_purifie"] = true
	check(main.hearts_purified() == 1, "un Cœur purifié est compté")
	check(main.threat(deep) > t_deep, "un Cœur purifié fait monter la menace")
	game.flags.erase("ronce_coeur_purifie")
	game.level = 999
	check(main.threat(deep) <= float(Difficulty.data()["threat"]["max"]) + 0.001, "la menace a un plafond")
	game.level = 20

	print("Apparitions")
	check(Difficulty.spawn_cap(20, 0.0) < Difficulty.spawn_cap(20, 1.0), "moins d'ennemis à l'écran près de la graine (%d) qu'au fond du roncier (%d)" % [Difficulty.spawn_cap(20, 0.0), Difficulty.spawn_cap(20, 1.0)])
	check(Difficulty.spawn_burst(20, 0.0) <= Difficulty.spawn_burst(20, 1.0), "des salves plus grosses au fond du roncier")
	check(Difficulty.spawn_cap(99, 1.0) <= 120, "plafond absolu d'ennemis à l'écran")
	check(Difficulty.spawn_interval(1) > Difficulty.spawn_interval(20), "la cadence suit le niveau")
	check(Difficulty.spawn_interval(999) >= float(Difficulty.data()["spawn"]["interval_min"]), "la cadence a un plancher")
	var e = main.spawn_enemy_kind(0, deep, main.threat(deep))
	check(is_equal_approx(e.power, main.threat(deep)), "un ennemi né au fond du roncier reçoit la menace de cet endroit")
	check(e.xp_value > float(e.data["xp"]), "il donne plus d'expérience qu'un Flétri du début")

	print("Courbe d'expérience")
	game.level = 1
	var x1: float = game.xp_to_next()
	game.level = 20
	check(game.xp_to_next() > x1, "il faut plus d'expérience au niveau 20 qu'au niveau 1")
	check(is_equal_approx(game.xp_to_next(), Difficulty.xp_to_next(20)), "Game.xp_to_next lit difficulty.json")
	var ok := true
	for l in range(1, 30):
		ok = ok and Difficulty.target_minutes(l) > 0.0 and Difficulty.target_minutes(l) <= 3.0
	check(ok, "durée visée par niveau entre 0 et 3 minutes jusqu'au niveau 30")

	print("Coups reçus punis")
	var pz: Dictionary = Difficulty.punish()
	check(pz.has("stagger") and pz.has("sap_loss") and pz.has("heal_block") and pz.has("damage_per_level"), "difficulty.json › punish est renseigné")
	var pl = main.player
	game.level = 10
	game.xp = 40.0
	pl.invuln = 0.0
	pl.hp = game.stats["max_hp"]
	pl.heal_block = 0.0
	pl.stagger = 0.0
	var before_xp: float = game.xp
	var big_hit: float = game.stats["max_hp"] * 0.2
	pl.take_hit(big_hit, null)
	var expected_mult: float = 1.0 + float(pz["damage_per_level"]) * 9.0 + float(pz["damage_per_heart"]) * main.hearts_purified()
	check(is_equal_approx(game.stats["max_hp"] - pl.hp, big_hit * (1.0 - game.stats["armor"]) * expected_mult), "les dégâts reçus montent avec le niveau (× %.3f)" % expected_mult)
	check(pl.stagger > 0.0 and pl.stagger_slow() < 1.0, "un gros coup étourdit : vitesse × %.2f" % pl.stagger_slow())
	check(game.xp < before_xp, "un coup fait perdre de la sève (%.1f → %.1f)" % [before_xp, game.xp])
	check(game.xp >= 0.0 and game.level == 10, "la sève perdue ne fait jamais perdre un niveau")
	check(pl.heal_block > 0.0, "le soin est bloqué après un coup")
	var hp_now: float = pl.hp
	pl.heal(50.0)
	check(is_equal_approx(pl.hp, hp_now), "heal() ne soigne pas pendant le blocage")
	pl.heal(5.0, true)
	check(pl.hp > hp_now, "heal(force) passe outre (sanctuaire, niveau gagné)")
	pl.heal_block = 0.0
	hp_now = pl.hp
	pl.heal(5.0)
	check(pl.hp > hp_now, "le soin revient quand le blocage finit")
	pl.invuln = 0.0
	pl.stagger = 0.0
	pl.heal_block = 0.0
	game.xp = 40.0
	pl.take_hit(game.stats["max_hp"] * 0.005, null)
	check(pl.stagger == 0.0 and pl.heal_block == 0.0 and is_equal_approx(game.xp, 40.0), "une petite brûlure n'étourdit pas et ne coûte pas de sève")
	pl.invuln = 1.0e9
	check(Difficulty.boss_hp_factor("ronce") > 1.0 and Difficulty.boss_hp_factor("inconnue") == 1.0, "les boss régionaux ont plus de vie, une région inconnue × 1")
	print("Boss selon la puissance")
	check(Difficulty.boss_power_hp(12) == 1.0 and Difficulty.boss_power_damage(5) == 1.0, "jusqu'à 12 points gagnés, ni vie ni dégâts en plus")
	check(is_equal_approx(Difficulty.boss_power_hp(22), 1.15) and Difficulty.boss_power_hp(40) > 2.0, "vie ×1,15 à 22 points, plus de ×2 à 40 (%.2f)" % Difficulty.boss_power_hp(40))
	var pw: Dictionary = Difficulty.data()["bosses"]["power"]
	var soft := float(pw.get("soft_hp", pw.get("soft", 0.0)))
	if soft > 0.0:
		check(Difficulty.boss_power_hp(200) > float(pw["max_hp"]) and Difficulty.boss_power_hp(200) < 1.0 + float(pw["hp_quad"]) * 188.0 * 188.0, "plafond doux : au-delà de max_hp, la vie monte encore, moins vite (%.2f)" % Difficulty.boss_power_hp(200))
	else:
		check(is_equal_approx(Difficulty.boss_power_hp(200), float(pw["max_hp"])), "plafond de vie en dur (bosses › power › max_hp, soft_hp 0)")
	if float(pw.get("soft_damage", pw.get("soft", 0.0))) > 0.0:
		check(Difficulty.boss_power_damage(200) > float(pw["max_damage"]), "plafond doux des dégâts : au-delà de max_damage, ils montent encore (%.2f)" % Difficulty.boss_power_damage(200))
	else:
		check(is_equal_approx(Difficulty.boss_power_damage(200), float(pw["max_damage"])), "plafond de dégâts en dur (bosses › power › max_damage)")
	var cyc = root.get_node_or_null("Cycles")
	if cyc != null:
		var was: int = cyc.forced
		cyc.forced = 2
		check(is_equal_approx(Difficulty.boss_power_hp(200), float(pw["max_hp"])), "New Game+ : cycles.json › boss_soft_hp 0 garde la vie des boss au plafond (%.2f)" % Difficulty.boss_power_hp(200))
		cyc.forced = was
	check(Difficulty.soft_cap(5.0, 12.0, 0.5) == 5.0 and is_equal_approx(Difficulty.soft_cap(20.0, 12.0, 0.5), 16.0) and Difficulty.soft_cap(20.0, 12.0, 0.0) == 12.0, "soft_cap : rien sous le plafond, soft × la pente au-delà, 0 = plafond en dur")
	check(Difficulty.boss_power_damage(40) < Difficulty.boss_power_hp(40), "les dégâts montent moins vite que la vie")
	print("Verrou de phase")
	var lock_off: bool = Difficulty.phase_lock_off
	Difficulty.phase_lock_off = false
	check(Difficulty.phase_lock_on() and Difficulty.phase_lock_min_time() > 0.0, "actif en jeu, avec une durée minimale par phase")
	Difficulty.phase_lock_off = true
	check(not Difficulty.phase_lock_on(), "coupé pour les tests automatiques")
	Difficulty.phase_lock_off = lock_off
	game.level = 20

	print("Choix de difficulté")
	var p: float = main.threat(Vector2.ZERO)
	var base = main.spawn_enemy_kind(0, Vector2(500, 0), p)
	for id in ["facile", "difficile"]:
		settings.set_difficulty(id)
		var m: Dictionary = Difficulty.mode(id)
		var x = main.spawn_enemy_kind(0, Vector2(500, 0), p)
		check(is_equal_approx(x.max_hp, base.max_hp * float(m["hp"])), "%s : vie × %.2f" % [m["name"], float(m["hp"])])
		check(is_equal_approx(x.damage, base.damage * float(m["damage"])), "%s : dégâts × %.2f" % [m["name"], float(m["damage"])])
	settings.set_difficulty("n'importe quoi")
	check(settings.difficulty == "normal", "une difficulté inconnue revient à Normal")
	check(Difficulty.mode_name("facile") == "Facile" and Difficulty.mode_name("difficile") == "Difficile", "noms des modes")
	check(Difficulty.validate().is_empty(), "difficulty.json est valide")

	settings.difficulty = saved_difficulty
	print("difficulty_test : %s" % ("OK" if failures == 0 else "%d ÉCHEC(S)" % failures))
	quit(1 if failures > 0 else 0)
