## Robot d'aventure : une nouvelle partie jouée d'un bout à l'autre par le robot de zone
## (scripts/zone_bot.gd) : les régions l'une après l'autre, dans l'ordre d'un joueur (de la plus
## facile à la plus dure), chaque Cœur assiégé, chaque boss battu, puis la finale quand le jeu en a
## une (main.finale, puis la fin jouée dans le monde : main.quest_ui.world_ending). À chaque étape principale
## accomplie, et à la fin de chaque région, la partie est sauvegardée puis rechargée : elle doit
## être retrouvée à l'identique et rester cohérente (Cœurs, arènes, objectifs, finale).
##
## Blocages signalés clairement (BLOCAGE …) et fatals, sauf avec --continue-on-block, qui force la
## région bloquée (drapeaux posés) pour voir la suite :
## - objectif inatteignable : aucun objectif principal accompli pendant STALL secondes de jeu ;
## - boss qui ne meurt pas : un combat de boss plus long que BOSS_MAX secondes ;
## - joueur coincé : il ne bouge presque pas pendant STUCK_TIME secondes alors qu'il a un but ;
## - région trop longue (REGION_MAX), trop de morts (DEATHS_MAX) ;
## - sauvegarde ou chargement qui casse : reprise différente de la partie sauvegardée, état incohérent.
##
## Lancer : tools/aventure.sh (voir le README), ou à la main :
##   tools/godot.sh --headless --fixed-fps 60 -s res://tests/aventure_test.gd -- --autotest=aventure[:<build>] --seed=1
## Options : --variante=N (le N-ième build de chaque autre branche, 0 par défaut), --ordre=a,b,c,
## --jusqua=<région> (s'arrête après cette région), --continue-on-block, --niveau-max=N (niveau offert
## au robot dans la première région, CAP_BASE par défaut), --demo (la démo : Ronce seule, puis sa fin).
## Sauvegarde dans user://tests/ : la partie du joueur n'est pas touchée.
##
## Cycle 2 (jalon 14 R) : « --cycle=2 » part d'une sauvegarde de fin d'aventure (cycle 1, finale vaincue,
## fin vue : « --depuis=<chemin> », par défaut tests/fixtures/aventure/fin_cycle1_v<variante>.json, variantes 1 et 2 ; {v} = variante), tient le fruit de
## la graine comme un joueur, recharge la scène (comme Cycles.start_next) puis rejoue toutes les régions et
## la finale au cycle 2 (boss exaltés), avec les mêmes détections de blocage. Pour fabriquer cette
## sauvegarde : tools/aventure.sh --sauver-fin='user://tests/fin_v{v}.json' (un passage du cycle 1 ; {v} =
## variante, {s} = graine).
##
## La descente (jalon 15) : la finale vaincue, le robot attend que le puits s'ouvre, descend, passe chaque
## étage par sa faille jusqu'au fond (une reprise à chaque étage), puis la fin se joue au fond.
## « --etage=N » : la descente seule, d'une partie neuve posée à l'étage N (sans jouer la surface).
extends SceneTree


const DT := 1.0 / 60.0
const Regions = preload("res://scripts/regions.gd")
## Démo (« -- --demo », jalon 12 E) : seulement les régions de la démo, puis la fin de démo.
const Demo = preload("res://scripts/demo.gd")
## Ordre d'un joueur, de la région la plus facile à la plus dure (les autres, dans l'ordre des secteurs, ensuite).
const ORDER := ["ronce", "spore", "aube", "vent", "seve", "racine"]
## Secondes de jeu sans objectif principal accompli au-delà desquelles c'est un blocage.
const STALL := 900.0
## Durée maximale d'un combat de boss, d'une région entière, et nombre de morts maximal par région.
const BOSS_MAX := 420.0
const REGION_MAX := 3000.0
const DEATHS_MAX := 40
## Joueur coincé : déplacement inférieur à STUCK_DIST pendant STUCK_TIME secondes.
const STUCK_TIME := 60.0
const STUCK_DIST := 60.0
## Niveau au-delà duquel le robot ne reçoit plus d'expérience en plus : il suit le niveau d'un joueur
## qui enchaîne les régions (cap = CAP_BASE + CAP_STEP × régions déjà faites).
const CAP_BASE := 20
const CAP_STEP := 3
## Durée maximale de la finale (combat, épilogue et générique compris).
const FINALE_MAX := 900.0
## Sauvegarde de fin d'aventure de départ du cycle 2 (voir « --cycle=2 »).
const END_FIXTURE := "res://tests/fixtures/aventure/fin_cycle1_v{v}.json"

var failures := 0
## Niveau offert au robot dans la première région (CAP_BASE, ou « --niveau-max=N »).
var cap_base := CAP_BASE
var game
var obj
var save
var main
var bot
var seed_n := 1
var path := ""
var t := 0.0
var last_progress := 0.0
var pending_reload := ""
var order: Array = []
var idx := 0
var variant := 0
var first_build := ""
var stop_after := ""
var keep_going := false
var reloads := 0
var deaths_before := 0
var boss_fight_time := 0.0
var _log_next := 0.0
## Journal de chaque région : id -> {debut, fin, niveau_debut, niveau_fin, morts, boss, forcee…}.
var report: Dictionary = {}
var blocks: Array = []
## Défauts vus pendant le jeu : nom -> [nombre, première fois (s)].
var _stuck_pos := Vector2.INF
var _stuck_since := 0.0
var _region_start_deaths := 0
var _boss_total := 0.0
var _finale_start := -1.0
var _finale_done := false
var stopping := false
## « --sauver-fin=<chemin> » : la sauvegarde de fin d'aventure (cycle 1, finale vaincue) est copiée là.
var save_end_to := ""
## « --cycle=N » (N ≥ 2) : le cycle joué ; « --depuis=<chemin> » : la sauvegarde de fin du cycle 1.
var cycle_n := 1
## « --etage=N » (N ≥ 1, jalon 15) : la descente seule, d'une partie neuve posée à l'étage N (Etages.forced)
## jusqu'au fond et à la fin de l'aventure, sans jouer la surface.
var etage_n := 0
## Secondes au plus pour finir l'épreuve de la Larve aveugle (étage I).
const LARVE_MAX := 240

