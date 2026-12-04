## Test des trouvailles de l'humus (curiosites/fente.gd, curiosites/lucioles.gd) et des crochets de la loi « nuit » qu'elles lisent (Nuit.GLOW_GROUP, Nuit.set_mask_gain) : la fente dont les traces ne luisent que dans le noir, révélée par l'immobilité (masque baissé) puis ouverte de trois coups ; les six lucioles des chambres qui rejoignent la lanterne et allument le puits ; récompense une seule fois, avancée et état retrouvés.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_humus_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var Nuit
var failures := 0
var game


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


func _new_main():
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	m.spawn_paused = true
	_clear(m)
	return m


func _clear(m) -> void:
	for e in m.enemies:
		if is_instance_valid(e):
			e.queue_free()
	m.enemies = []


func _find(em, id: String):
	for c in em.curiosites:
		if is_instance_valid(c) and c.id == id:
			return c
	return null


func _descend(m) -> void:
	game.flags["puits_ouvert"] = true
	m.etage_map.go_to(1)
	await _frames(4)
	_clear(m)


func _run() -> void:
	Nuit = load("res://scripts/etage_nuit.gd")
	game = root.get_node("Game")
	root.get_node("Settings").bright_night = false
	var m = await _new_main()
	await _descend(m)
	check(Nuit.active(), "la nuit tombe sur l'humus")
	await _fente(m)
	await _lucioles(m)
	var kept: Dictionary = game.flags.duplicate(true)
	m.queue_free()
	await _frames(3)
	await _reload(kept)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _fente(m) -> void:
	print("Ce que la lumière cache")
	var em = m.etage_map
	var c = _find(em, "humus_fente")
	check(c != null and c.etage == 1, "la fente est posée à l'étage I")
	if c == null:
		return
	var a: Vector2 = em.room("seve")["pos"]
	var b: Vector2 = em.room("vent")["pos"]
	var on := Geometry2D.get_closest_point_to_segment(c.position, a, b)
	check(c.position.distance_to(on) < 95.0, "au pied de la paroi du couloir sève–vent")
	check(c.is_in_group(Nuit.GLOW_GROUP), "elle se dessine par-dessus le noir (crochet de la loi)")
	# Loin d'elle, la paroi est noire : les traces luisent.
	m.player.position = em.landing()
	await _frames(3)
	check(c.darkness() > 0.8, "de loin, dans le noir, les traces luisent (%.2f)" % c.darkness())
	# Une lumière (un coup, une compétence) les efface.
	Nuit.add_light(c.position + Vector2(0, -40), 120.0, 0.3)
	await _frames(2)
	check(c.darkness() < 0.3, "une lumière efface les traces")
	await _frames(30)
	# Au pied, la lanterne du masque les efface aussi.
	var spot: Vector2 = c.position + Vector2(30, 40)
	m.player.position = spot
	await _frames(3)
	check(c.darkness() < 0.3, "la lanterne du masque efface les traces")
	# Il bouge à côté : rien ne se montre.
	for i in 150:
		m.player.position = spot + Vector2(25.0 * sin(i * 0.3), 0)
		await physics_frame
	check(c.state == "cachee" and c.reveal < 0.05, "il bouge : la fente reste cachée")
	# Immobile : le masque baisse, puis la fente se montre dans le noir.
	var pts: int = game.points
	m.player.position = spot
	await _frames(150)
	check(Nuit.mask_factor() < 0.5, "immobile, le halo du masque baisse (%.2f)" % Nuit.mask_factor())
	check(c.darkness() > 0.6, "loin de toute lumière, la paroi est noire (%.2f)" % c.darkness())
	var shown := false
	for i in 200:
		await physics_frame
		if c.state == "visible":
			shown = c.target != null and m.big_enemies.has(c.target)
			break
	check(shown, "la fente apparaît et devient frappable (le tir automatique peut la prendre)")
	for i in 3:
		if c.target != null and is_instance_valid(c.target):
			c.target.take_damage(10.0, false)
		await _frames(12)
	check(c.done and game.flags.get("curio_humus_fente", false), "trois coups l'ouvrent : résolue")
	check(c.state == "ouverte" and c.target == null, "ouverte, elle n'est plus une cible")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_ver_luisant") or game.has_graft("greffe_ver_luisant"), "la greffe tombe")
	await _frames(40)


