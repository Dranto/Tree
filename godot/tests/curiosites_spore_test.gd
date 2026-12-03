## Test des trouvailles du marais (regions/spore.json › curiosites) : le rond qui chante (notes dans la gamme de la zone, phrase chantée à l'approche, fausse note qui éteint le rond, phrase rejouée qui fait lever le tronc creux) et la sporée fuyante (fuite d'un roseau à l'autre, éclatée par une ruée ou un tir puis revenue au départ, suivie jusqu'au terrier) ; résolution, échec, état retrouvé au chargement ; rainettes qui plongent.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_spore_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")
const Harmony = preload("res://scripts/harmony.gd")

var Curio
var Rond
## Chargé après les autoloads (il nomme Sfx).
var SporeVivant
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


func _run() -> void:
	game = root.get_node("Game")
	root.get_node("Etages").forced = 0
	Curio = load("res://scripts/curiosite.gd")
	Rond = load("res://scripts/curiosites/rond.gd")
	SporeVivant = load("res://scripts/world_art/spore_vivant.gd")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	m.spawn_paused = true
	_place(m)
	await _rond(m)
	await _sporee(m)
	await _frogs(m)
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _clear(m) -> void:
	for e in m.enemies:
		e.queue_free()


func _find(m, id: String):
	for c in m.curiosites:
		if c.id == id:
			return c
	return null


## Les deux trouvailles sont posées dans le marais, loin des lieux de la région.
func _place(m) -> void:
	print("Place")
	for id in ["spore_rond", "spore_sporee"]:
		var c = _find(m, id)
		check(c != null and c.region == "spore", "%s posée dans le marais" % id)
		if c == null:
			continue
		check(Regions.region_at(c.position) == "spore", "%s : dans le secteur de Spore" % id)
		var near := INF
		for a in m.altars:
			near = minf(near, a.position.distance_to(c.position))
		check(near > 250.0, "%s : loin des autels et du secret (%d px)" % [id, near])
		var d: float = c.position.length()
		check(d > 1100.0 and d < 2500.0, "%s : entre 1100 et 2500 px de la graine (%d)" % [id, d])


func _rond(m) -> void:
	print("Le rond qui chante")
	var h := Harmony.region("spore")
	var pcs: Array = []
	for i in 5:
		pcs.append(Rond.pitch_class(i))
		check(h["scale"].has(Rond.pitch_class(i)), "note %d dans la gamme du marais (%s)" % [i, Harmony.pc_name(Rond.pitch_class(i))])
	var uniq := {}
	for p in pcs:
		uniq[p] = true
	check(uniq.size() == 5, "cinq notes différentes")
	check(Rond.interval(0) == 0 and Rond.interval(4) > Rond.interval(3) and Rond.interval(1) > Rond.interval(0), "du grave à l'aigu, sur la tonique")
	var c = _find(m, "spore_rond")
	if c == null:
		return
	_clear(m)
	# De loin : rien ne chante.
	m.player.position = c.position + Vector2(0, 700)
	await _frames(20)
	check(c.state == "attente" and c.notes_played.is_empty(), "de loin, le rond se tait")
	# À l'approche (sur la mare, pas sur un champignon) : le centre chante la phrase.
	m.player.position = c.position + Vector2(0, 30)
	await _frames(int(60 * (0.4 + Rond.NOTE_GAP * c.phrase.size())) + 10)
	check(c.state == "ecoute", "à l'approche, le centre a chanté sa phrase")
	var want: Array = c.phrase.map(func(i): return Rond.interval(i))
	check(c.notes_played == want, "la phrase chantée : %s" % [c.notes_played])
	# Fausse note : tout s'éteint.
	var wrong: int = (int(c.phrase[0]) + 1) % 5
	await _step(m, c, wrong)
	check(c.state == "eteint" and c.progress == 0 and not c.done, "fausse note : le rond s'éteint")
	await _frames(int(60 * Rond.DARK_TIME) + 60)
	check(c.state in ["attente", "chant", "ecoute"], "le rond se rallume")
	# La phrase rejouée dans l'ordre.
	var pts: int = game.points
	for i in c.phrase:
		await _step(m, c, int(i))
	check(c.done and game.flags.get("curio_spore_rond", false), "phrase rejouée : résolue")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_rond_chantant") or game.has_graft("greffe_rond_chantant"), "la greffe du rond tombe")
	await _frames(int(60 * Rond.RISE_TIME) + 10)
	check(c.rise >= 1.0, "le tronc creux s'est levé")
	var again = Curio.create(c.data)
	again.main = m
	m.add_child(again)
	await _frames(1)
	check(again.done and again.rise >= 1.0 and game.points == pts + 1, "partie chargée : tronc levé, sans récompense")
	again.queue_free()