## Secondes au plus pour tenir la greffe de l'étage II.
const GREFFE_MAX := 240
var etages
## La descente a été jouée (du puits de la surface ou de l'étage imposé jusqu'au fond).
var _descente_done := false
var from_path := ""
var cycles
var _next_data: Dictionary = {}
var _next_n := 0
var _started_signals: Array = []
## Dernière phase de boss vue (pour le journal des phases, dont la phase exaltée).
var _boss_phase := 0
var _boss_phases: Dictionary = {}
var _wall_start := 0
## Sonde de mesure d'équilibrage (tests/balance_probe.gd) : ne change rien au jeu.
var probe = load("res://tests/balance_probe.gd").new()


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
		await process_frame


## Greffe au sol (graft_pickup.gd) : les scripts du jeu se chargent à l'exécution.
func _is_graft(n) -> bool:
	return n.get("graft_id") != null


func _new_main(resume := "") -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.zone_bot = bot
	main.resume_from = resume
	root.add_child(main)
	# Le robot joue les combats de boss pour de vrai : verrou de phase actif comme en jeu.
	main.Difficulty.phase_lock_off = false
	await _frames(3)


func _args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest=aventure:"):
			first_build = a.trim_prefix("--autotest=aventure:")
		elif a.begins_with("--variante="):
			variant = int(a.trim_prefix("--variante="))
		elif a.begins_with("--ordre="):
			for r in a.trim_prefix("--ordre=").split(","):
				if r != "":
					order.append(r)
		elif a.begins_with("--jusqua="):
			stop_after = a.trim_prefix("--jusqua=")
		elif a.begins_with("--niveau-max="):
			cap_base = int(a.trim_prefix("--niveau-max="))
		elif a == "--continue-on-block":
			keep_going = true
		elif a.begins_with("--cycle="):
			cycle_n = int(a.trim_prefix("--cycle="))
		elif a.begins_with("--depuis="):
			from_path = a.trim_prefix("--depuis=")
		elif a.begins_with("--sauver-fin="):
			save_end_to = a.trim_prefix("--sauver-fin=")
		elif a.begins_with("--etage="):
			etage_n = int(a.trim_prefix("--etage="))


## Régions jouées : l'ordre demandé (ou ORDER), complété par les autres régions du monde.
func _order() -> Array:
	var out: Array = []
	if Demo.active():
		# Démo : ses régions seules (Ronce), dans l'ordre demandé s'il y en a un.
		for r in (order if not order.is_empty() else ORDER):
			if r in Demo.regions() and not r in out:
				out.append(r)
		for r in Demo.regions():
			if not r in out:
				out.append(r)
		return out
	for r in (order if not order.is_empty() else ORDER):
		if Regions.exists(r) and not r in out:
			out.append(r)
	for r in Regions.ids():
		if not r in out:
			out.append(r)
	return out


## Build du robot pour une région : celui demandé (« --autotest=aventure:<build> ») s'il joue la
## branche de la région, sinon le N-ième build de cette branche (--variante).
func _build_for(region: String) -> String:
	var all: Dictionary = load("res://scripts/build_bot.gd").load_all()
	var branch := Regions.branch_of(region)
	if first_build != "" and all.has(first_build) and str(all[first_build].get("branch", "")) == branch:
		return first_build
	var mine: Array = []
	for k in all:
		if str(all[k].get("branch", "")) == branch:
			mine.append(k)
	if mine.is_empty():
		return all.keys()[0] if not all.is_empty() else "fouet"
	return mine[variant % mine.size()]


func _region() -> String:
	return order[idx] if idx < order.size() else ""


func _start_region() -> void:
	var r := _region()
	bot.set_region(r, _build_for(r))
	bot.level_cap = cap_base + CAP_STEP * idx
	_region_start_deaths = deaths_before + main.deaths
	_boss_total = 0.0
	last_progress = t
	_stuck_pos = Vector2.INF
	report[r] = {"debut": t, "niveau_debut": game.level, "build": bot.builder.name, "reprises": 0,
		"boss": 0.0, "forcee": false}
	probe.begin_region(r, bot.builder.name)
	print("AVENTURE %4d s  région %d/%d : %s, build « %s », niveau %d" % [int(t), idx + 1, order.size(), r, bot.builder.name, game.level])


