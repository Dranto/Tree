## Test du Cœur de flétrissure et de la Mère-Ronce : siège et purification, ouverture de l'arène,
## phases du boss, mort du joueur (le Cœur reste purifié), victoire (drapeau, points et greffe), puis
## sauvegarde aller-retour des drapeaux.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/boss_test.gd
## Une autre région : … -s res://tests/boss_test.gd -- --region=spore (son Cœur et son boss).
## Cycle exalté (NG+) : … -- --region=seve --cycle=2 (phase exaltée et attaque nouvelle du boss).
## Ne lit ni n'écrit la sauvegarde par défaut.
extends SceneTree


## Régions dont le boss resserre l'arène en phase 3 (arena.start_shrink).
const SHRINKING_REGIONS := ["ronce", "spore", "seve", "racine"]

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


## Attend qu'une condition soit vraie, au plus `limit` pas de jeu.
func _until(cond: Callable, limit := 900) -> bool:
	for i in limit:
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _place(pos: Vector2) -> void:
	main.player.position = pos
	main.player.hp = 1.0e6   # le test ne porte pas sur la survie du joueur


func _run() -> void:
	var game = root.get_node("Game")
	var save = root.get_node("SaveGame")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _steps(3)
	var heart = main.heart
	var arena = main.arena

	print("Avant le Cœur")
	check(heart.state == "fletri" and arena.state == "fermee", "Cœur flétri, arène fermée")
	_place(arena.center)
	await _steps(3)
	check(main.player.position.distance_to(arena.center) > arena.max_radius, "le mur de ronces repousse le joueur hors de l'arène fermée")

	print("Siège du Cœur")
	_place(heart.center + Vector2(heart.zone * 0.6, 0))
	await _steps(90)
	check(heart.state == "siege" and heart.progress > 1.0, "tenir la zone lance le siège")
	check(heart.spawned.size() > 0, "une vague d'ennemis est arrivée")
	check(heart.bar.visible, "la barre du Cœur est affichée")
	# Loin du Cœur, du côté opposé à l'arène (dont le mur repousse le joueur).
	_place(heart.center + (heart.center - arena.center).normalized() * (heart.zone + 200.0))
	var before: float = heart.progress
	await _steps(30)
	check(heart.progress < before and heart.progress > 0.0, "hors de la zone, l'avancée retombe lentement")
	_place(heart.center + Vector2(heart.zone * 0.6, 0))
	heart.progress = heart.hold_time - 0.2
	await _steps(30)
	check(heart.state == "purifie" and game.flags.get(heart.flag, false) == true, "30 s tenues : Cœur purifié, drapeau posé")
	check(heart.great and main.region_hearts[arena.region].size() == 3, "c'est le Grand Cœur, l'un des trois de la région")
	check(arena.state == "fermee" and not game.flags.get(arena.region + "_coeur_purifie", false), "un Cœur sur trois : l'arène reste scellée")
	for h in main.region_hearts[arena.region]:
		if h != heart:
			game.flags[h.flag] = true
	await _steps(5)
	check(game.flags.get(arena.region + "_coeur_purifie", false), "les trois Cœurs purifiés : drapeau de la région posé")
	check(arena.state == "ouverte", "l'arène s'ouvre")
	check(not heart.bar.visible, "la barre du Cœur disparaît")
	await _steps(150)
	check(main.ground.life_at(heart.center + Vector2(500, 0)) > 0.45, "la vague de vie a ravivé les alentours")

	print("Combat")
	_place(arena.center + Vector2(0, 250))
	await _steps(5)
	var boss = arena.boss
	check(arena.state == "combat" and is_instance_valid(boss), "entrer dans l'arène réveille la Mère-Ronce")
	check(boss in main.enemies and main.spawn_paused, "elle est inscrite dans main.enemies, les naissances sont en pause")
	check(boss in main.enemies_near(boss.position + Vector2(boss.radius + 4.0, 0), 8.0), "enemies_near la trouve malgré sa taille")
	check(arena.bar.visible, "la barre de vie du boss est affichée")
	for i in 7:
		boss.apply_status("saignement", 1.0, 5.0)
	check(boss.statuses["saignement"]["stacks"] == 5, "le saignement se cumule 5 fois au plus")
	var hp_before: float = boss.hp
	var burst: float = boss.burst_bleed(1.0)
	check(burst > 0.0 and not boss.is_bleeding() and boss.hp == hp_before, "la Saignée fait éclater son saignement (burst_bleed, comme les autres ennemis)")
	check(boss.burst_bleed(1.0) == 0.0, "sans saignement, rien n'éclate")
	boss.apply_status("enracine", 1.0, 2.0)
	if boss.get("no_root") == true:
		check(not boss.statuses.has("enracine"), "l'enracinement ne le tient pas (no_root, l'Ancien)")
	else:
		check(boss.statuses.has("enracine"), "l'enracinement la ralentit")
	# Héros caché derrière le boss (plus haut à l'écran, dans son corps) : silhouette d'encre par-dessus.
	var pl = main.player
	_place(boss.position + Vector2(boss.radius * 0.3, -boss.radius))
	check(pl.hidden_by_boss(), "derrière le boss, le héros est repéré comme caché")
	check(await _until(func(): return pl.behind >= 1.0, 30), "sa silhouette d'encre apparaît en un instant")
	_place(boss.position + Vector2(0, boss.radius * 0.6))
	check(not pl.hidden_by_boss(), "devant le boss (plus bas à l'écran), il n'est pas caché")
	_place(boss.position + Vector2(boss.radius * (boss.cover.x + 1.0) + 20.0, -boss.radius))
	check(not pl.hidden_by_boss(), "à côté du boss, hors de son corps, il n'est pas caché")
	check(await _until(func(): return pl.behind <= 0.0, 30), "la silhouette s'efface quand il ressort")
	_place(arena.center + Vector2(0, 420))
	check(await _until(func(): return boss.attack != "" and boss.stage == "annonce"), "une attaque est annoncée avant de frapper")
	boss.take_damage(boss.max_hp * 0.4, false)
	check(await _until(func(): return boss.phase == 2), "sous 66 % de vie : phase 2")
	boss.take_damage(boss.max_hp * 0.3, false)
	# Plancher de vie pendant l'attente : le changement de phase attend la fin de l'attaque en cours,
	# et les coups automatiques du héros pouvaient l'achever avant (échec intermittent en CI, 1/12).
	# Limite de 2400 images : une attaque longue du boss (Aube au cycle 2) dépassait les 900 par défaut sur un runner chargé (3/12).
	# Le héros est gardé en vie aussi : sur un runner chargé, l'attente durait assez pour que le boss le tue,
	# le combat s'arrêtait et le boss disparaissait (arène « ouverte », 5/12).
	check(await _until(func():
		if is_instance_valid(main.player):
			main.player.hp = maxf(main.player.hp, game.stats["max_hp"])
		if is_instance_valid(boss):
			boss.hp = maxf(boss.hp, boss.max_hp * 0.2)
		return is_instance_valid(boss) and boss.phase >= 3, 2400), "sous 33 % de vie : phase 3")
	# Seuls les boss dont la phase 3 appelle arena.start_shrink resserrent l'arène : Ronce, Spore et
	# Sève. Le Harfang (tempête) et la Phalène (pluie de lumière) gardent leur arène entière.
	if arena.region in SHRINKING_REGIONS:
		# Large marge (40 s de jeu) : l'annonce du resserrement dure 1,6 s et le ralenti du boss, le gel
		# d'impact ou une pause peuvent retarder la suite ; seul compte que le mur finisse par avancer.
		# Au cycle exalté, il reste en phase 3 (au-dessus de la phase exaltée) pendant l'attente.
		# Le héros tient pendant l'attente (la batterie d'un boss sur son morceau frappe sans cesse : mort,
		# l'arène se rouvrirait et libérerait le boss).
		var shrunk: bool = await _until(func():
			main.player.hp = 1.0e6
			main.player.invuln = maxf(main.player.invuln, 0.5)
			if is_instance_valid(boss) and boss.exalted:
				boss.hp = maxf(boss.hp, boss.max_hp * 0.25)
			return arena.radius < arena.max_radius, 2400)
		if not shrunk:
			print("  diagnostic : état=%s phase=%d rétrécit=%s annonce=%.2f rayon=%.1f time_scale=%.2f en pause=%s" % [
				arena.state, int(boss.phase) if is_instance_valid(boss) else -1, arena.shrinking, arena.shrink_warn,
				arena.radius, Engine.time_scale, paused])
		check(shrunk, "en phase 3 l'arène rétrécit")
	else:
		# Les coups automatiques du héros ne doivent pas l'achever pendant l'attente.
		for i in 120:
			main.player.hp = 1.0e6
			main.player.invuln = maxf(main.player.invuln, 0.5)
			if is_instance_valid(boss):
				boss.hp = maxf(boss.hp, boss.max_hp * 0.25)
			await physics_frame
		check(arena.radius == arena.max_radius, "en phase 3 l'arène garde sa taille (pas de resserrement dans cette région)")
	check(is_instance_valid(boss) and arena.state == "combat", "toujours en combat après la phase 3")
	if is_instance_valid(boss) and boss.exalted:
		print("Cycle exalté")
		var at: float = boss.phase_limits[boss.phase_limits.size() - 1]
		check(boss.phase_limits.size() == 3, "cycle %d : une phase exaltée de plus (sous %d %% de vie)" % [root.get_node("Cycles").current(), roundi(at * 100.0)])
		# Sous le seuil sans compter sur le coup : un boss qui pare ou réduit les dégâts (vu en CI le
		# 2/12 : Aube et Saule restés à 22,4 % pour un seuil de 22 %) ne passerait jamais en phase exaltée.
		boss.take_damage(boss.max_hp * 0.03, false)
		boss.hp = minf(boss.hp, boss.max_hp * (at - 0.01))
		# Les coups automatiques du héros ne doivent pas l'achever pendant qu'on regarde ; le héros tient
		# aussi, intouchable (la batterie d'un boss sur son morceau frappe sans cesse, et le Saule qui
		# le touche boit : il remonterait au-dessus de sa phase exaltée).
		var keep := func() -> void:
			main.player.hp = 1.0e6
			main.player.invuln = maxf(main.player.invuln, 0.5)
			if is_instance_valid(boss):
				boss.hp = maxf(boss.hp, boss.max_hp * 0.2)
				if boss.phase < 4:
					boss.hp = minf(boss.hp, boss.max_hp * (at - 0.01))
		_place(arena.center + Vector2(0, arena.radius * 0.6))
		var reached: bool = await _until(func(): keep.call(); return boss.phase == 4, 2400)
		if not reached and is_instance_valid(boss):
			# Échec intermittent en CI (1/12) : de quoi savoir ce qui retient le boss.
			print("  diagnostic : phase=%d vie=%.3f seuil=%.2f attaque=%s gelé=%s time_scale=%.2f" % [
				boss.phase, boss.hp / boss.max_hp, at, str(boss.get("attack")), str(boss.get("frozen")), Engine.time_scale])
		check(reached, "phase exaltée atteinte")
		await _steps(2)
		check(boss.exalted_phase_seen and boss.is_exalted_phase(), "elle est annoncée (BossBase._exalt_announce)")
		var attack_name: String = boss.get_script().get_script_constant_map()["EXALTED_ATTACK"]
		check(await _until(func(): keep.call(); return is_instance_valid(boss) and boss.exalted_attacks > 0, 2400), "l'attaque nouvelle « %s » est annoncée" % attack_name)
		check(await _until(func(): keep.call(); return not is_instance_valid(boss) or boss.attack != attack_name, 900), "puis elle se termine")
		check(is_instance_valid(boss) and not boss.dead and arena.state == "combat", "le combat continue, le boss est toujours debout")
	elif is_instance_valid(boss):
		check(not boss.exalted and boss.phase_limits.size() == 2, "cycle 1 : ni phase exaltée ni attaque nouvelle")
	_place(arena.center + Vector2(0, 250))
	await _steps(2)

	print("Mort face au boss")
	# Le héros tombe au milieu de l'image : le boss, retiré à la fin de l'image, ne joue plus (une
	# invocation lancée là survivait à la remise à zéro du combat).
	var gone = arena.boss
	main.player_died()
	if is_instance_valid(gone):
		gone.sync = null
		gone.intro = 0.0
		gone.transition = 0.0
		var gone_hp: float = gone.hp
		gone.poison_dps = gone.max_hp
		gone.poison_time = 5.0
		for i in 10:
			gone._physics_process(0.1)
		gone.take_damage(gone.max_hp * 2.0, false)
		check(gone.hp == gone_hp and not gone.dead and not game.flags.get(arena.flag, false), "le boss retiré ne joue plus : un poison ou un tir en vol ne l'achève pas après la chute du héros")
	await _steps(5)
	check(arena.state == "ouverte" and not main.spawn_paused, "le combat s'arrête, l'arène reste ouverte")
	check(game.flags.get(heart.flag, false) == true and heart.state == "purifie", "le Cœur reste purifié")
	check(main.player.position.distance_to(main.respawn_point()) < 10.0, "le joueur renaît au dernier sanctuaire ravivé")
	check(not arena.bar.visible and arena.radius == arena.max_radius, "barre cachée, arène à sa taille")

	print("Victoire")
	_place(arena.center + Vector2(0, 250))
	await _steps(5)
	boss = arena.boss
	check(arena.state == "combat" and boss.hp == boss.max_hp and boss.phase == 1, "la Mère-Ronce revient avec toute sa vie")
	var points: int = game.points
	# Avec son morceau (la Mère-Ronce), elle charge jusqu'au drop, invulnérable.
	await _until(func(): return not boss.music_waiting(), 300)
	# Verrou de phase (coupé pour les tests, rallumé ici) : un coup énorme s'arrête au seuil de la phase 2,
	# et la phase suivante attend que la phase en cours ait duré min_time secondes de combat.
	var D = main.Difficulty
	D.phase_lock_off = false
	boss.phase_time = 0.0
	boss.take_damage(boss.max_hp + 1.0, false)
	var lim: float = float(boss.phase_limits[0])
	check(not boss.dead and boss.hp / boss.max_hp < lim and boss.hp / boss.max_hp > lim - 0.01, "verrou : un coup énorme s'arrête juste sous le seuil de la phase 2 (%.3f)" % (boss.hp / boss.max_hp))
	check(boss.phase_for(boss.hp / boss.max_hp) == 1, "verrou : pas de phase 2 avant min_time secondes de combat")
	boss.phase_time = D.phase_lock_min_time()
	check(boss.phase_for(0.0) == 2, "verrou : ensuite une phase à la fois")
	D.phase_lock_off = true
	boss.take_damage(boss.max_hp + 1.0, false)
	check(boss.dead and game.flags.get(arena.region + "_boss_vaincu", false) == true, "boss vaincu : drapeau posé")
	check(game.points == points + 2, "2 points d'arbre gagnés")
	check(arena.state == "vaincue" and not main.spawn_paused, "l'arène refleurit, les naissances reprennent")
	# La durée de la mort varie selon le boss (1,6 s pour la Mère-Ronce, 2 s pour le Harfang…).
	var boss_ref: WeakRef = weakref(boss)   # une capture libérée par le boss lui-même ferait une erreur au dernier appel
	await _until(func(): return boss_ref.get_ref() == null, 900)
	check(not is_instance_valid(boss) and not (boss in main.enemies), "la Mère-Ronce a disparu")

	print("Sauvegarde")
	var data: Dictionary = JSON.parse_string(JSON.stringify(save.capture(main)))
	game.reset()
	# Le joueur encore en jeu réécrit « barre » à chaque changement de l'arbre : on ne regarde que les drapeaux de Ronce.
	check(not game.flags.has(heart.flag) and not game.flags.has(arena.region + "_boss_vaincu"), "nouvelle partie : drapeaux effacés")
	save.apply(data, main)
	await _steps(3)
	check(game.flags.get(heart.flag, false) == true and game.flags.get(arena.region + "_boss_vaincu", false) == true, "les deux drapeaux sont sauvegardés et rechargés")
	check(heart.state == "purifie" and arena.state == "vaincue", "le Cœur et l'arène reprennent leur état")

	main.autosave_enabled = false
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