## Un pas sur le champignon i, puis retour sur la mare.
func _step(m, c, i: int) -> void:
	m.player.position = c.position + Rond.ring_pos(i)
	await _frames(3)
	m.player.position = c.position + Vector2(0, 30)
	await _frames(3)


func _sporee(m) -> void:
	print("La sporée fuyante")
	var c = _find(m, "spore_sporee")
	if c == null:
		return
	_clear(m)
	check(c.path.size() >= 4, "un chemin de roseaux jusqu'au terrier (%d points)" % c.path.size())
	var inside := true
	for p in c.path:
		inside = inside and Regions.region_at(c.position + p) == "spore"
	check(inside, "tout le chemin est dans le marais")
	m.player.position = c.position + Vector2(-500, 0)
	await _frames(10)
	check(c.state == "pose" and c.at_reed == 0, "elle attend au premier roseau")
	# Approchée : elle fuit au roseau suivant.
	m.player.position = c.position + c.ball + Vector2(-150, 0)
	await _frames(3)
	check(c.state == "vol", "approchée, elle s'envole")
	await _frames(240)
	check(c.state == "pose" and c.at_reed == 1, "posée au roseau suivant")
	# Une ruée qui la traverse : elle éclate et revient au départ.
	m.player.position = c.position + c.ball
	m.player.dash_time = 0.2
	await _frames(2)
	check(c.state == "eclate" and c.bursts == 1, "traversée d'une ruée : elle éclate")
	m.player.dash_time = 0.0
	m.player.position = c.position + Vector2(-600, 0)
	await _frames(int(60 * c.BURST_TIME) + 5)
	check(c.state == "pose" and c.at_reed == 0, "elle renaît au premier roseau")
	# Un tir parti vers elle : elle éclate aussi.
	m.player.position = c.position + c.ball + Vector2(-300, 0)
	await _frames(2)
	m.player.shot_dir = Vector2.RIGHT
	m.player.since_shot = 0.0
	await _frames(1)
	check(c.bursts == 2, "un tir vers elle : elle éclate")
	m.player.position = c.position + Vector2(-600, 0)
	await _frames(int(60 * c.BURST_TIME) + 5)
	# Suivie sans la frapper, jusqu'au terrier.
	var pts: int = game.points
	for k in 40:
		if c.done:
			break
		if c.state == "pose":
			var from: Vector2 = c.path[maxi(c.at_reed - 1, 0)] if c.at_reed > 0 else c.ball + Vector2(-200, 0)
			m.player.position = c.position + c.ball + (from - c.ball).normalized() * 150.0
		await _frames(30)
	check(c.done and game.flags.get("curio_spore_sporee", false), "suivie jusqu'au terrier : résolue")
	check(c.bursts == 2, "jamais frappée pendant la poursuite")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_sporee_doree") or game.has_graft("greffe_sporee_doree"), "la greffe de la sporée tombe")
	var again = Curio.create(c.data)
	again.main = m
	m.add_child(again)
	await _frames(1)
	check(again.done and again.state == "terrier" and game.points == pts + 1, "partie chargée : dans son terrier, sans récompense")
	again.queue_free()


## Rainette au bord d'une mare : elle guette, puis plonge quand le héros passe, et disparaît.
func _frogs(m) -> void:
	print("Rainettes")
	var life = m.world_fx.life
	var mare: Vector2 = m.player.position + Vector2(300, 0)
	var f: Dictionary = life.make_beast("rainette", false, mare + Vector2(-40, 0), "spore")
	f["mare"] = mare
	f["plonge"] = false
	life.fauna.append(f)
	SporeVivant._frogs(life, m.player, 0.016)
	check(not f["plonge"], "de loin, elle guette")
	m.player.position = f["pos"] + Vector2(-60, 0)
	SporeVivant._frogs(life, m.player, 0.016)
	check(f["plonge"] and f["state"] == "fuite", "le héros passe : elle plonge")
	await _frames(60)
	check(not life.fauna.has(f), "elle a disparu dans la mare")