func _run() -> void:
	_wall_start = Time.get_ticks_msec()
	game = root.get_node("Game")
	obj = root.get_node("Objectives")
	save = root.get_node("SaveGame")
	_args()
	seed_n = game.forced_seed if game.forced_seed >= 0 else 1
	path = "user://tests/aventure_%d_%d.json" % [seed_n, variant]
	save.delete_save(path)
	game.reset()
	order = _order()
	if Demo.active() and stop_after == "":
		stop_after = order[order.size() - 1]
	bot = load("res://scripts/zone_bot.gd").new("fouet", order[0])
	cycles = root.get_node("Cycles")
	if cycle_n >= 2:
		# Le cycle se choisit par le fruit, pas par « --cycle » (lu aussi par Cycles : on le laisse au jeu).
		cycles.forced = -1
		cycles.on_next = _on_next_cycle
		game.cycle_started.connect(func(n): _started_signals.append(n))
		if not await _begin_cycle():
			print("RÉSULTAT : %d échec(s)" % failures)
			quit(1)
			return
	else:
		await _new_main()
	etages = root.get_node("Etages")
	if etage_n > 0:
		# Descente seule : pas de région à jouer.
		idx = order.size()
		stop_after = "étage %d" % etage_n
		_begin_finale()
	obj.completed.connect(_on_completed)
	print("AVENTURE graine %d : %s, régions %s" % [seed_n, "cycle %d" % game.cycle if cycle_n >= 2 else "nouvelle partie", " > ".join(order)])
	if etage_n <= 0:
		_start_region()

	while true:
		await physics_frame
		if main == null or not is_instance_valid(main):
			break
		if not paused:
			t += DT
		_track()
		if main.quest_ui.fanfare.active:
			await _ending()
			continue
		var epi = main.quest_ui.get("world_ending")
		if epi != null and epi.active:
			await _epilogue(epi)
			continue
		if pending_reload != "":
			var why := pending_reload
			pending_reload = ""
			await _reload(why)
		if _descente_due():
			if not await _descente():
				break
			continue
		if idx >= order.size():
			if _finale_over():
				break
			if _finale_blocked():
				break
			continue
		var reason := _blocked()
		if reason != "":
			_block(reason)
			if keep_going and idx < order.size():
				await _force_region()
				continue
			break
		if _region_done():
			await _finish_region()
			if stopping:
				print("AVENTURE : arrêt demandé après %s" % stop_after)
				break

	await _final()
	var seconds := (Time.get_ticks_msec() - _wall_start) / 1000
	print("AVENTURE graine %d : %d s de jeu (%d s de calcul), niveau %d, %d morts, %d reprises" % [seed_n, int(t), seconds, game.level, deaths_before + (main.deaths if main != null and is_instance_valid(main) else 0), reloads])
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	if save_end_to != "" and main != null and is_instance_valid(main) and game.flags.get("finale_vaincue", false):
		save_end_to = save_end_to.replace("{v}", str(variant)).replace("{s}", str(seed_n))
		var ok: bool = save.save_now(main, save_end_to)
		print("AVENTURE : sauvegarde de fin d'aventure %s : %s" % [save_end_to, "écrite" if ok else "ÉCHEC"])
	save.delete_save(path)
	quit(1 if failures > 0 else 0)


# --- Cycle 2 : de la fin du cycle 1 au fruit, puis au monde remis à neuf ---

## Crochet de Cycles.start_next : le robot garde les données du monde remis à neuf et recharge lui-même.
func _on_next_cycle(n: int, data: Dictionary) -> void:
	_next_n = n
	_next_data = data


## La sauvegarde de fin d'aventure est chargée, le héros tient le fruit de la graine, la scène est
## rechargée au cycle suivant. Faux (et BLOCAGE) si le fruit n'est pas cueilli.
func _begin_cycle() -> bool:
	var src := (from_path if from_path != "" else END_FIXTURE).replace("{v}", str(variant if variant in [1, 2] else 2))
	if not FileAccess.file_exists(src):
		print("  ÉCHEC pas de sauvegarde de fin d'aventure : %s (la fabriquer avec tools/aventure.sh --sauver-fin=…)" % src)
		failures += 1
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(src))
	f.close()
	await _new_main(path)
	print("Fin du cycle 1 (%s)" % src)
	var lvl: int = game.level
	var nodes: int = game.allocated.size()
	var grafts_before: Array = game.graft_inventory.duplicate()
	var crown_before: int = game.crown_size()
	check(game.cycle == 1 and not cycles.exalted(), "la sauvegarde est au cycle 1 (cycle %d)" % game.cycle)
	check(game.flags.get("finale_vaincue", false) and Regions.all_purified(game.flags), "toutes les régions purifiées, finale vaincue")
	check(game.flags.get("fin_aventure_vue", false), "la fin de l'aventure a été vue")
	var fruit = main.cycle_fruit
	for i in 240:
		if fruit.grown >= 1.0:
			break
		await physics_frame
	var we = main.quest_ui.get("world_ending")
	check(fruit != null and fruit.ripe() and fruit.grown >= 1.0, "le fruit de la graine est mûr (ripe %s, pousse %.2f, fin en cours %s)" % [fruit.ripe(), fruit.grown, we != null and we.active])
	# Le héros va au fruit et s'y tient (le vrai contact : cycle_fruit.gd › _physics_process).
	bot.hold = true   # le robot ne bouge pas : le héros se tient sur le fruit
	main.player.position = fruit.position + Vector2(8.0, 6.0)
	main.player.hp = float(game.stats.get("max_hp", 100.0))
	var waited := 0
	while _next_n == 0 and waited < 600:
		await physics_frame
		waited += 1
	check(_next_n == 2 or _next_n == game.cycle, "le fruit est cueilli en %.1f s : cycle %d" % [waited / 60.0, _next_n])
	if _next_n == 0:
		_block("le fruit n'est pas cueilli après 10 s au contact")
		return false
	_boss_phases.clear()
	var data := _next_data
	var n := _next_n
	save.write(data, path)
	var old = main
	root.remove_child(old)
	old.free()
	game.reset()
	_started_signals.clear()
	await _new_main(path)
	await _frames(6)
	bot.hold = false
	print("Cycle %d commencé" % n)
	check(game.cycle == n and cycles.current() == n and cycles.exalted(), "cycle %d, exalté" % n)
	check(_started_signals == [n], "Game.cycle_started(%d) émis une fois après le rechargement (%s)" % [n, str(_started_signals)])
	check(game.level == lvl and game.allocated.size() == nodes, "niveau %d et %d nœuds gardés (niveau %d, %d nœuds)" % [lvl, nodes, game.level, game.allocated.size()])
	check(_graft_ids({"inventory": game.graft_inventory, "ground": []}) == _graft_ids({"inventory": grafts_before, "ground": []}), "greffes gardées")
	check(game.crown_size() >= crown_before, "couronne gardée (%d emplacements, avant %d)" % [game.crown_size(), crown_before])
	check(not game.flags.get("finale_vaincue", false) and not Regions.all_purified(game.flags) and Regions.hearts_done("ronce", game.flags) == 0, "Cœurs, boss et finale remis à zéro")
	check(main.player.position.length() < 10.0, "le héros repart de la graine")
	check(main.finale.state == "fermee", "la brèche de la graine est refermée")
	for r in Regions.ids():
		check(main.arenas[r].state == "fermee", "arène %s fermée" % r)
	_coherence("début du cycle %d" % n)
	deaths_before = 0
	reloads = 0
	_epilogue_seen = false
	_finale_done = false
	_finale_start = -1.0
	return true


