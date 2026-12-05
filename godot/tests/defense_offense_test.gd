## Test de la défense qui mord (Ronce, Racine, Sève) : statistiques au prorata d'une autre (« per »),
## riposte après un coup reçu, évènement « thorns » (même quand un bouclier boit le coup), trop-plein
## de sève (« overheal » → « overflow ») et onde mise à l'échelle d'une statistique (« scale »).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/defense_offense_test.gd
extends SceneTree

var MainScene
var Enemy

var failures := 0
var game
var main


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
		await physics_frame


func _spawn(pos: Vector2, power := 50.0):
	var e = Enemy.new()
	e.main = main
	e.position = pos
	e.setup(0, power)
	main.enemies_layer.add_child(e)
	main.enemies.append(e)
	return e


func _clear_enemies() -> void:
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()


## Pose ces effets comme s'ils venaient d'un nœud appris, et recalcule.
func _with(effects: Array) -> void:
	game.test_attack = effects
	game.recompute()


func _run() -> void:
	MainScene = load("res://scenes/main.tscn")
	Enemy = load("res://scripts/enemy.gd")
	game = root.get_node("Game")
	main = MainScene.instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(2)
	main.autotest = false
	main.spawn_timer = 1e9
	_clear_enemies()
	var p = main.player
	p.set_physics_process(false)
	p.position = Vector2.ZERO
	game.reset()

	print("Statistique au prorata d'une autre (« per »)")
	_with([])
	var base_dmg: float = game.stats["damage"]
	var base_thorns: float = game.stats["thorns"]
	_with([{"stat": "armor", "op": "add", "value": 0.4},
		{"stat": "damage", "op": "inc", "value": 0.005, "per": {"stat": "armor", "step": 0.01}, "text": "t"}])
	check(is_equal_approx(game.stats["damage"], base_dmg * 1.2), "+0,5 %% de dégâts par point d'armure : 40 %% d'armure → ×1,2 (%.2f)" % game.stats["damage"])
	_with([{"stat": "thorns", "op": "add", "value": 0.1, "per": {"stat": "max_hp", "step": 1}, "text": "t"}])
	check(is_equal_approx(game.stats["thorns"], base_thorns + 0.1 * game.stats["max_hp"]), "épines = 10 %% de la vie maximale (%.1f)" % game.stats["thorns"])
	_with([{"stat": "thorns", "op": "add", "value": 100},
		{"stat": "damage", "op": "inc", "value": 0.01, "per": {"stat": "thorns", "step": 1, "cap": 30}, "text": "t"}])
	check(is_equal_approx(game.stats["damage"], base_dmg * 1.3), "plafond « cap » : au plus 30 pas comptés")

	print("Riposte")
	_with([{"stat": "damage", "op": "inc", "value": 0.5, "if": {"state": "riposte"}}])
	var e = _spawn(Vector2(40, 0))
	await _frames(2)
	check(is_equal_approx(game.stats["damage"], base_dmg), "pas de riposte avant d'être touché")
	p.invuln = 0.0
	p.take_hit(1.0, e)
	p._physics_process(1.0 / 60.0)
	check(p.riposte_time > 2.5 and is_equal_approx(game.stats["damage"], base_dmg * 1.5), "touché : dégâts ×1,5 pendant la riposte")
	p.riposte_time = 0.0
	p._physics_process(1.0 / 60.0)
	check(is_equal_approx(game.stats["damage"], base_dmg), "la riposte retombe")

	print("Épines : évènement « thorns »")
	_with([{"stat": "thorns", "op": "add", "value": 20},
		{"on": "thorns", "do": "apply_status", "status": "saignement", "value": 1.0, "scale": "base", "duration": 3, "text": "t"}])
	e.bleed_stacks.clear()
	var hp0: float = e.hp
	p.invuln = 0.0
	p.hp = game.stats["max_hp"]
	p.take_hit(1.0, e)
	check(e.hp < hp0 and e.bleed_stacks.size() == 1, "les épines blessent l'agresseur et le font saigner")
	p.bark = 1000.0
	p.invuln = 0.0
	var hp_before: float = p.hp
	e.bleed_stacks.clear()
	p.take_hit(5.0, e)
	check(p.hp == hp_before and e.bleed_stacks.size() == 1, "un coup bu par l'écorce pique quand même")
	p.bark = 0.0

	print("Trop-plein de sève")
	_clear_enemies()
	await _frames(1)
	var foe = _spawn(Vector2(60, 0), 400.0)
	await _frames(2)
	_with([{"on": "overheal", "do": "overflow", "ratio": 1.0, "threshold": 0.1, "radius": 150, "factor": 2.0, "text": "t"}])
	p.heal_block = 0.0
	p.hp = game.stats["max_hp"]
	p.sap_charge = 0.0
	var foe_hp: float = foe.hp
	p.heal(game.stats["max_hp"] * 0.05)
	check(is_equal_approx(p.sap_charge, game.stats["max_hp"] * 0.05) and foe.hp == foe_hp, "le soin en trop remplit la réserve")
	p.heal(game.stats["max_hp"] * 0.06)
	check(p.sap_charge == 0.0 and foe.hp < foe_hp, "réserve pleine : elle éclate en onde")
	p.hp = game.stats["max_hp"] * 0.5
	p.heal(10.0)
	check(p.sap_charge == 0.0, "un soin sous la vie maximale ne remplit rien")
	# Vol de vie énorme sur les coups de l'onde : son soin en trop ne relance pas une onde (boucle sans
	# fin trouvée par le robot au cycle 2, pile d'appels saturée).
	_with([{"stat": "lifesteal", "op": "add", "value": 5.0},
		{"on": "overheal", "do": "overflow", "ratio": 1.0, "threshold": 0.1, "radius": 150, "factor": 2.0, "text": "t"}])
	p.position = Vector2.ZERO
	var crowd: Array = [foe]
	for i in 6:
		var c = _spawn(Vector2(40 + 10 * i, 20))
		c.max_hp = 1.0e7
		c.hp = c.max_hp
		c.speed = 0.0
		crowd.append(c)
	await _frames(1)
	p.hp = game.stats["max_hp"]
	p.sap_charge = 0.0
	var big = crowd[1]
	var big_hp: float = big.hp
	p.heal_block = 0.0
	p.heal(game.stats["max_hp"] * 0.2)
	# Une onde : 2 × la réserve (0,2 × vie max), au plus critique ; plusieurs ondes en chaîne, bien plus.
	var one_wave: float = 0.4 * game.stats["max_hp"] * float(game.stats.get("area_damage", 1.0)) * maxf(1.0, float(game.stats["crit_mult"]))
	check(big_hp - big.hp <= one_wave * 1.01 and p.sap_charge == 0.0, "l'onde et son vol de vie ne se relancent pas sans fin (%.0f dégâts, une onde ≤ %.0f)" % [big_hp - big.hp, one_wave])
	for c in crowd.slice(1):
		if is_instance_valid(c):
			c.queue_free()
	main.enemies = main.enemies.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())
	await _frames(1)

	print("Onde à l'échelle d'une statistique")
	_with([{"stat": "armor", "op": "add", "value": 0.5},
		{"on": "hurt", "do": "burst", "scale": "armor", "factor": 1.0, "radius": 200, "branch": "racine", "text": "t"}])
	foe_hp = foe.hp
	p.invuln = 0.0
	p.take_hit(1.0, null)
	check(foe.hp < foe_hp, "coup reçu : l'onde blesse selon l'armure")

	print("Coup mortel évité : une seule « survive » à la fois")
	_with([{"on": "lethal_hit", "do": "survive", "hp": 1, "invuln": 1, "cooldown": 60, "text": "t"},
		{"on": "lethal_hit", "do": "survive", "hp": 1.0e6, "invuln": 1, "cooldown": 60, "text": "t"}])
	p.invuln = 0.0
	p.hp = 1.0
	var deaths_before: int = main.deaths
	p.take_hit(1.0e5, null)
	check(p.hp == 1.0 and main.deaths == deaths_before, "le premier « survive » laisse à 1 point de vie")
	p.invuln = 0.0
	p.hp = 1.0
	p.take_hit(1.0e5, null)
	check(main.deaths == deaths_before and p.hp <= game.stats["max_hp"], "le second gardait sa recharge, sans dépasser la vie maximale (%.0f)" % p.hp)
	p.hp = game.stats["max_hp"]
	p.invuln = 0.0

	print("Flétri qui esquive : pas d'effets au coup")
	_with([])
	_clear_enemies()
	await _frames(1)
	var gl = main.spawn_enemy_kind("planeur", Vector2(120, 0), 50.0)
	gl.speed = 0.0
	gl.set_physics_process(false)
	gl.state = "vol"
	var At = load("res://scripts/attack.gd")
	check(not At.hit(main, gl, 10.0, "", {}), "en vol haut, le coup ne porte pas")
	p.hp = game.stats["max_hp"] * 0.5
	p.heal_block = 0.0
	p.bark = 0.0
	var hp_mid: float = p.hp
	var shot = main.spawn_projectile(gl.position, Vector2(10, 0), 30.0, 0)
	shot.attack = {"form": "graine", "sangsue": 1.0, "aubier": 1.0, "saignement": 1.0, "poison": 1.0}
	await _frames(3)
	print("    vie %.1f/%.1f écorce %.1f saignements %d poison %.1f tir vivant %s" % [p.hp, hp_mid, p.bark, gl.bleed_stacks.size(), gl.poison_time, is_instance_valid(shot)])
	# (la régénération rend un peu de vie pendant ces trois pas ; la sangsue en rendrait 30)
	check(p.hp - hp_mid < 5.0 and p.bark == 0.0 and gl.bleed_stacks.is_empty() and gl.poison_time <= 0.0,
		"le tir arrêté par l'esquive ne soigne pas, ne couvre pas d'écorce, ni saignement ni poison")
	gl.state = ""
	check(At.hit(main, gl, 1.0, "", {}), "posé, le coup porte")

	game.test_attack = []
	print("Échecs : %d" % failures)
	quit(1 if failures > 0 else 0)
