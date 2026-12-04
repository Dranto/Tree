## Test des masques d'avant (masques.gd, masque_avant.gd, masques_graine.gd) : données, place près d'une trouvaille, ramassage, accrochage aux pierres de la Graine, greffe à cinq, masque porté à dix (apparence du héros, choix gardé), drapeaux gardés au New Game+, masques des étages et du fond.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/masques_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")
const Dessin = preload("res://scripts/creature_art/heros/masques_avant.gd")
const HeroLook = preload("res://scripts/hero_look.gd")

var failures := 0
var game
var etages
var cycles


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


func _new_main(n: int):
	etages.forced = n
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	return m


func _put(m, pos: Vector2) -> void:
	m.player.position = pos
	m.player.hp = 1.0e6
	m.player.invuln = 1.0e6


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	cycles = root.get_node("Cycles")
	game.reset()
	_data()
	var m = await _new_main(0)
	await _surface(m)
	await _graine(m)
	m.queue_free()
	await _frames(2)
	_cycle()
	game.reset()
	await _etages()
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _data() -> void:
	print("Données")
	check(Masques.validate().is_empty(), "masques.json est valide %s" % str(Masques.validate()))
	check(Masques.ids().size() == 10, "dix masques")
	var surface: Array = Masques.all().filter(func(e): return e.has("region"))
	check(surface.size() == 6, "un par région de surface")
	var etg: Array = Masques.all().filter(func(e): return int(e.get("etage", 0)) > 0).map(func(e): return int(e["etage"]))
	etg.sort()
	check(etg == [1, 2, 3, 4], "un par étage et un au fond")
	check(str(Masques.entry("fond").get("apres", "")) == "fond_vaincu", "celui du fond attend la Racine de la Flétrissure")
	for id in Masques.ids():
		check(Dessin.IDS.has(id), "« %s » a son dessin" % id)


func _surface(m) -> void:
	print("Surface")
	check(m.masques.size() == 6, "six masques posés en surface")
	var grp: Array = m.get_tree().get_nodes_in_group(Masques.GROUP)
	check(grp.size() == 6 and grp.all(func(n): return n.etage == 0 and n.id != ""), "groupe « masque » (id, etage 0)")
	for n in m.masques:
		var e: Dictionary = Masques.entry(n.id)
		var near = null
		for c in m.curiosites:
			if c.id == str(e.get("pres_de", "")):
				near = c
		check(near != null and near.position.distance_to(n.position) < 320.0, "« %s » est près de sa trouvaille" % n.id)
		check(Regions.region_at(n.position) == n.region, "« %s » est dans sa région" % n.id)
		check(n.visible, "« %s » se voit tant qu'il n'est pas pris" % n.id)
	# Ramassage au contact.
	var mk = m.masques[0]
	_put(m, mk.position + Vector2(120, 0))
	await _frames(4)
	check(not Masques.found(mk.id), "de loin, rien")
	_put(m, mk.position + Vector2(10, 0))
	await _frames(4)
	check(Masques.found(mk.id), "au contact, il est ramassé (drapeau)")
	await _frames(70)
	check(not mk.visible, "puis il disparaît")
	check(Masques.found_count() == 1 and Masques.hung_count() == 0, "ramassé, pas encore accroché")