func _on_completed(id: String) -> void:
	var o: Dictionary = obj.get_def(id)
	print("AVENTURE %4d s  objectif accompli : %s (niveau %d)" % [int(t), id, game.level])
	if o.get("main", false):
		last_progress = t
		# Quitter et reprendre à chaque étape de l'aventure.
		pending_reload = "après « %s »" % id


# --- Suivi et détection des blocages ---

func _fighting() -> bool:
	return main.in_boss_fight() or (main.get("finale") != null and main.finale.in_combat())


## Démo : instants où le héros s'est trouvé derrière la ronce qui ferme les autres régions.
var _demo_outside := 0


func _track() -> void:
	if not paused:
		probe.step(main, DT, game, t)
	if Demo.active() and not Demo.allowed(main.player.position, 0.0) and not finale_holds_player():
		_demo_outside += 1
	if _fighting():
		boss_fight_time += DT
		_boss_total += DT
		_log_boss_phase()
	else:
		boss_fight_time = 0.0
		_boss_phase = 0
	if t >= _log_next:
		_log_next += 60.0
		var cur: Dictionary = obj.current(_region()) if idx < order.size() else obj.current()
		print("AVENTURE %4d s  %-6s niveau %2d  objectif %-16s robot : %-30s vie %d/%d  morts %d  à %d px de la graine" % [int(t), _region() if idx < order.size() else "finale", game.level, cur.get("id", "—"), bot.goal, int(main.player.hp), int(game.stats["max_hp"]), deaths_before + main.deaths, int(main.player.position.length())])


## Phases du boss vues pendant le combat (la phase exaltée du cycle 2 en fait partie) : une ligne par phase.
func _log_boss_phase() -> void:
	var a = main.active_arena()
	if a == null or a.get("boss") == null or not is_instance_valid(a.boss):
		return
	var ph: int = int(a.boss.get("phase") if a.boss.get("phase") != null else 0)
	if ph == _boss_phase:
		return
	_boss_phase = ph
	var where: String = _region() if idx < order.size() else "finale"
	var exalted: bool = a.boss.has_method("is_exalted_phase") and a.boss.is_exalted_phase()
	print("AVENTURE %4d s  boss %s : phase %d%s (cycle %d)" % [int(t), where, ph, " EXALTÉE" if exalted else "", game.cycle])
	var seen: Array = _boss_phases.get(where, [])
	if not ph in seen:
		seen.append(ph)
	_boss_phases[where] = seen


## Raison d'un blocage de la région en cours, "" sinon.
func _blocked() -> String:
	var r := _region()
	var cur: Dictionary = obj.current(r)
	var info := "objectif « %s », robot : %s, niveau %d, %d points, %d nœuds appris, position %s" % [cur.get("id", "—"), bot.goal, game.level, game.points, game.allocated.size(), main.player.position.round()]
	if t - last_progress > STALL:
		if bot.goal.begins_with("apprendre"):
			info += "\n    " + _learn_debug()
		return "objectif inatteignable ? aucun objectif principal accompli depuis %d s (%s)" % [int(t - last_progress), info]
	if boss_fight_time > BOSS_MAX:
		return "le boss ne meurt pas : combat de plus de %d s (%s)" % [int(BOSS_MAX), info]
	if t - float(report[r]["debut"]) > REGION_MAX:
		return "région trop longue : plus de %d s (%s)" % [int(REGION_MAX), info]
	var deaths: int = deaths_before + main.deaths - _region_start_deaths
	if deaths > DEATHS_MAX:
		return "trop de morts dans la région : %d (%s)" % [deaths, info]
	# Joueur coincé : pas de progrès sur la carte alors que le robot a un but, hors combat et repli.
	var p: Vector2 = main.player.position
	var moving_goal: bool = not _fighting() and not main.hud.death_screen.is_showing() and bot.goal != "" \
		and not bot.goal.begins_with("apprendre") and not bot.goal.begins_with("monter") and not bot.hold
	if not moving_goal or _stuck_pos == Vector2.INF or p.distance_to(_stuck_pos) > STUCK_DIST:
		_stuck_pos = p
		_stuck_since = t
	elif t - _stuck_since > STUCK_TIME:
		return "joueur coincé : il n'a pas bougé de %d px en %d s (%s)" % [STUCK_DIST, STUCK_TIME, info]
	return ""


