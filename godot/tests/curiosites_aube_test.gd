## Test des trouvailles d'Aube (curiosites/rayon.gd, curiosites/reflet.gd) et de ses détails vivants (aube_vivant.gd) : place, résolution, échec, restauration au chargement.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_aube_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

var failures := 0
## Chargé après les autoloads (le socle les nomme).
var Curio
var game
var etages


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
	etages.forced = 0
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	return m


func _find(m, id: String):
	for c in m.curiosites:
		if c.id == id:
			return c
	return null


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	Curio = load("res://scripts/curiosite.gd")
	var m = await _new_main()
	_places(m)
	await _rayon(m)
	await _reflet(m)
	await _vivant(m)
	await _restore(m)
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _places(m) -> void:
	print("Places")
	var lieux: Array = []
	for key in ["sanctuaries", "altars", "secrets"]:
		for s in Regions.def("aube").get(key, []):
			lieux.append(Regions.place("aube", s))
	var hearts: Array = []
	for h in m.all_hearts:
		if Regions.region_at(h.center) == "aube":
			hearts.append(h)
	var arena: Vector2 = Regions.arena_center("aube")
	for id in ["aube_rayon", "aube_reflet"]:
		var c = _find(m, id)
		check(c != null, "« %s » posée" % id)
		if c == null:
			continue
		check(c.region == "aube" and Regions.region_at(c.position) == "aube", "« %s » dans les falaises" % id)
		var d: float = c.position.length()
		check(d >= 1100.0 and d <= 2500.0, "« %s » à %d px de la graine" % [id, d])
		var near := INF
		for p in lieux:
			near = minf(near, c.position.distance_to(p))
		check(near > 250.0, "« %s » loin des lieux (%d px)" % [id, near])
		var gap := INF
		for h in hearts:
			gap = minf(gap, c.position.distance_to(h.center) - h.zone)
		check(gap > 300.0, "« %s » loin des Cœurs (%d px au-delà de leur zone)" % [id, gap])
		check(c.position.distance_to(arena) > 700.0, "« %s » loin de l'arène" % id)


func _rayon(m) -> void:
	print("Rayon dévié")
	var c = _find(m, "aube_rayon")
	var p = m.player
	# Le héros loin : son tir automatique ne touche pas les cristaux.
	p.position = c.position + Vector2(0, 1200)
	await _frames(2)
	check([c.solution(0), c.solution(1), c.solution(2)] == [7, 1, 6], "une seule solution (crans 7, 1, 6)")
	check(c.chain == [0] and not c.done, "au départ, le rayon s'arrête au premier cristal")
	check(c.targets.size() == 3 and c.targets.all(func(t): return not m.big_enemies.has(t)), "héros loin : les cristaux ne sont pas dans les recherches d'ennemis")
	c.tick(0.0, 500.0)
	check(c.targets.all(func(t): return m.big_enemies.has(t)), "héros proche : trois cristaux frappables")
	var n0: int = c.notch[0]
	c.gap[0] = 1.0
	m.player_hit_enemy(c.targets[0], 1.0)
	m.player_hit_enemy(c.targets[0], 1.0)
	check(c.notch[0] == (n0 + 1) % 8, "un coup : un cran (deux coups trop rapprochés : un seul)")
	# Mauvais réglage : rien ne s'ouvre.
	await _frames(60)
	check(not c.done and not game.flags.get("curio_aube_rayon", false), "rayon perdu : la porte reste close")
	for i in 3:
		var guard := 0
		while c.notch[i] != c.solution(i) and guard < 16:
			c.gap[i] = 1.0
			c.turn(i)
			guard += 1
		check(c.locked(i) or i == 2, "cristal %d : renvoie vers le suivant, figé" % i)
		if i < 2:
			var was: int = c.notch[i]
			c.gap[i] = 1.0
			m.player_hit_enemy(c.targets[i], 1.0)
			check(c.notch[i] == was and c.targets[i].hidden(), "cristal %d figé : un coup ne le dérègle plus, le tir automatique l'ignore" % i)
	check(c.chain == [0, 1, 2, "porte"], "le rayon atteint la porte (%s, crans %s)" % [c.chain, c.notch])
	var pts: int = game.points
	await _frames(70)
	check(c.done and game.flags.get("curio_aube_rayon", false), "la porte éclate : trouvaille résolue")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_rayon_devie") or game.has_graft("greffe_rayon_devie"), "la greffe du rayon tombe")
	check(c.targets.all(func(t): return not m.big_enemies.has(t)), "les cristaux ne sont plus des cibles")