func _lucioles(m) -> void:
	print("Les lucioles égarées")
	var em = m.etage_map
	var c = _find(em, "humus_lucioles")
	check(c != null and c.flies.size() == 6, "six lucioles, une par chambre")
	if c == null or c.flies.size() != 6:
		return
	var ok := true
	var hidden := 0
	for f in c.flies:
		var rm: Dictionary = em.room(f["chambre"])
		if c.data.get("caches", {}).has(f["chambre"]):
			# Chambre d'un gardien : cachée dans un couloir voisin, hors de toute chambre (pas d'arène).
			hidden += 1
			for other in em.rooms:
				ok = ok and f["pos"].distance_to(other["pos"]) > float(other["r"]) + 40.0
			ok = ok and em.keep_inside(f["pos"]).distance_to(f["pos"]) < 1.0
		else:
			ok = ok and f["pos"].distance_to(rm["pos"]) < float(rm["r"]) - 40.0
	check(ok and hidden == 2, "une par chambre ; celles des gardiens cachées dans un couloir, hors des arènes")

	check(is_equal_approx(Nuit.current.mask_gain, 1.0), "lanterne normale au départ")
	for i in 2:
		var f: Dictionary = c.flies[i]
		m.player.position = f["pos"]
		await _frames(3)
	check(c.gathered() == 2 and c.flies[0]["etat"] == "suit", "deux lucioles rejoignent la lanterne")
	check(Nuit.current.mask_gain > 1.1, "la lanterne grandit (%.2f)" % Nuit.current.mask_gain)
	check(game.flags.get("lucioles_humus_" + str(c.flies[0]["chambre"]), false), "avancée gardée dans un drapeau")
	# Remonter puis redescendre : les deux suivent toujours.
	em.go_to(0)
	await _frames(3)
	await _descend(m)
	c = _find(em, "humus_lucioles")
	check(c != null and c.gathered() == 2, "redescendu, les deux lucioles sont toujours là")
	check(Nuit.current.mask_gain > 1.1, "et la lanterne reste grande")
	for i in range(2, 5):
		m.player.position = c.flies[i]["pos"]
		await _frames(3)
	m.player.position = em.shaft_point() + Vector2(0, 120)
	await _frames(30)
	check(c.gathered() == 5 and not c.done and c.landing < 0.0, "à cinq, le puits ne s'allume pas")
	m.player.position = c.flies[5]["pos"]
	await _frames(3)
	check(c.gathered() == 6, "la sixième rejoint la lanterne")
	var pts: int = game.points
	m.player.position = em.shaft_point() + Vector2(0, 120)
	await _frames(int(60 * 2.2))
	check(c.done and game.flags.get("curio_humus_lucioles", false), "les six au bord du puits l'allument : résolue")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_lucioles") or game.has_graft("greffe_lucioles"), "la greffe tombe")
	var lit := 0
	for f in c.flies:
		lit += 1 if f["etat"] == "puits" else 0
	check(lit == 6 and c.night_lights().size() == 6, "les six restent posées au bord du puits, allumées")


## Comme une partie chargée : un monde neuf, puis les drapeaux de la partie.
func _reload(kept: Dictionary) -> void:
	print("Chargement")
	var m2 = await _new_main()
	game.flags = kept
	await _descend(m2)
	var f = _find(m2.etage_map, "humus_fente")
	var l = _find(m2.etage_map, "humus_lucioles")
	check(f != null and f.done and f.state == "ouverte" and f.target == null, "fente retrouvée ouverte")
	check(l != null and l.done and l.landing >= l.LIGHT_UP, "lucioles retrouvées au puits")
	check(Nuit.current != null and Nuit.current.mask_gain > 1.3, "lanterne retrouvée grande")
	m2.etage_map.go_to(0)
	await _frames(3)
	check(not Nuit.active(), "en surface, plus de nuit")
	m2.queue_free()
	await _frames(3)