## Pourquoi le robot n'apprend pas le nœud suivant : chemin, nœuds acquis, nœuds apprenables.
func _learn_debug() -> String:
	var TP = load("res://scripts/tree_planner.gd")
	var out := []
	for uid in bot.builder.targets.slice(0, 2):
		var id: int = game.tree.id_for_uid(uid)
		if id < 0:
			out.append("%s : absent" % uid)
			continue
		var path: Array = TP.shortest_path(game.tree, game.allocated, id)
		var avail := path.filter(func(n): return game.can_allocate(n))
		out.append("%s : acquis %s, chemin %s, apprenables %s" % [uid, game.allocated.has(id), path.map(func(n): return game.tree.nodes[n]["uid"]), avail.size()])
	var bi: int = Content_tree_branches().find(Regions.branch_of(_region()))
	for n in game.tree.nodes:
		if n["branch"] == bi and n["type"] == "keystone":
			var path: Array = TP.shortest_path(game.tree, game.allocated, n["id"])
			var locks := path.map(func(m): return "%s=%s" % [game.tree.nodes[m]["uid"], game.lock_reason(m)])
			out.append("nœud clé %s : acquis %s, verrou %s, chemin %s" % [n["uid"], game.allocated.has(n["id"]), game.lock_reason(n["id"]), locks])
	return "cibles du build « %s » : %s" % [bot.builder.name, " | ".join(out)]


func Content_tree_branches() -> Array:
	return load("res://scripts/content.gd").tree().get("branches", [])


func _block(reason: String) -> void:
	var r := _region() if idx < order.size() else "finale"
	print("  BLOCAGE [%s] %s" % [r, reason])
	blocks.append("%s : %s" % [r, reason])
	failures += 1


## --continue-on-block : la région bloquée est forcée (drapeaux posés) pour jouer la suite.
func _force_region() -> void:
	var r := _region()
	print("AVENTURE : région %s forcée (drapeaux du Cœur, du boss et de la fin) pour continuer" % r)
	game.flags[Regions.heart_flag(r)] = true
	game.flags[Regions.boss_flag(r)] = true
	game.flags[Regions.ending_flag(r)] = true
	report[r]["forcee"] = true
	# Objectifs rattrapés avant la sauvegarde : sinon le chargement les pose (« obj_coeur ajouté »).
	# Sans bruit, comme au chargement.
	obj._catch_up = true
	obj.check()
	await _reload("région %s forcée" % r)
	await _finish_region()


func _region_done() -> bool:
	var r := _region()
	var cur: Dictionary = obj.current(r)
	# L'objectif commun de la finale (cible « finale ») n'appartient à aucune région : il suit la dernière.
	if not cur.is_empty() and str(cur.get("target", {}).get("type", "")) != "finale":
		return false
	if not game.flags.get(Regions.ending_flag(r), false):
		return false
	for g in main.orbs_layer.get_children():
		if _is_graft(g):
			return false
	return true


func _finish_region() -> void:
	var r := _region()
	var rep: Dictionary = report[r]
	rep["fin"] = t
	rep["niveau_fin"] = game.level
	rep["morts"] = deaths_before + main.deaths - _region_start_deaths
	rep["boss"] = _boss_total
	print("AVENTURE %4d s  région %s finie en %d s, niveau %d → %d, %d morts, combats de boss %d s%s" % [int(t), r, int(t - float(rep["debut"])), rep["niveau_debut"], game.level, rep["morts"], int(_boss_total), " (FORCÉE)" if rep["forcee"] else ""])
	probe.end_region()
	for line in probe.report(game):
		print("PARTIEL " + line)
	await _reload("région %s purifiée" % r)
	idx += 1
	if stop_after != "" and r == stop_after:
		stopping = true
		return
	if idx >= order.size():
		_begin_finale()
		return
	_start_region()


# --- Finale ---

func _begin_finale() -> void:
	_finale_start = t
	last_progress = t
	_stuck_pos = Vector2.INF
	bot.finale = true
	bot.goal = ""
	probe.begin_region("finale", "finale")
	var f = main.get("finale")
	if f == null:
		print("AVENTURE : pas de finale dans ce jeu (main.finale absent) : l'aventure s'arrête au dernier boss")
	else:
		print("AVENTURE %4d s  finale : état « %s »" % [int(t), f.state])


func _finale_over() -> bool:
	var f = main.get("finale")
	if f == null:
		return true
	if _finale_done:
		return true
	if game.flags.get("finale_vaincue", false) or etage_n > 0:
		# Fin et générique dans le monde (au fond depuis le jalon 15) : le jeu les lance seul ; le robot
		# les passe (voir _epilogue).
		var epi = main.quest_ui.get("world_ending")
		if epi == null or (not epi.active and t - _finale_start > 1.0 and _epilogue_seen):
			_finale_done = true
			return true
	return false


var _epilogue_seen := false


# --- La descente (jalon 15) ---

## La descente est à jouer : la Flétrissure de surface vaincue (ou un étage imposé), la fin pas vue.
func _descente_due() -> bool:
	if _descente_done or etages == null or not etages.active():
		return false
	if game.flags.get("fin_aventure_vue", false):
		return false
	return etage_n > 0 or game.flags.get("finale_vaincue", false)


## Épreuve de l'étage (jalon 15 P3, la remontée de sève) : le robot suit le chemin de la goutte (le
## départ, les étapes, la faille) sur des points secs, puis attend la marée haute à la faille.
func _epreuve(em) -> void:
	var tr = em.trial
	print("AVENTURE %4d s  épreuve de l'étage %d" % [int(t), game.etage])
	bot.hold = true
	var route: Array = tr.route()
	for i in route.size():
		var last: bool = i == route.size() - 1
		# Le départ et les étapes : quelques images ; la faille : jusqu'à la marée haute (90 s).
		for f in (60 * 90 if last else 8):
			if not is_instance_valid(tr) or tr.is_queued_for_deletion():
				break
			main.player.position = route[i]
			await _frames(1)
	for f in 30:
		await _frames(1)
	bot.hold = false
	check(not is_instance_valid(tr) and em.rift_open(), "épreuve : la goutte est versée, la faille s'ouvre")


