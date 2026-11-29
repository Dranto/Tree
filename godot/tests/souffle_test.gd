## Test du Souffle (difficulté dynamique, scripts/assist.gd) et de la sève qui soigne :
## boss qui fatigue, Cœur qui cède, passe difficile, sève qui attend, intensité selon le mode,
## New Game+, robot coupé.
## Lancer : tools/godot.sh --headless -s res://tests/souffle_test.gd
extends SceneTree

const Assist = preload("res://scripts/assist.gd")
const Difficulty = preload("res://scripts/difficulty.gd")

var failures := 0
var main
var game
var settings


class FakeArena extends RefCounted:
	var region := "ronce"


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func near(a: float, b: float) -> bool:
	return absf(a - b) < 1e-4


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
	var cfg: Dictionary = Assist.cfg()

	print("Robot")
	check(Assist.disabled, "coupé pour les robots et les tests automatiques")
	check(Assist.strength() == 0.0, "intensité nulle quand il est coupé")
	var arena := FakeArena.new()
	Assist.note_boss_defeat(arena)
	check(Assist.boss_defeats(arena) == 0, "le robot ne compte pas ses défaites")
	Assist.disabled = false

	print("Boss qui fatigue")
	game.flags = {}
	check(near(Assist.boss_hp_mult(arena), 1.0) and Assist.boss_cracks(arena) == 0, "sans défaite : boss intact, sans fissure")
	for i in 3:
		Assist.note_boss_defeat(arena)
	var hp3 := 1.0 - 3.0 * float(cfg["boss_hp"])
	check(near(Assist.boss_hp_mult(arena), hp3), "3 défaites : vie × %.2f" % hp3)
	check(near(Assist.boss_damage_mult(arena), 1.0 - 3.0 * float(cfg["boss_damage"])), "3 défaites : dégâts réduits")
	check(Assist.boss_cracks(arena) == 3 - int(cfg["cracks_from"]) + 1, "fissures dès la %de défaite" % int(cfg["cracks_from"]))
	for i in 10:
		Assist.note_boss_defeat(arena)
	var hp_max := 1.0 - int(cfg["boss_max"]) * float(cfg["boss_hp"])
	check(near(Assist.boss_hp_mult(arena), hp_max), "plafond : vie × %.2f au plus bas" % hp_max)
	var other := FakeArena.new()
	other.region = "spore"
	check(near(Assist.boss_hp_mult(other), 1.0), "un autre boss n'est pas touché")
	Assist.note_boss_victory(arena)
	check(near(Assist.boss_hp_mult(arena), 1.0) and not game.flags.has(Assist.boss_key(arena)), "la victoire remet à zéro")

	print("Modes et New Game+")
	Assist.note_boss_defeat(arena)
	settings.difficulty = "difficile"
	check(Assist.strength() == 0.0 and near(Assist.boss_hp_mult(arena), 1.0), "Difficile coupe le Souffle")
	Assist.note_boss_defeat(arena)
	check(Assist.boss_defeats(arena) == 1, "Difficile ne compte pas les défaites")
	settings.difficulty = "facile"
	check(near(Assist.boss_hp_mult(arena), 1.0 - float(cfg["boss_hp"]) * 1.5), "Facile : effets × 1,5")
	settings.difficulty = "normal"
	var saved_cycle = game.cycle
	game.cycle = 2
	check(near(Assist.boss_hp_mult(arena), 1.0 - float(cfg["boss_hp"]) * float(cfg["cycle"])), "New Game+ : effets × %.1f" % float(cfg["cycle"]))
	game.cycle = saved_cycle
	Assist.note_boss_victory(arena)

	print("Cœur qui cède")
	var heart = main.all_hearts[0]
	check(near(heart.hold(), heart.hold_time), "sans échec : temps à tenir inchangé")
	Assist.note_heart_fail(heart.flag)
	Assist.note_heart_fail(heart.flag)
	check(near(heart.hold(), heart.hold_time * (1.0 - 2.0 * float(cfg["heart_hold"]))), "2 sièges perdus : temps à tenir raccourci")
	check(Assist.heart_wave_cut(heart.flag) == 2 * int(cfg["heart_wave"]), "2 sièges perdus : vagues allégées")
	Assist.note_heart_victory(heart.flag)
	check(near(heart.hold(), heart.hold_time), "la purification remet à zéro")

	print("Passe difficile")
	Assist.reset()
	Assist.note_death("ronce", 100.0)
	check(not Assist.struggling("ronce", 110.0), "une mort ne suffit pas en Normal")
	settings.difficulty = "facile"
	check(Assist.struggling("ronce", 110.0), "une mort suffit en Facile")
	settings.difficulty = "normal"
	Assist.note_death("ronce", 300.0)
	check(Assist.struggling("ronce", 310.0), "deux morts en 10 min dans la même région")
	check(not Assist.struggling("spore", 310.0), "pas dans une autre région")
	check(near(Assist.sap_loss_mult("ronce", 310.0), float(cfg["struggle_sap_loss"])), "perte de sève sur coup réduite")
	check(not Assist.struggling("ronce", 100.0 + float(cfg["struggle_window"]) + 1.0), "s'éteint après 10 min sans mourir")
	Assist.clear_struggle()
	check(not Assist.struggling("ronce", 310.0), "une victoire l'éteint")

	print("La sève soigne")
	var hc: Dictionary = Assist.heal_cfg()
	var per := float(hc["per_orb"])
	Assist.reset()
	check(near(Assist.sap_heal(100.0, 50.0, "ronce", 10.0), per * 100.0), "Normal : %.1f %% de la vie par essence" % (per * 100.0))
	check(Assist.sap_heal(100.0, 0.0, "ronce", 20.0) == 0.0, "rien à vie pleine (pas de trop-plein)")
	var total := 0.0
	for i in 40:
		total += Assist.sap_heal(100.0, 100.0, "ronce", 30.0)
	check(near(total, float(hc["per_second"]) * 100.0), "plafond par seconde (%.1f)" % total)
	settings.difficulty = "difficile"
	check(near(Assist.sap_heal(100.0, 50.0, "ronce", 40.0), per * 100.0 * float(hc["modes"]["difficile"])), "Difficile : soigne moins, mais soigne")
	settings.difficulty = "normal"
	Assist.note_death("ronce", 50.0)
	Assist.note_death("ronce", 60.0)
	check(near(Assist.sap_heal(100.0, 50.0, "ronce", 70.0), per * 100.0 * float(cfg["struggle_heal"])), "passe difficile : soigne davantage")
	Assist.reset()
	# Une vraie essence ramassée.
	var top: float = game.stats["max_hp"]
	main.player.hp = top * 0.5
	main.player.heal_block = 0.0
	var orb = main.Orb.new()
	orb.main = main
	orb.value = 1.0
	main.orbs_layer.add_child(orb)
	orb._collect()
	check(near(main.player.hp, top * 0.5 + top * per), "une essence ramassée soigne le héros")
	main.player.heal_block = 1.0
	var hp_before: float = main.player.hp
	var orb2 = main.Orb.new()
	orb2.main = main
	main.orbs_layer.add_child(orb2)
	orb2._collect()
	check(near(main.player.hp, hp_before), "rien pendant le soin bloqué d'un coup reçu")
	main.player.heal_block = 0.0

	print("Sève qui attend")
	Assist.reset()
	game.flags = {"seve_perdue": 50.0, "seve_perdue_x": 300.0, "seve_perdue_y": 0.0}
	game.xp = 20.0
	main.player_died()
	check(near(float(game.flags.get("seve_perdue", 0.0)), 50.0) and near(float(game.flags.get("seve_perdue_x", 0.0)), 300.0),
		"seconde mort avec moins de sève : la flaque d'avant reste")
	game.xp = 80.0
	main.player_died()
	check(near(float(game.flags.get("seve_perdue", 0.0)), 80.0), "seconde mort avec plus de sève : la nouvelle flaque la remplace")
	check(Assist.struggling(main.region_at(main.player.position), main.elapsed), "les morts comptent pour la passe difficile")
	settings.difficulty = "difficile"
	game.xp = 10.0
	main.player_died()
	check(near(float(game.flags.get("seve_perdue", 0.0)), 10.0), "Difficile : la seconde mort perd l'ancienne flaque, comme avant")

	settings.difficulty = saved_difficulty
	Assist.disabled = true
	print("souffle_test : %s" % ("OK" if failures == 0 else "%d ÉCHEC(S)" % failures))
	quit(1 if failures > 0 else 0)
