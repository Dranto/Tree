## Test des trouvailles de Ronce (secrets R1) : la haie forcée (fermée, sourde aux coups, ouverte par la charge d'un Chargeur, souche trouvée, rôdeur) et le nid aîné (réveil sur ses racines, trois vagues, rendormi par la mort du héros, ouvert), état retrouvé au chargement, et les détails du roncier (traces des charges, arme enlacée).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_ronce_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Details = preload("res://scripts/world_art/ronce_details.gd")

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
	root.get_node("Etages").forced = 0
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	_clear(m)
	m.spawn_paused = true
	return m


func _clear(m) -> void:
	for e in m.enemies:
		if is_instance_valid(e):
			e.queue_free()
	m.enemies.clear()


func _find(m, id: String):
	for c in m.curiosites:
		if c.id == id:
			return c
	return null


func _run() -> void:
	game = root.get_node("Game")
	var m = await _new_main()
	m.player.invuln = 1.0e6
	await _haie(m)
	await _nid(m)
	await _details(m)
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _blocked(m, h) -> bool:
	for i in 64:
		var p: Vector2 = h.position + Vector2.from_angle(TAU * i / 64.0) * h.ring()
		if m.flora.push_out(p, m.player.radius) == p:
			return false
	return true


func _haie(m) -> void:
	print("La haie forcée")
	var h = _find(m, "ronce_haie")
	check(h != null and h.region == "ronce", "posée dans le roncier")
	if h == null:
		return
	var d: float = h.position.length()
	check(d >= 1100.0 and d <= 2500.0, "loin de la graine et du bout du monde (%d px)" % d)
	check(not h.bushes.is_empty() and _blocked(m, h), "la haie fait le tour sans trou (%d buissons)" % h.bushes.size())
	# Le rôdeur : un Chargeur apparaît à côté quand le héros approche.
	m.player.position = h.position + Vector2(h.ring() + 200.0, 0)
	await _frames(3)
	check(not is_instance_valid(h.prowler), "aucun rôdeur quand plus rien ne doit naître (combat de boss)")
	m.spawn_paused = false
	await _frames(3)
	m.spawn_paused = true
	check(is_instance_valid(h.prowler) and h.prowler.behavior == "charger", "un Chargeur rôde près")
	_clear(m)
	h.prowl_wait = 1.0e6
	# Échec : un Flétri qui marche contre la haie ne l'ouvre pas, un Chargeur qui charge ailleurs non plus.
	var b0 = h.bushes[0]
	var out: Vector2 = (b0.position - h.position).normalized()
	var walker = m.spawn_enemy_kind("rejeton", b0.position + out * 40.0, 1.0)
	var far = m.spawn_enemy_kind("chargeur", h.position + Vector2(0, h.ring() + 400.0), 1.0)
	far.state = "charge"
	far.attack_dir = Vector2.DOWN
	await _frames(30)
	check(not h.is_open() and _blocked(m, h), "ni un Flétri contre elle ni une charge au loin ne l'ouvrent")
	_clear(m)
	# Une charge qui la percute l'ouvre.
	var c = m.spawn_enemy_kind("chargeur", b0.position + out * 120.0, 1.0)
	c.state = "charge"
	c.travelled = 0.0
	c.attack_dir = -out
	await _frames(30)
	check(h.is_open() and not h.done, "la charge d'un Chargeur brise la haie")
	check(game.flags.has("curio_ronce_haie_breche"), "la brèche est notée")
	var gap: Vector2 = h.position + out * h.ring()
	check(m.flora.push_out(gap, m.player.radius) == gap, "on passe par la brèche")
	_clear(m)
	var pts: int = game.points
	m.player.position = h.position + Vector2(10, 0)
	await _frames(3)
	check(h.done and game.flags.get("curio_ronce_haie", false), "la souche trouvée : résolue")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_belier") or game.has_graft("greffe_belier"), "la greffe du Bélier tombe")
	# Chargement : une haie recréée se retrouve ouverte et résolue.
	var again = load("res://scripts/curiosite.gd").create(h.data)
	again.main = m
	again.region = "ronce"
	again.position = h.position + Vector2(4000, 0)
	m.add_child(again)
	await _frames(1)
	check(again.done and again.is_open() and again.bushes.size() < h.bushes.size() + 4, "rechargée : brèche ouverte, rien de plus à gagner")
	check(game.points == pts + 1, "pas de second point")
	again.queue_free()
	await _frames(1)
	# Partie chargée après la création (Continuer) : brèche notée, souche pas trouvée ; la haie recréée
	# sans ces drapeaux s'ouvre dès qu'ils arrivent, au même angle.
	var angle: float = game.flags["curio_ronce_haie_breche"]
	var keep: Dictionary = game.flags.duplicate()
	game.flags.erase("curio_ronce_haie")
	game.flags.erase("curio_ronce_haie_breche")
	var late = load("res://scripts/curiosite.gd").create(h.data)
	late.main = m
	late.region = "ronce"
	late.position = h.position + Vector2(4000, 0)
	m.add_child(late)
	await _frames(1)
	check(not late.is_open(), "sans drapeau : haie fermée")
	game.flags["curio_ronce_haie_breche"] = angle
	await _frames(2)
	check(late.is_open() and is_equal_approx(late.breach, angle) and is_equal_approx(float(game.flags["curio_ronce_haie_breche"]), angle), "drapeaux chargés ensuite : brèche rouverte au même angle")
	game.flags = keep
	late.queue_free()
	await _frames(1)
	# Haie déjà résolue dans la partie chargée ensuite : même angle, pas celui de la graine.
	game.flags.erase("curio_ronce_haie")
	game.flags.erase("curio_ronce_haie_breche")
	var solved = load("res://scripts/curiosite.gd").create(h.data)
	solved.main = m
	solved.region = "ronce"
	solved.position = h.position + Vector2(4000, 0)
	m.add_child(solved)
	await _frames(1)
	game.flags["curio_ronce_haie_breche"] = angle
	game.flags["curio_ronce_haie"] = true
	await _frames(2)
	check(solved.done and is_equal_approx(solved.breach, angle) and is_equal_approx(float(game.flags["curio_ronce_haie_breche"]), angle), "résolue dans la partie chargée ensuite : brèche au même angle")
	game.flags = keep
	solved.queue_free()
	await _frames(1)