## Du puits de la surface jusqu'au fond, un étage après l'autre (le puits, puis la faille de chaque
## étage), avec une reprise de la sauvegarde à chaque étage. La fin se joue ensuite au fond (_epilogue).
## Faux (et BLOCAGE) si un passage ne se fait pas.
func _descente() -> bool:
	_descente_done = true
	print("AVENTURE %4d s  descente : depuis l'étage %d" % [int(t), game.etage])
	if game.etage == 0:
		# Le puits s'ouvre seul après la finale (remontée de sous la graine comprise).
		for i in 60 * 20:
			if game.flags.get(etages.WELL_OPEN, false) and main.etage_map.open_k >= 1.0:
				break
			await _frames(1)
		check(game.flags.get(etages.WELL_OPEN, false), "descente : le sol s'est ouvert sous la graine")
		check(not main.quest_ui.world_ending.active and not game.flags.get("fin_aventure_vue", false), "descente : pas de générique à la surface")
	var guard := 0
	while game.etage < etages.FOND and guard < etages.LAST + 2:
		guard += 1
		var em = main.etage_map
		var from: int = game.etage
		if from == 1 and not game.flags.get(etages.flag(1, "larve"), false) and main.etage_larve.wanted():
			await _larve()

		if from == 2 and not game.flags.get(etages.flag(2, "greffe"), false) and main.etage_greffe.wanted():
			await _greffe()
		if from > 0 and not em.rift_open() and em.trial != null and is_instance_valid(em.trial):
			await _epreuve(em)
		if from > 0 and not em.rift_open():
			_block("étage %d : la faille vers l'étage suivant ne s'ouvre pas (à faire : %s)" % [from, str(etages.requirements(from))])
			return false
		var at: Vector2 = em.WELL if from == 0 else em.rift_point()
		bot.hold = true
		for i in 60 * 5:
			main.player.position = at
			await _frames(1)
			if game.etage != from:
				break
		bot.hold = false
		if game.etage != from + 1:
			_block("étage %d : le passage vers l'étage %d ne se fait pas (étage %d)" % [from, from + 1, game.etage])
			return false
		check(main.in_etage() and main.etage_map.built == game.etage, "étage %d : la carte est montée, le héros dedans" % game.etage)
		print("AVENTURE %4d s  étage %d (plus profond : %d)" % [int(t), game.etage, game.etage_max])
		await _reload("à l'étage %d" % game.etage)
		check(game.etage == from + 1 and main.in_etage(), "étage %d : la reprise y ramène le héros" % game.etage)
	return game.etage == etages.FOND


## Épreuve de la Larve aveugle (étage I) : le robot marche jusqu'à l'autre côté du piège (bot_input de
## l'épreuve : ses pas et son esquive font le bruit, sans téléportation) et la larve traverse les
## stalactites, jusqu'à regagner son terrier ; au plus LARVE_MAX secondes.
func _larve() -> void:
	var l = main.etage_larve
	print("AVENTURE %4d s  étage 1 : la Larve aveugle" % int(t))
	bot.hold = true
	l.bot_drive = true
	var last: Vector2 = main.player.position
	var jump := 0.0
	for i in 60 * LARVE_MAX:
		if game.flags.get(etages.flag(1, "larve"), false):
			break
		main.player.hp = maxf(main.player.hp, float(game.stats["max_hp"]))
		await _frames(1)
		jump = maxf(jump, main.player.position.distance_to(last))
		last = main.player.position
	l.bot_drive = false
	bot.hold = false
	check(game.flags.get(etages.flag(1, "larve"), false), "étage 1 : la Larve aveugle est menée sous le piège")
	check(jump < 40.0, "étage 1 : le héros marche tout le long de l'épreuve, sans téléportation (plus grand pas %d px)" % int(jump))


## Épreuve de la Greffe tenue (étage II) : le robot se tient dans la zone, la vie pleine, jusqu'à ce que la
## greffe prenne (huit mesures, au plus GREFFE_MAX secondes).
func _greffe() -> void:
	var g = main.etage_greffe
	print("AVENTURE %4d s  étage 2 : la Greffe tenue" % int(t))
	bot.hold = true
	for i in 60 * GREFFE_MAX:
		if game.flags.get(etages.flag(2, "greffe"), false):
			break
		main.player.hp = maxf(main.player.hp, float(game.stats["max_hp"]))
		main.player.position = g.hold_point()
		await _frames(1)
	bot.hold = false
	check(game.flags.get(etages.flag(2, "greffe"), false), "étage 2 : la greffe a pris")


func _finale_blocked() -> bool:
	if _finale_start < 0.0:
		return false
	var f = main.get("finale")
	if f == null:
		return false
	if t - _finale_start > FINALE_MAX or boss_fight_time > BOSS_MAX:
		_block("la finale ne se termine pas : %d s, état « %s », robot : %s, niveau %d, position %s" % [int(t - _finale_start), f.state, bot.goal, game.level, main.player.position.round()])
		return true
	return false


## Fin de l'aventure jouée dans le monde (world_ending.gd) : sans pause ni écran ; le robot avance
## jusqu'à ce que le nom du jeu soit écrit, puis continue.
func _epilogue(epi) -> void:
	_epilogue_seen = true
	check(not paused and main.hud.get_parent().visible, "fin : sans pause ni écran")
	# Remontée animée (finale_arena.gd › bring_up) : le geyser de sève, puis la brèche.
	for i in 600:
		if not main.finale.ascending:
			break
		await _frames(1)
	check(not finale_holds_player(), "fin : le joueur est remonté au pied de la graine")
	epi.set_time(epi.duration() + 1.0)
	await _frames(2)
	check(not epi.active and epi.title_k() == 1.0, "fin : le nom du jeu est écrit dans l'herbe")
	pending_reload = "après la fin de l'aventure"