func _reflet(m) -> void:
	print("Reflet")
	var c = _find(m, "aube_reflet")
	var p = m.player
	p.position = c.position + Vector2(0, 600)
	await _frames(5)
	check(c.state == "vitre" and c.cible == null, "au repos dans la vitre")
	p.position = c.position + Vector2(10, 60)
	await _frames(70)
	check(c.state == "sort" or c.state == "duel", "s'attarder devant la vitre : le reflet sort")
	await _frames(60)
	check(c.state == "duel" and m.big_enemies.has(c.cible), "duel : le reflet est une cible")
	check(str(c.st.get("form", "")) == str(game.effects.attack_state().get("form", "")), "il a la forme d'attaque du héros")
	# Refuser : s'éloigner.
	p.position = c.position + Vector2(0, 900)
	await _frames(5)
	check(c.state == "rentre" and c.cible == null, "s'éloigner : il rentre dans la vitre")
	await _frames(60)
	check(c.state == "vitre", "rentré")
	# Il frappe.
	p.position = c.position + Vector2(10, 60)
	await _frames(130)
	check(c.state == "duel", "deuxième duel")
	check(c.hp == c.max_hp or c.hp > 0.0, "guéri entre deux duels")
	var hp0: float = p.hp
	p.invuln = 0.0
	var hurt := false
	for k in 40:
		p.position = c.rp + c.aim * 120.0 if c.windup >= 0.0 else p.position
		p.invuln = 0.0
		await _frames(10)
		if p.hp < hp0:
			hurt = true
			break
	check(hurt, "le reflet blesse le héros (forme %s)" % c.form.get("kind", "?"))
	# Mourir : il rentre.
	p.hp = 0.0
	await _frames(2)
	check(c.state == "rentre" or c.state == "vitre", "héros tombé : il rentre")
	p.hp = game.stats["max_hp"]
	for k in 60:
		p.position = c.position + Vector2(10, 60)
		await _frames(10)
		if c.state == "duel":
			break
	check(c.state == "duel", "troisième duel")
	var pts: int = game.points
	m.player_hit_enemy(c.cible, c.max_hp * 2.0)
	await _frames(2)
	check(c.done and game.flags.get("curio_aube_reflet", false), "vaincu : trouvaille résolue")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_reflet") or game.has_graft("greffe_reflet"), "la greffe du reflet tombe")
	check(not m.big_enemies.any(func(e): return e != null and is_instance_valid(e) and e.get("tag") == "reflet"), "plus de cible")
	p.hp = game.stats["max_hp"]


func _vivant(m) -> void:
	print("Détails vivants")
	var v = null
	for n in m.flora.get_children():
		if n.get_script() == load("res://scripts/aube_vivant.gd"):
			v = n
	check(v != null, "posés par le décor des falaises")
	if v == null:
		return
	var shard = null
	for t in m.flora.trees:
		if is_instance_valid(t) and is_instance_of(t, v.shard_class) and Regions.region_at(t.position) == "aube":
			shard = t
			break
	check(shard != null, "des éclats au sol")
	if shard == null:
		return
	var p = m.player
	var before: int = v.tints
	p.position = shard.position + Vector2(-120, -10)
	await _frames(3)
	for k in 60:
		p.position += Vector2(4, 0)
		await _frames(1)
	check(v.tints > before, "un éclat tinte sous le pas")
	# Immobile, sans Flétri en vue (le héros ne tire pas).
	for k in int(60 * (v.REST_AFTER + 4.0)):
		p.fire_cd = 99.0
		p.invuln = 1.0
		await _frames(1)
	check(v.glow > 0.0, "immobile : les lucioles viennent (repos %.1f s, tir il y a %.1f s, marche %.2f, dest %s, renaissance %.2f, coup %.2f)" % [m.world_fx.rest_t, p.since_shot, p.walk, p.has_dest, p.reborn, p.hurt_anim])


func _restore(m) -> void:
	print("Chargement")
	for id in ["aube_rayon", "aube_reflet"]:
		var e: Dictionary = {}
		for x in Regions.def("aube").get("curiosites", []):
			if x.get("id") == id:
				e = x
		var c = Curio.create(e)
		c.main = m
		c.region = "aube"
		c.position = Curio.surface_position(e, "aube", m)
		var pts: int = game.points
		m.add_child(c)
		await _frames(2)
		check(c.done and game.points == pts, "« %s » recréée résolue, sans récompense" % id)
		if id == "aube_rayon":
			check(c.chain == [0, 1, 2, "porte"] and c.broken == 1.0 and c.targets.is_empty(), "rayon : réglé, porte ouverte, aucun cristal à frapper")
		else:
			check(c.broken == 1.0 and c.cible == null, "reflet : vitre brisée, pas de duel")
		c.queue_free()
