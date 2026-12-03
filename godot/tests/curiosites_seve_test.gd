## Test des trouvailles de la vallée des sources (scripts/curiosites/ruisseau.gd, bouture.gd) : place dans la région loin des lieux, ruisseau remonté pas à pas (aller tout droit à la source ou perdre le fil ne donne rien), bouture sortie après le Saule et nourrie par les sanctuaires, récompense une seule fois, état retrouvé au chargement, bouture gardée au cycle suivant.
## Aussi les détails vivants de la vallée (world_art/seve_vivant.gd) : crapauds qui coassent sur le temps, libellules qui suivent le héros au-dessus d'une source.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_seve_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

var failures := 0
var game
var m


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
	var mm = load("res://scenes/main.tscn").instantiate()
	root.add_child(mm)
	mm.autosave_enabled = false
	await _frames(3)
	for e in mm.enemies:
		e.queue_free()
	mm.spawn_paused = true
	return mm


func _find(id: String):
	for c in m.curiosites:
		if c.id == id:
			return c
	return null


func _run() -> void:
	game = root.get_node("Game")
	m = await _new_main()
	_places()
	await _ruisseau()
	await _bouture()
	_details()
	m.queue_free()
	await _frames(2)
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


## Les deux trouvailles sont dans la vallée, loin des autels, sanctuaires, Cœurs et de l'arène.
func _places() -> void:
	print("Places")
	var lieux: Array = []
	for n in m.get_tree().get_nodes_in_group("autel") + m.get_tree().get_nodes_in_group("secret") + m.get_tree().get_nodes_in_group("sanctuaire"):
		lieux.append(n.position)
	for s in Regions.def("seve")["heart"]["spots"]:
		lieux.append(Regions.place("seve", s))
	var arena: Vector2 = Regions.arena_center("seve")
	var ar := float(Regions.def("seve")["boss"]["arena"]["radius"])
	var r = _find("seve_ruisseau")
	var b = _find("seve_bouture")
	check(r != null and b != null, "ruisseau et bouture posés")
	if r == null or b == null:
		return
	check(r.pts.size() > 30, "le filet a un long détour (%d points)" % r.pts.size())
	var length := 0.0
	for i in r.pts.size() - 1:
		length += r.pts[i].distance_to(r.pts[i + 1])
	check(length > 1300.0, "le filet fait %d px" % int(length))
	var inside := true
	for q in r.pts:
		inside = inside and Regions.weight(r.position + q, "seve") > 0.6
	check(inside, "tout le filet est dans la vallée")
	for p in [r.position, r.source_position(), b.position]:
		var near := 1e9
		for l in lieux:
			near = minf(near, p.distance_to(l))
		check(near > 250.0, "%s : à %d px du lieu le plus proche" % [p, int(near)])
		check(p.distance_to(arena) > ar + 60.0, "%s : hors de l'arène" % p)
	check(b.position.distance_to(arena) < ar + 300.0, "bouture près de l'étang du Saule (%d px du centre)" % int(b.position.distance_to(arena)))


func _walk(r, from: int, to: int) -> void:
	for i in range(from, to + 1):
		m.player.position = r.position + r.pts[i]
		await _frames(2)


func _ruisseau() -> void:
	print("Ruisseau à remonter")
	var r = _find("seve_ruisseau")
	if r == null:
		return
	var last: int = r.pts.size() - 1
	var pts: int = game.points
	# Aller tout droit à la source : rien.
	m.player.position = r.source_position()
	await _frames(20)
	check(not r.done and r.reached == 0, "aller tout droit à la source ne la trouve pas")
	# Remonter à moitié, puis perdre le fil.
	await _walk(r, 0, last / 2)
	check(r.reached >= last / 2 - 1, "remonter : le fil avance (%d/%d)" % [r.reached, last])
	m.player.position = r.position + r.pts[last / 2] + Vector2(900, 0)
	await _frames(3)
	check(r.reached == 0 and not r.done, "s'éloigner du filet fait perdre le fil")
	# Le remonter jusqu'au bout.
	await _walk(r, 0, last)
	await _frames(3)
	check(r.done and game.flags.get("curio_seve_ruisseau", false), "remonté jusqu'à la source : résolu")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_ruisseau") or game.has_graft("greffe_ruisseau"), "la greffe du ruisseau tombe")
	await _walk(r, 0, last)
	check(game.points == pts + 1, "le remonter encore ne redonne rien")
	var again = load("res://scripts/curiosite.gd").create(r.data)
	again.main = m
	again.position = r.position
	m.add_child(again)
	await _frames(1)
	check(again.done and again.reached == again.pts.size() - 1, "recréé (chargement) : source trouvée, filet remonté")
	again.queue_free()


