## Test de la mort et des sanctuaires : sanctuaire ravivé (point de renaissance, vie rendue),
## mort (renaissance au sanctuaire, sève laissée au sol, arbre intact), sauvegarde entre la mort
## et le ramassage, sève reprise, sève perdue par une seconde mort, siège du Cœur remis à zéro,
## le moment de la mort (hero_fall.gd, sans rien changer à la mort) et le robot d'équilibrage qui renaît
## toujours sur place.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/death_test.gd
## Ne lit ni n'écrit la sauvegarde par défaut.
extends SceneTree


var failures := 0
var main
var game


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


## Pose le joueur, à l'abri des coups (le test choisit ses morts).
func _place(pos: Vector2) -> void:
	main.player.position = pos
	main.player.invuln = 1.0e6


## Un vrai coup mortel, par le même chemin qu'en jeu (player.take_hit).
func _die_at(pos: Vector2) -> void:
	main.player.position = pos
	main.player.invuln = 0.0
	main.player.take_hit(1.0e6, null)
	main.player.invuln = 1.0e6
	await _steps(2)


## Lignes de l'écran de mort (sève, sève perdue, reprise, arbre).
func _death_icons() -> Array:
	return main.hud.death_screen.icon_list()


## Tout le texte de l'étiquette de mort, sans les balises de couleur.
func _death_text() -> String:
	var out := ""
	for n in main.hud.death_screen.find_children("*", "", true, false):
		if n is RichTextLabel:
			out += n.get_parsed_text() + "\n"
		elif n is Label and n.visible:
			out += n.text + "\n"
	return out