func _nid(m) -> void:
	print("Le nid aîné")
	var n = _find(m, "ronce_nid_aine")
	check(n != null and n.region == "ronce", "posé dans le roncier")
	if n == null:
		return
	var d: float = n.position.length()
	check(d >= 1100.0 and d <= 2500.0, "loin de la graine (%d px)" % d)
	m.player.position = n.position + Vector2(n.roots_radius() + 120.0, 0)
	await _frames(10)
	check(n.state == "dort", "endormi tant qu'on ne marche pas sur ses racines")
	m.player.position = n.position + Vector2(n.roots_radius() * 0.7, 0)
	await _frames(3)
	check(n.state == "vague", "marcher sur ses racines le réveille")
	await _frames(int(60 * 0.4 * 5))
	# Compter les pontes, pas les vivants : un Rejeton peut déjà être tombé (coups du héros, autres tests).
	check(n.laid >= 3 and not n.young.is_empty(), "il pond des Rejetons (%d)" % n.laid)
	# Mourir le rendort.
	m.player_died()
	await _frames(3)
	check(n.state == "dort" and n.wave == 0, "le héros tombe : il se rendort")
	m.player.invuln = 1.0e6
	_clear(m)
	m.player.position = n.position + Vector2(n.roots_radius() * 0.7, 0)
	var waves := 0
	for i in 60 * 40:
		await physics_frame
		for y in n.young:
			if is_instance_valid(y) and not y.dead:
				y.take_damage(1.0e6, false)
		if n.done:
			break
		waves = maxi(waves, n.wave + 1)
	check(n.done and game.flags.get("curio_ronce_nid_aine", false), "trois vagues vaincues : il s'ouvre (%d vagues)" % waves)
	check(waves == 3, "trois vagues")
	check(game.grafts_on_ground.has("greffe_nid_aine") or game.has_graft("greffe_nid_aine"), "la greffe du Nid aîné tombe")
	var again = load("res://scripts/curiosite.gd").create(n.data)
	again.main = m
	again.position = n.position + Vector2(5000, 0)
	m.add_child(again)
	await _frames(1)
	check(again.done and again.state == "ouvert", "rechargé : ouvert en églantier")
	again.queue_free()
	_clear(m)
	await _frames(1)


func _details(m) -> void:
	print("Détails du roncier")
	var life = m.world_fx.life
	Details.trace(life, Vector2(-300, -300))
	var tr = Details._traces
	tr.segs.clear()
	tr._last_t = -100.0
	Details.trace(life, Vector2(100, 100))
	Details.trace(life, Vector2(180, 110))
	check(is_instance_valid(tr) and tr.segs.size() == 2 and tr.segs[1]["a"] == Vector2(100, 100), "une charge laisse un couloir de tiges couchées")
	tr._clock += Details.TRACE_TIME + 1.0
	tr._process(0.6)
	check(tr.segs.is_empty(), "les ronces se relèvent")
	Details.ensure(life)
	var arme = Details._arme
	check(is_instance_valid(arme) and arme.get_parent() == m.flora.trees_parent, "l'arme enlacée est posée dans le décor")
	var sanct := Vector2.ZERO
	for s in get_nodes_in_group("sanctuaire"):
		if str(s.get("id")) == "epine":
			sanct = s.position
	if sanct != Vector2.ZERO:
		var dd: float = arme.position.distance_to(sanct)
		check(dd > 90.0 and dd < 260.0, "près du sanctuaire de l'Épine (%d px)" % dd)
	Details.ensure(life)
	check(Details._arme == arme, "une seule arme")