## Fin de la démo : la Mère-Ronce vaincue, la boucle continue ; la veine mène au sceau de la graine,
## la brèche reste fermée, rien n'interrompt le jeu. Le robot va jusqu'au sceau.
func _demo_end() -> void:
	print("Fin de la démo")
	check(_demo_outside == 0, "démo : le héros n'est jamais passé derrière la ronce (%d images)" % _demo_outside)
	check(blocks.is_empty() and Demo.finished(game.flags), "démo : la Mère-Ronce est vaincue")
	check(main.demo_wall != null, "démo : la haie est en place après les reprises")
	check(main.finale.state == "fermee", "démo : la brèche de la graine reste scellée")
	check(obj.is_done("demo_sceau") and game.flags.get(Demo.SEAL_SEEN, false), "démo : le robot a suivi la veine jusqu'au sceau de la graine")
	check(obj.current().is_empty(), "démo : plus d'objectif après le sceau")
	check(not main.quest_ui.world_ending.active and not paused, "démo : pas d'écran ni de pause")
	check(main.spawn_paused == false or main.in_boss_fight(), "démo : la boucle continue (des Flétris naissent encore)")


func finale_holds_player() -> bool:
	var f = main.get("finale")
	return f != null and f.holds(main.player.position)


## Séquence « région purifiée » : la regarder, puis « Continuer à jouer ».
func _ending() -> void:
	var q = main.quest_ui
	var reg: String = q.fanfare.region
	check(not paused and main.hud.get_parent().visible, "célébration : sans pause, l'interface de jeu reste là")
	check(game.flags.get(reg + "_fin_vue", false), "célébration : notée comme vue dès le début")
	check(not q._tracker_layer.visible, "reverdie : la feuille de sève s'efface le temps de la reverdie")
	# Une greffe ramassée pendant la célébration n'est pas perdue.
	for g in main.orbs_layer.get_children():
		if _is_graft(g) and not g.is_queued_for_deletion():
			var id: String = g.graft_id
			g.pick_up()
			check(game.has_graft(id), "greffe ramassée pendant la célébration : dans l'inventaire")
	q.fanfare.set_time(q.fanfare.duration)
	await _frames(2)
	check(not q.fanfare.active and q._tracker_layer.visible, "fin de la reverdie : la feuille de sève revient")
	pending_reload = "après la fin de région"


func _snapshot() -> Dictionary:
	return {
		"level": game.level, "xp": game.xp, "points": game.points, "kills": game.kills,
		"uids": game.allocated_uids(), "inventory": game.graft_inventory.duplicate(),
		"crown": game.placed_grafts(), "flags": game.flags.duplicate(true),
		"ground": main.export_ground_grafts(),
	}


## Greffes de l'inventaire et du sol, triées : de quoi comparer deux états sans compter l'endroit.
func _graft_ids(snap: Dictionary) -> Array:
	var ids: Array = []
	for g in snap["inventory"]:
		ids.append(str(g))
	for g in snap["ground"]:
		ids.append(str(g[2]))
	ids.sort()
	return ids