func _run() -> void:
	game = root.get_node("Game")
	var save = root.get_node("SaveGame")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	main.spawn_paused = true
	# Le Souffle (assist.gd, Normal) garderait la plus grosse flaque à la seconde mort : ce test vérifie
	# la règle de base (celle de Difficile) ; le Souffle a le sien (souffle_test.gd).
	main.Assist.disabled = true
	await _steps(3)

	print("Sanctuaires")
	check(main.sanctuaries.size() >= 4, "%d sanctuaires (la Graine et ceux de Ronce)" % main.sanctuaries.size())
	var ronce: Array = main.sanctuaries.filter(func(s): return main.region_at(s.position) == "ronce")
	check(ronce.size() >= 3 and ronce.size() <= 4, "%d sanctuaires dans le roncier" % ronce.size())
	var clear := true
	for s in main.sanctuaries:
		if s.position.distance_to(main.heart.center) < main.heart.zone + 300.0 or s.position.distance_to(main.arena.center) < main.arena.max_radius + 80.0:
			clear = false
		if main.flora.push_out(s.position, 20.0) != s.position:
			clear = false
	check(clear, "aucun sanctuaire dans la zone du Cœur, l'arène ou un buisson d'épines")
	check(main.sanctuary("graine").is_lit() and game.flags.get("sanctuaire_graine", false) == true, "la Graine est ravivée dès le départ")
	check(main.respawn_point() == Vector2.ZERO, "sans autre sanctuaire, on renaît à la graine")

	var lisiere = main.sanctuary("lisiere")
	var ravin = main.sanctuary("ravin")
	check(not lisiere.is_lit(), "la Lisière est éteinte")
	_place(ravin.position)
	await _steps(60)
	check(ravin.progress > 0.5 and not ravin.is_lit(), "une seconde dans le cercle : le sanctuaire commence à reprendre")
	_place(ravin.position + Vector2(300, 0))
	await _steps(30)
	check(ravin.progress < 0.9 and ravin.progress > 0.0 and not ravin.is_lit(), "hors du cercle, l'avancée retombe")
	_place(lisiere.position + Vector2(20, 0))
	main.player.hp = 5.0
	await _steps(200)
	check(lisiere.is_lit() and game.flags.get("sanctuaire_lisiere", false) == true, "trois secondes dans le cercle : Lisière ravivée, drapeau posé")
	check(game.flags.get("renaissance", "") == "lisiere" and main.respawn_point() == lisiere.position, "la Lisière devient le point de renaissance")
	check(main.player.hp < game.stats["max_hp"] * 0.5, "la vie n'est pas rendue d'un coup")
	var hp0: float = main.player.hp
	await _steps(60)
	check(main.player.hp > hp0 and lisiere.healing, "dans le cercle, la vie remonte peu à peu")
	await _steps(600)
	check(main.player.hp == game.stats["max_hp"], "en restant dans le cercle, toute la vie revient")
	check(main.ground.life_at(lisiere.position) > 0.45, "la vie revient autour du sanctuaire")

	print("Mort")
	var first := -1
	for m in game.tree.nodes[0]["neighbors"]:
		if game.can_allocate(m):
			first = m
			break
	# Les autels voisins du sanctuaire ont pu donner des points : on compte à partir d'ici.
	var p0: int = game.points
	game.allocate(first)
	game.add_xp(game.xp_to_next() + 7.5)   # un niveau gagné, un point gardé en réserve
	var level: int = game.level
	var points: int = game.points
	var uids: Array = game.allocated_uids()
	var xp: float = game.xp
	check(xp > 7.0 and points == p0, "avant la mort : %.1f d'expérience non dépensée, un point gagné en réserve" % xp)
	var fall: Vector2 = lisiere.position + Vector2(-1100, -300)
	await _die_at(fall)
	check(main.player.position == lisiere.position, "le joueur renaît au dernier sanctuaire ravivé")
	check(main.player.hp == game.stats["max_hp"] and main.deaths == 1, "avec toute sa vie")
	check(game.xp == 0.0 and game.level == level, "l'expérience non dépensée quitte le joueur, le niveau reste")
	check(game.points == points and game.allocated_uids() == uids, "les points et les nœuds appris ne sont pas perdus")
	check(main.lost_sap != null and main.lost_sap.position == fall and is_equal_approx(main.lost_sap.amount, xp), "la sève perdue reste au sol là où il est tombé")
	check(is_equal_approx(float(game.flags.get("seve_perdue", 0.0)), xp), "elle est gardée dans les drapeaux de la partie")
	check(main.hud.death_screen.is_showing(), "l'écran de mort s'affiche")
	var icons := _death_icons()
	var expected := ["seve", "points", "arbre"] if points > 0 else ["seve", "arbre"]
	check(icons == expected and roundi(float(main.hud.death_screen.info.get("dropped", 0.0))) == roundi(xp), "ses lignes : sève au sol, points en attente s'il en reste, arbre intact (%s)" % [icons])
	var said := _death_text()
	check(Loc.t("Tombé") in said and (Loc.t("%s sève t'attend là où tu es tombé.") % roundi(xp)) in said, "elle dit en clair qu'il est tombé et où attend sa sève")
	check(Loc.t("Reprends-la avant de retomber, sinon tu risques de la perdre.") in said and Loc.t("Ton arbre, tes greffes et tes points sont gardés.") in said, "qu'il faut la reprendre avant de retomber, et que l'arbre est gardé")
	var screen = main.hud.death_screen
	# Points d'arbre pas encore placés (retour du 2e testeur, mort contre la Mère-Ronce avec 5 points) :
	# l'étiquette les rappelle, avec la touche de l'Arbre.
	var info_now: Dictionary = screen.info
	screen.show_death({"dropped": 0.0, "points": 5})
	check(screen.icon_list() == ["points", "arbre"], "5 points en attente : une ligne les rappelle (%s)" % [screen.icon_list()])
	var said_pts := _death_text()
	check((Loc.t("%s points d'arbre attendent d'être placés.") % 5) in said_pts and (Loc.t("Ouvre l'Arbre de vie (%s) avant de repartir.") % screen.tree_key()) in said_pts, "elle dit combien et comment ouvrir l'Arbre")
	screen.show_death({"dropped": 0.0, "points": 0})
	check(not ("points" in screen.icon_list()), "sans point en attente, pas de ligne")
	# Pseudo-langue (textes allongés) : l'étiquette des points ne déborde ni d'elle-même ni de l'écran.
	Loc.apply(Loc.PSEUDO)
	screen.show_death({"dropped": 0.0, "points": 5})
	await _steps(6)
	var panel: Control = screen._panel
	var panel_rect := panel.get_global_rect()
	var screen_rect := Rect2(Vector2.ZERO, screen.size)
	var inside := screen_rect.grow(1.0).encloses(panel_rect)
	var rows_in := true
	for row in screen._rows.get_children():
		rows_in = rows_in and panel_rect.grow(1.0).encloses(row.get_global_rect())
	check(inside and rows_in, "pseudo-langue : l'étiquette (points) tient dans l'écran et ses lignes dans l'étiquette (%s, écran %s)" % [panel_rect, screen_rect])
	Loc.apply(Loc.SOURCE)
	screen.show_death(info_now)
	main.player.position += Vector2(200, 0)
	await _steps(10)
	check(screen.is_showing() and screen.time_left > screen.FADE_OUT, "un pas tout de suite ne la fait pas partir avant de l'avoir lue")
	screen.time_left = screen.DURATION - screen.READ_TIME - 0.1
	await _steps(4)
	check(screen.time_left <= screen.FADE_OUT, "une fois lue, elle s'efface quand le joueur repart")
	main.player.position = lisiere.position
	check(main.enemies.is_empty(), "les ennemis se sont dissipés")
	await _steps(30)
	check(main.hud.death_screen._pointer.get_meta("show", false), "une flèche au bord de l'écran montre la sève hors de vue (sans nombre)")

	print("Sauvegarde entre la mort et le ramassage")
	var data: Dictionary = JSON.parse_string(JSON.stringify(save.capture(main)))
	game.reset()
	await _steps(2)
	check(main.lost_sap == null, "nouvelle partie : plus de sève au sol")
	save.apply(data, main)
	await _steps(2)
	check(main.lost_sap != null and main.lost_sap.position.distance_to(fall) < 0.01 and is_equal_approx(main.lost_sap.amount, xp), "partie rechargée : la sève est toujours au sol")
	check(main.respawn_point() == lisiere.position and lisiere.is_lit(), "et la Lisière reste le point de renaissance")

	print("Sève reprise")
	_place(fall)
	await _steps(3)
	check(is_equal_approx(game.xp, xp) and game.level == level, "toucher la sève rend toute l'expérience")
	check(main.lost_sap == null and not game.flags.has("seve_perdue"), "la sève a disparu du sol et des drapeaux")

	print("Seconde mort avant de reprendre la sève")
	var a: Vector2 = lisiere.position + Vector2(400, 0)
	var b: Vector2 = lisiere.position + Vector2(0, 400)
	await _die_at(a)
	var first_drop: float = main.lost_sap.amount
	game.xp = 3.0
	await _die_at(b)
	check(main.lost_sap != null and main.lost_sap.position == b and main.lost_sap.amount == 3.0, "la nouvelle sève tombe au nouvel endroit")
	check(main.orbs_layer.get_children().filter(func(n): return n.get_script() == main.LostSap and not n.is_queued_for_deletion()).size() == 1, "l'ancienne sève est perdue")
	check("seve_perdue" in _death_icons() and (Loc.t("%s sève d'une chute précédente est perdue.") % roundi(first_drop)) in _death_text(), "l'écran le dit (sève d'avant perdue, %d)" % roundi(first_drop))
	await _die_at(a)
	check(main.lost_sap == null and not game.flags.has("seve_perdue"), "mourir sans expérience ne laisse rien au sol et perd la sève restante")
	check(game.points == points and game.allocated_uids() == uids, "toujours aucun point ni nœud perdu après trois morts")

	print("Siège du Cœur")
	var heart = main.heart
	_place(heart.center + Vector2(heart.zone * 0.5, 0))
	await _steps(120)
	check(heart.state == "siege" and heart.progress > 1.5, "le siège a commencé")
	await _die_at(heart.center + Vector2(heart.zone * 0.5, 0))
	check(heart.state == "fletri" and heart.progress == 0.0 and not heart.bar.visible, "mourir pendant le siège remet le Cœur à zéro")
	check("reprise" in _death_icons() and Loc.t("Le siège du Cœur recommence.") in _death_text(), "l'écran de mort le dit (le siège recommence)")
	check(main.player.position == lisiere.position, "renaissance à la Lisière")

	print("Deux sièges commencés")
	var list: Array = main.region_hearts[heart.region]
	var h1 = list[0]
	var h2 = list[1]
	_place(h1.center + Vector2(h1.zone * 0.5, 0))
	await _steps(90)
	_place(h2.center + Vector2(h2.zone * 0.5, 0))
	await _steps(90)
	check(h1.state == "siege" and h2.state == "siege", "le premier siège, laissé en plan, n'est pas encore retombé")
	check(h2.bar.visible and not h1.bar.visible, "une seule barre de siège : celle du Cœur où l'on est")
	# Quitter un siège pour se soigner : le sanctuaire dort tant qu'un Cœur est assiégé.
	_place(lisiere.position)
	main.player.hp = 5.0
	await _steps(60)
	check(main.siege_heart() != null and lisiere.dormant and not lisiere.healing and main.player.hp < 5.0 + game.stats["max_hp"] * 0.05, "pendant un siège, le sanctuaire ne soigne pas")
	h1.reset_siege()
	h2.reset_siege()

	print("Autre sanctuaire visité")
	_place(main.sanctuary("graine").position + Vector2(0, 10))
	await _steps(3)
	check(main.respawn_point() == Vector2.ZERO and game.flags.get("renaissance", "") == "graine", "revenir à la Graine en refait le point de renaissance")

	print("Robot d'équilibrage")
	main.build_bot = RefCounted.new()
	check(not HeroFall.allowed(main), "rien pour le robot d'équilibrage")
	var here := Vector2(123, 456)
	game.xp = 4.0
	await _die_at(here)
	check(main.player.position.distance_to(here) < 5.0 and game.xp >= 4.0 and main.lost_sap == null, "le robot renaît sur place, sans perdre sa sève")
	main.build_bot = null

	print("Moment de la mort")
	check(not HeroFall.allowed(main), "sans rendu (tests), la mort n'a pas son moment")
	HeroFall.forced = true
	var spot_fall: Vector2 = lisiere.position + Vector2(-700, 200)
	game.xp = 6.0
	var deaths0: int = main.deaths
	await _die_at(spot_fall)
	check(main.player.position == main.respawn_point() and main.player.hp == game.stats["max_hp"] and main.deaths == deaths0 + 1, "la mort est réglée tout de suite, comme sans le moment")
	check(main.lost_sap != null and main.lost_sap.position == spot_fall, "la sève attend là où il est tombé")
	check(main.hero_fall != null and main.hero_fall.position.distance_to(spot_fall) < 20.0, "le moment se joue là où il est tombé")
	check(main.player.fallen and main.moments.hold_at == spot_fall, "le héros attend caché, la caméra reste sur la chute")
	check(main.hud.death_screen.delay > 0.0, "l'étiquette de mort attend la fin du moment")
	check(main.lost_sap.modulate.a < 0.5, "la sève se lève seulement à la fin du moment")
	var px: Vector2 = main.player.position
	Input.action_press("move_right")
	await _steps(10)
	Input.action_release("move_right")
	check(main.player.position == px and main.player.invuln > 1.0, "pendant le moment, il ne bouge pas et reste à l'abri")
	await _steps(roundi(HeroFall.duration() * 60.0) + 10)
	check(not main.player.fallen and main.moments.hold_at == null, "puis il renaît au sanctuaire et la caméra le rejoint")
	check(main.hud.death_screen.delay <= 0.0 and main.hud.death_screen.is_showing(), "et l'étiquette de mort s'affiche")
	check(main.lost_sap.modulate.a == 1.0, "la sève est bien visible au sol")
	check(is_instance_valid(main.hero_fall) and main.hero_fall.done, "le masque reste encore un instant au sol")
	await _steps(roundi(HeroFall.mask_stay() * 60.0) + 10)
	check(not is_instance_valid(main.hero_fall), "puis s'efface")
	game.replay = true
	check(not HeroFall.allowed(main), "rien en rejeu")
	game.replay = false
	main.autotest = true
	check(not HeroFall.allowed(main), "rien en autotest")
	main.autotest = false
	main.player.invuln = 1.0e6
	HeroFall.forced = false

	print("")
	if failures == 0:
		print("MORT : tout est bon")
	else:
		print("MORT : %d échec(s)" % failures)
	main.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