func _graine(m) -> void:
	print("Sanctuaire de la Graine")
	var mg = m.masques_graine
	check(mg != null, "les pierres de la Graine attendent les masques")
	var sanct = m.sanctuary("graine")
	# Quatre autres ramassés : à la visite, les cinq s'accrochent l'un après l'autre.
	for id in ["spore", "seve", "vent", "aube"]:
		game.flags[Masques.PREFIX + id] = true
	_put(m, sanct.position + Vector2(400, 0))
	await _frames(30)
	check(Masques.hung_count() == 0, "loin de la Graine, rien ne s'accroche")
	_put(m, sanct.position + Vector2(0, 40))
	await _frames(60 * 8)
	check(Masques.hung_count() == 5, "à la visite, chaque masque ramassé s'accroche (%d)" % Masques.hung_count())
	check(game.flags.get(Masques.GRAFT_FLAG, false), "à cinq, la greffe est donnée")
	check(m.export_ground_grafts().any(func(g): return g[2] == "greffe_masques") or game.has_graft("greffe_masques"), "elle tombe au sol (ou le héros l'a déjà ramassée)")
	check(not Masques.can_wear(), "à cinq, pas encore de masque à porter")
	# Les dix.
	for id in Masques.ids():
		game.flags[Masques.PREFIX + id] = true
	await _frames(60 * 8)
	check(Masques.hung_count() == 10, "les dix accrochés")
	check(Masques.can_wear(), "à dix, on peut porter un masque d'avant")
	var before: String = HeroLook.body_key(HeroLook.current())
	# Se tenir devant la pierre de Ronce : son masque, puis celui de l'étage I (même pierre), puis celui du build.
	var i: int = mg.where["ronce"][0]
	_put(m, sanct.position + mg.spot_pos(i))
	await _frames(int(60 * (mg.HOLD + 0.3)))
	check(Masques.worn() == "ronce", "se tenir devant la pierre fait porter son masque (%s)" % Masques.worn())
	check(HeroLook.current().get("masque", "") == "ronce", "l'apparence du héros le porte")
	check(HeroLook.body_key(HeroLook.current()) != before, "la cuisson du héros change")
	await _frames(int(60 * (mg.HOLD + 0.3)))
	check(Masques.worn() == "ronce", "rester sur place ne change plus rien")
	_put(m, sanct.position + mg.spot_pos(i) * 2.0)
	await _frames(4)
	_put(m, sanct.position + mg.spot_pos(i))
	await _frames(int(60 * (mg.HOLD + 0.3)))
	check(Masques.worn() == "etage1", "s'y tenir de nouveau : l'autre masque de la pierre (%s)" % Masques.worn())
	check(mg.wear_next(i) == "" and Masques.worn() == "", "puis le masque du build revient")
	check(HeroLook.body_key(HeroLook.current()) == before, "apparence du build retrouvée")
	mg.wear("vent")
	check(str(game.flags.get(Masques.WORN_FLAG, "")) == "vent", "le choix est un drapeau sauvegardé")


func _cycle() -> void:
	print("New Game+")
	var kept: Dictionary = cycles.kept_flags(game.flags)
	check(kept.get("masque_ronce", false) and kept.get("masque_ronce_pierre", false), "masques ramassés et accrochés gardés")
	check(kept.get(Masques.GRAFT_FLAG, false), "la greffe ne retombe pas")
	check(str(kept.get(Masques.WORN_FLAG, "")) == "vent", "le masque porté reste porté")


func _etages() -> void:
	print("Étages")
	var m = await _new_main(1)
	var map = m.etage_map
	check(map.masques.size() == 1 and map.masques[0].id == "etage1" and map.masques[0].etage == 1, "étage I : son masque")
	var room: Dictionary = map.room("ronce")
	var d: Array = Masques.entry("etage1")["decalage"]
	check(map.masques[0].position == room["pos"] + Vector2(d[0], d[1]), "dans sa chambre, décalé")
	_put(m, map.masques[0].position)
	await _frames(4)
	check(Masques.found("etage1"), "ramassé sous terre aussi")
	# Le masque des galeries est au fond de la niche de la seizième mesure : hors d'atteinte depuis
	# l'extérieur de sa palissade (le héros y est tenu à rayon + demi-épaisseur + sa taille).
	var niche := {}
	for c in etages.value("curiosites", [], 2):
		if c is Dictionary and str(c.get("sorte", "")) == "seizieme":
			niche = c
	var e2: Dictionary = Masques.entry("etage2")
	if niche.is_empty() or str(niche.get("chambre", "")) != str(e2.get("chambre", "")):
		check(false, "galeries : la niche de la seizième mesure est dans la chambre du masque")
	else:
		var nd: Array = niche["decalage"]
		var md: Array = e2["decalage"]
		var dist := Vector2(md[0] - nd[0], md[1] - nd[1]).length()
		var rayon := float(niche.get("rayon", 70.0))
		check(dist + Masques.value("contact", 34.0) < rayon + 16.0 + 14.0, "galeries : masque hors d'atteinte depuis l'extérieur de la niche (%.0f px)" % dist)
		check(dist < rayon - 16.0 - 14.0 + 34.0, "galeries : masque atteignable depuis l'intérieur de la niche")
	etages.set_current(4)
	await _frames(4)
	check(map.masques.size() == 1 and map.masques[0].id == "fond", "au fond : le masque du fond")
	var fond = map.masques[0]
	await _frames(2)
	check(not fond.visible, "caché tant que la Racine de la Flétrissure tient")
	_put(m, fond.position)
	await _frames(4)
	check(not Masques.found("fond"), "on ne peut pas le prendre avant")
	_put(m, fond.position + Vector2(300, 0))
	game.flags["fond_vaincu"] = true
	await _frames(20)
	check(fond.visible, "visible une fois le fond vaincu")
	_put(m, fond.position)
	await _frames(4)
	check(Masques.found("fond"), "puis ramassé")
	m.queue_free()
	await _frames(2)