func _same_ground(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if str(a[i][2]) != str(b[i][2]) or Vector2(a[i][0], a[i][1]).distance_to(Vector2(b[i][0], b[i][1])) > 20.0:
			return false
	return true


func _same(a, b) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return absf(float(a) - float(b)) < 0.01
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not _same(a[k], b[k]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _same(a[i], b[i]):
				return false
		return true
	return a == b


func _reload(why: String) -> void:
	reloads += 1
	if idx < order.size() and report.has(_region()):
		report[_region()]["reprises"] += 1
	bot.hold = true
	var before := _snapshot()
	var saved: bool = save.save_now(main, path)
	check(saved, "reprise %s : sauvegarde écrite" % why)
	deaths_before += main.deaths
	var old = main
	root.remove_child(old)
	old.free()
	game.reset()
	await _new_main(path)
	var after := _snapshot()
	var diff: Array = []
	# Une greffe au sol près du joueur est ramassée dans les images qui suivent le chargement : ce
	# n'est pas un défaut de la sauvegarde tant que « inventaire + sol » est inchangé.
	var grafts_same := _graft_ids(before) == _graft_ids(after)
	for k in before:
		if grafts_same and (k == "inventory" or k == "ground"):
			continue
		if k == "flags":
			for f in before["flags"]:
				if not _same(before["flags"][f], after["flags"].get(f)):
					diff.append("%s: %s -> %s" % [f, before["flags"][f], after["flags"].get(f)])
			for f in after["flags"]:
				# finale_ouverte se déduit des régions purifiées : l'arène la pose dès sa première image.
				if f == "finale_ouverte" and Regions.all_purified(after["flags"]):
					continue
				# Autel découvert dans les images qui suivent le chargement (le héros est à côté) : pas un défaut.
				if f.begins_with("autel_") and f.ends_with("_vu"):
					continue
				if not before["flags"].has(f):
					diff.append("%s ajouté" % f)
		elif k == "ground" and _same_ground(before[k], after[k]):
			pass
		elif not _same(before[k], after[k]):
			diff.append("%s: %s -> %s" % [k, before[k], after[k]])
	check(diff.is_empty(), "reprise %s : partie retrouvée à l'identique %s" % [why, "" if diff.is_empty() else str(diff)])
	_coherence("reprise %s" % why)
	_stuck_pos = Vector2.INF
	bot.hold = false


## État du monde cohérent avec les drapeaux, dans toutes les régions (et la finale, si elle existe).
func _coherence(where: String) -> void:
	obj.check()
	var problems: Array = []
	for o in obj.list():
		if obj.condition_met(o) and not obj.is_done(o["id"]):
			problems.append("« %s » rempli mais pas accompli" % o["id"])
	for id in Regions.ids():
		var arena = main.arenas[id]
		var purified: bool = game.flags.get(Regions.heart_flag(id), false)
		var beaten: bool = game.flags.get(Regions.boss_flag(id), false)
		for heart in main.region_hearts[id]:
			if heart.flag_set() != (heart.state == "purifie"):
				problems.append("%s : Cœur %d %s, drapeau %s" % [id, heart.index + 1, heart.state, heart.flag_set()])
		if purified != (Regions.hearts_done(id, game.flags) == Regions.heart_count(id)):
			problems.append("%s : drapeau de la région %s, %d Cœurs purifiés" % [id, purified, Regions.hearts_done(id, game.flags)])
		if beaten and arena.state != "vaincue":
			problems.append("%s : arène %s, boss vaincu" % [id, arena.state])
		if not beaten and purified and not arena.state in ["ouverte", "combat"]:
			problems.append("%s : arène %s, Cœur purifié" % [id, arena.state])
		if not purified and arena.state != "fermee":
			problems.append("%s : arène %s, Cœur pas purifié" % [id, arena.state])
	var fin = main.get("finale")
	if fin != null:
		var all: bool = Regions.all_purified(game.flags)
		if game.flags.get("finale_vaincue", false):
			if fin.state != "vaincue":
				problems.append("finale %s, drapeau finale_vaincue" % fin.state)
		elif all and not fin.state in ["ouverte", "combat"]:
			problems.append("finale %s, toutes les régions purifiées" % fin.state)
		elif not all and fin.state != "fermee":
			problems.append("finale %s, régions pas toutes purifiées" % fin.state)
	for a in main.altars:
		if a.active != bool(game.flags.get(a.flag(), false)):
			problems.append("%s : actif %s, drapeau %s" % [a.flag(), a.active, game.flags.get(a.flag(), false)])
	for s in main.sanctuaries:
		if s.is_lit() != bool(game.flags.get("sanctuaire_" + s.id, false)):
			problems.append("sanctuaire %s" % s.id)
	var sap := float(game.flags.get("seve_perdue", 0.0))
	var has_sap: bool = main.lost_sap != null and is_instance_valid(main.lost_sap)
	if (sap > 0.0) != has_sap:
		problems.append("sève perdue %s, nœud %s" % [sap, has_sap])
	check(problems.is_empty(), "%s : état cohérent %s" % [where, "" if problems.is_empty() else str(problems)])


# --- Bilan ---

func _final() -> void:
	print("Bilan")
	if Demo.active() and main != null and is_instance_valid(main):
		await _demo_end()
	var done := 0
	for r in order:
		if report.has(r) and report[r].has("fin"):
			done += 1
	check(done == order.size() or not blocks.is_empty() or stop_after != "", "toutes les régions sont finies (%d sur %d)" % [done, order.size()])
	if blocks.is_empty() and stop_after == "":
		check(Regions.all_purified(game.flags), "les boss de toutes les régions sont vaincus")
		for r in order:
			var o: Array = obj.main_list().filter(func(x): return str(x.get("region", "")) == r)
			for x in o:
				check(obj.is_done(x["id"]), "objectif principal « %s » accompli" % x["title"])
		var deaths: int = deaths_before + (main.deaths if main != null and is_instance_valid(main) else 0)
		check(int(game.flags.get("stat_morts", 0)) == deaths, "les %d morts sont toutes comptées dans la partie (%d)" % [deaths, int(game.flags.get("stat_morts", 0))])
		var fin = main.get("finale") if main != null and is_instance_valid(main) else null
		if fin != null:
			check(game.flags.get("finale_vaincue", false), "finale vaincue")
			check(_epilogue_seen, "fin et générique joués dans le monde")
		check(reloads >= order.size() * 3, "au moins %d reprises (%d)" % [order.size() * 3, reloads])
	if blocks.is_empty() and etages != null and etages.active() and (etage_n > 0 or (stop_after == "" and not Demo.active())):
		check(game.etage_max == etages.FOND, "descente jusqu'au fond (plus profond : %d)" % game.etage_max)
		check(_epilogue_seen and game.flags.get("fin_au_fond", false), "la fin de l'aventure s'est jouée au fond")
	print("=== AVENTURE : résumé (graine %d) ===" % seed_n)
	for r in order:
		if not report.has(r):
			print("  %-6s non jouée" % r)
		elif not report[r].has("fin"):
			var rp: Dictionary = report[r]
			print("  %-6s INCOMPLÈTE depuis %d s, niveau %d, build %s" % [r, int(rp["debut"]), rp["niveau_debut"], rp["build"]])
		else:
			var rp: Dictionary = report[r]
			print("  %-6s %4d s  niveau %2d → %2d  %2d morts  boss %3d s  %2d reprises  build %s%s" % [r, int(float(rp["fin"]) - float(rp["debut"])), rp["niveau_debut"], rp["niveau_fin"], rp["morts"], int(rp["boss"]), rp["reprises"], rp["build"], "  FORCÉE" if rp["forcee"] else ""])
	if _finale_start >= 0.0:
		print("  finale %4d s  %s" % [int(t - _finale_start), "vaincue" if game.flags.get("finale_vaincue", false) else "pas vaincue"])
	if cycle_n >= 2:
		var lines: Array = []
		for r in order + ["finale"]:
			var seen: Array = _boss_phases.get(r, [])
			lines.append("%s %s" % [r, "".join(seen.map(func(p): return str(p)))])
		print("  phases de boss vues (échantillonnées à chaque image ; 4 = phase exaltée) : " + ", ".join(lines))
	for line in probe.report(game):
		print(line)
	for b in blocks:
		print("  BLOCAGE : " + b)