func _bouture() -> void:
	print("Bouture du Saule")
	var b = _find("seve_bouture")
	if b == null:
		return
	game.flags.erase("seve_boss_vaincu")
	game.flags.erase(b.GARDE)
	m.player.position = b.position
	await _frames(10)
	check(not b.visible and not b.done, "avant le Saule : pas de bouture")
	game.flags["seve_boss_vaincu"] = true
	await _frames(10)
	check(b.visible and not b.done and b.notches() == 0, "après le Saule : la bouture sort, petite, et ne donne rien")
	var sancts: Array = m.get_tree().get_nodes_in_group("sanctuaire").filter(func(s): return s.region == "seve")
	check(sancts.size() == 4, "quatre sanctuaires dans la vallée")
	# Un sanctuaire éteint ne la nourrit pas.
	game.flags.erase("sanctuaire_" + sancts[0].id)
	m.player.position = sancts[0].position
	await _frames(5)
	check(b.notches() == 0, "sanctuaire éteint : pas de cran")
	var n := 0
	for s in sancts:
		game.flags["sanctuaire_" + s.id] = true
		m.player.position = s.position
		await _frames(5)
		n += 1
		check(b.notches() == n, "sanctuaire %s : cran %d" % [s.id, n])
		m.player.position = s.position + Vector2(200, 0)
		await _frames(2)
		m.player.position = s.position
		await _frames(3)
		check(b.notches() == n, "y revenir ne compte qu'une fois")
	var pts: int = game.points
	m.player.position = b.position + Vector2(40, 0)
	await _frames(5)
	check(b.done and game.flags.get("curio_seve_bouture", false), "grande : elle donne sa greffe")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_bouture_saule") or game.has_graft("greffe_bouture_saule"), "la greffe de la bouture tombe")
	check(int(game.flags.get(b.GARDE, 0)) == 1, "un cycle gardé")
	# Cycle suivant : le drapeau est gardé, la bouture est là dès le début, plus haute.
	var kept: Dictionary = root.get_node("Cycles").kept_flags(game.flags)
	check(kept.get(b.GARDE, 0) == 1 and not kept.has("curio_seve_bouture"), "Cycles garde la bouture, pas sa résolution")
	var saved: Dictionary = game.flags
	game.flags = kept
	var again = load("res://scripts/curiosite.gd").create(b.data)
	again.main = m
	again.position = b.position
	m.add_child(again)
	await _frames(3)
	check(again.visible and not again.done and again.notches() == 1, "cycle suivant : déjà là, avec un cran d'avance")
	again.queue_free()
	game.flags = saved


func _details() -> void:
	print("Détails vivants")
	var SV = load("res://scripts/world_art/seve_vivant.gd")
	var DV = load("res://scripts/decor_vallee.gd")
	var BP = load("res://scripts/beat_pulse.gd")
	var music = root.get_node("Music")
	var life = m.world_fx.life
	var spring = null
	for c in m.flora.get_children():
		if c.get_script() == DV.Spring and Regions.weight(c.position, "seve") > 0.9:
			spring = c
			break
	check(spring != null, "une source de la vallée")
	if spring == null:
		return
	var p: Vector2 = spring.position
	m.player.position = p
	var frog: Dictionary = life.make_beast("grenouille", false, p + Vector2(150, 40), "seve")
	var fly: Dictionary = life.make_beast("libellule", false, p + Vector2(-200, -60), "seve")
	var saved: Array = life.fauna
	life.fauna = [frog, fly]
	# Crapauds : sur les temps pairs de la musique, jamais entre deux temps.
	var n := 0
	for b in 40:
		music.clock = (b + 0.5) * BP.LOOP_BEAT
		var before: int = life.marks.size()
		SV._croak(life)
		SV._croak(life)
		if life.marks.size() > before:
			n += 1
			check(b % 2 == 0, "coassement sur un temps pair (%d)" % b)
	check(n >= 3 and n <= 20, "le crapaud coasse de temps en temps (%d fois sur 20 temps pairs)" % n)
	frog["pos"] = p + Vector2(900, 0)
	n = 0
	for b in 40:
		music.clock = (b + 0.5) * BP.LOOP_BEAT
		var before: int = life.marks.size()
		SV._croak(life)
		n += 1 if life.marks.size() > before else 0
	check(n == 0, "trop loin : silence")
	# Libellules : sur une source vivante, elles suivent le héros, à distance.
	spring.alive = false
	var home0: Vector2 = fly["home"]
	SV._dragonflies(life, 0.1)
	check(fly["home"] == home0, "source morte : elles ne suivent pas")
	spring.alive = true
	m.player.position = p + Vector2(10, 0)
	for i in 30:
		SV._dragonflies(life, 0.1)
	var d: float = fly["home"].distance_to(m.player.position)
	check(d < 180.0 and d > 60.0, "source vivante : la libellule suit le héros à distance (%d px)" % int(d))
	life.fauna = saved
