## Test des trouvailles de la forêt pétrifiée (curiosites/mandragore.gd, curiosites/bosquet.gd) : place dans le secteur de Racine, mandragore qui s'enterre devant une course puis ressort et file à sa racine creuse après 3 s d'immobilité, bosquet que la vie des Cœurs n'atteint pas et qui reverdit arbre par arbre jusqu'au fruit, récompense une seule fois, état retrouvé au chargement.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_racine_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

var Curio
var failures := 0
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
	_place(m)
	await _mandragore(m)
	await _bosquet(m)
	m.queue_free()
	await _frames(2)
	await _reload()
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _place(m) -> void:
	print("Place")
	for id in ["racine_mandragore", "racine_bosquet"]:
		var c = _find(m, id)
		check(c != null and c.region == "racine", "« %s » posée en Racine" % id)
		if c == null:
			continue
		var off: float = absf(angle_difference(c.position.angle(), Regions.angle_of("racine")))
		check(off < Regions.half_width() and Regions.weight(c.position, "racine") > 0.9, "« %s » dans le secteur" % id)
		var near := 1e9
		for a in m.altars:
			near = minf(near, a.position.distance_to(c.position))
		check(near > 250.0, "« %s » loin des autels et secrets (%d px)" % [id, int(near)])
	var b = _find(m, "racine_bosquet")
	if b == null:
		return
	check(b.trees.size() == 4 and b.trees[0].get_parent() == m.flora.trees_parent, "quatre arbres dans le décor trié")
	var stray := 0
	for t in m.flora.trees:
		if t.position.distance_to(b.position) < 150.0 and not t in m.flora.bushes:
			stray += 1
	check(stray == 0, "le bosquet est dégagé du décor ordinaire")


func _mandragore(m) -> void:
	print("Mandragore timide")
	var c = _find(m, "racine_mandragore")
	if c == null:
		return
	var home: Vector2 = c.position
	check(c.den.length() > 120.0, "racine creuse à l'écart (%d px)" % int(c.den.length()))
	# Le héros arrive en courant : elle s'enterre.
	m.player.position = home + Vector2(400, 0)
	await _frames(2)
	for i in 40:
		m.player.position = home + Vector2(400 - i * 8, 0)
		await physics_frame
	check(c.state == "cachee", "une course près d'elle : elle s'enterre")
	# Il bouge à côté : rien ne compte.
	for i in 120:
		m.player.position = home + Vector2(60 + 20 * sin(i * 0.3), 0)
		await physics_frame
	check(c.state == "cachee" and c.calm < 0.5, "il bouge à côté : elle reste cachée")
	# Immobile 3 s à côté : elle ressort et file.
	m.player.position = home + Vector2(70, 10)
	await _frames(190)
	check(c.state == "fuite", "immobile 3 s : elle sort et file")
	var pts: int = game.points
	await _frames(360)
	check(c.done and game.flags.get("curio_racine_mandragore", false), "arrivée à la racine creuse : résolue")
	check(c.trail.size() >= 5, "elle laisse une traînée (%d pousses)" % c.trail.size())
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_mandragore") or game.has_graft("greffe_mandragore"), "la greffe tombe")


func _bosquet(m) -> void:
	print("Bosquet qui reverdit")
	var b = _find(m, "racine_bosquet")
	if b == null:
		return
	m.player.position = b.position + Vector2(0, 220)
	await _frames(2)
	check(b.alive_count() == 0 and not b.done, "au départ, les quatre arbres sont de pierre")
	# La vie de tous les Cœurs purifiés, voisins compris (heart.gd › _life_wave_step), ne l'atteint pas.
	var saved: PackedByteArray = m.ground.data.duplicate()
	for hi in m.all_hearts:
		var k := 0.0
		while k < 1.0:
			k = minf(1.0, k + 0.12 / 2.2)
			m.ground.paint(hi.center, lerpf(140.0, hi.life_radius, k), 0.3)
	var most := 0.0
	for i in 4:
		most = maxf(most, b.life_around(i))
	check(most < float(b.data.get("seuil", 0.6)), "la vie des Cœurs n'atteint pas le bosquet (%.2f)" % most)
	await _frames(30)
	check(b.alive_count() == 0, "aucun arbre ne reverdit par les Cœurs")
	m.ground.data = saved
	# Des Flétris purifiés au pied d'un arbre (main.gd : ground.paint(pos, 46 + r, 0.3)).
	var foot: Vector2 = b.position + b.feet[0]
	for j in 4:
		m.ground.paint(foot + Vector2.from_angle(j * 1.7) * 20.0, 70.0, 0.3)
	await _frames(30)
	check(b.alive_count() == 1 and b.trees[0].alive, "un arbre reverdit quand la terre revit autour de lui")
	check(not b.done, "un seul : pas de fruit")
	var pts: int = game.points
	for i in range(1, 4):
		var f: Vector2 = b.position + b.feet[i]
		for j in 4:
			m.ground.paint(f + Vector2.from_angle(j * 1.7) * 20.0, 70.0, 0.3)
	await _frames(30)
	check(b.alive_count() == 4 and b.fruit >= 0.0, "les quatre ont reverdi : le fruit pousse")
	await _frames(int(60 * 2.2))
	check(b.done and game.flags.get("curio_racine_bosquet", false), "le fruit tombe : résolue")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_bosquet") or game.has_graft("greffe_bosquet"), "la greffe tombe")


func _reload() -> void:
	print("Chargement")
	var m2 = await _new_main()
	var c = _find(m2, "racine_mandragore")
	var b = _find(m2, "racine_bosquet")
	check(c != null and c.done and c.state == "partie", "mandragore retrouvée rentrée")
	check(b != null and b.done and b.alive_count() == 4, "bosquet retrouvé vert")
	if b != null:
		var ok := true
		for t in b.trees:
			ok = ok and t.alive
		check(ok, "ses quatre arbres ont leurs feuilles")
	var trees: Array = b.trees.duplicate() if b != null else []
	m2.queue_free()
	await _frames(3)
	var gone := true
	for t in trees:
		gone = gone and not is_instance_valid(t)
	check(gone, "les arbres partent avec le monde")
