## Test des lieux de la surface : sanctuaires, autels, secrets, trouvailles, masques d'avant et pierres de rejeu sont posés dans le monde, atteignables et sans se gêner.
## Lancer : tools/godot.sh --headless -s res://tests/emplacements_test.gd
extends SceneTree

const Regions = preload("res://scripts/regions.gd")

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


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	for i in 2:
		await physics_frame
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.player.set_physics_process(false)

	var pr: float = main.player.radius
	var places: Array = []   # [nom, position, rayon d'interaction, région attendue]
	for s in main.sanctuaries:
		places.append(["sanctuaire " + s.id, s.position, 64.0, s.region])
	for a in main.altars:
		places.append([a.kind + " " + a.id, a.position, 70.0, a.region])
	for c in main.curiosites:
		var r := maxf(float(c.data.get("rayon", 70.0)), maxf(float(c.data.get("clairiere", 0.0)), float(c.data.get("racines", 0.0))))
		places.append(["trouvaille " + c.id, c.position, r, c.region])
	for m in main.masques:
		places.append(["masque " + m.id, m.position, 30.0, m.region])
	for n in main.get_children():
		if n.get_script() != null and n.get_script().resource_path.ends_with("replay_stone.gd"):
			# La pierre de la Flétrissure est au pied de la graine, au centre du monde : dans aucune région.
			places.append(["pierre de rejeu " + n.arena.region, n.position, 46.0, "" if n.arena.region == "finale" else n.arena.region])

	print("Lieux de la surface : %d" % places.size())
	var h: float = Regions.WORLD_HALF - pr
	for p in places:
		var pos: Vector2 = p[1]
		check(absf(pos.x) <= h and absf(pos.y) <= h, "%s dans le carré du monde (%s)" % [p[0], pos])
		if p[3] != "":
			check(Regions.region_at(pos) == p[3], "%s dans sa région (%s, trouvé « %s »)" % [p[0], p[3], Regions.region_at(pos)])
		# Hors des arènes : une arène fermée repousse le héros hors de son mur, une arène ouverte
		# lance le combat dès qu'on y entre.
		for reg in main.arenas:
			var a = main.arenas[reg]
			var d: float = pos.distance_to(a.center)
			check(d > a.max_radius + pr + 16.0, "%s hors de l'arène de %s (%.0f px du centre, mur à %.0f)" % [p[0], reg, d, a.max_radius])
		# Hors du corps des Cœurs (obstacle) et de leur zone de siège.
		for heart in main.all_hearts:
			var d: float = pos.distance_to(heart.center)
			check(d > heart.zone + p[2] * 0.5, "%s hors de la zone du Cœur %s (%.0f px, zone %.0f)" % [p[0], heart.flag, d, heart.zone])
		# Hors des buissons d'épines.
		check(main.flora.push_out(pos, 8.0) == pos, "%s hors des buissons d'épines" % p[0])

	# Les zones de siège des Cœurs : dans le monde, hors des arènes et sans se toucher entre elles.
	print("Cœurs")
	for heart in main.all_hearts:
		var c: Vector2 = heart.center
		check(absf(c.x) + heart.zone <= Regions.WORLD_HALF and absf(c.y) + heart.zone <= Regions.WORLD_HALF, "zone du Cœur %s dans le monde" % heart.flag)
		for reg in main.arenas:
			var a = main.arenas[reg]
			check(c.distance_to(a.center) > a.max_radius + heart.zone, "zone du Cœur %s hors de l'arène de %s" % [heart.flag, reg])
		for other in main.all_hearts:
			if other != heart and other.get_instance_id() > heart.get_instance_id():
				check(c.distance_to(other.center) > heart.zone + other.zone, "zones des Cœurs %s et %s séparées" % [heart.flag, other.flag])

	# Devant chaque arène (reprise d'une partie sauvée en plein combat, sève tombée face au boss) : la
	# place est libre, le héros y est posé sans être poussé.
	print("Entrées des arènes")
	for reg in main.arenas:
		var at: Vector2 = main.arenas[reg].entrance()
		check(main.flora.push_out(at, pr) == at, "entrée de l'arène de %s hors des buissons (%s)" % [reg, at])
		check(main.clamp_to_world(at) == at, "entrée de l'arène de %s dans le monde" % reg)
		for heart in main.all_hearts:
			check(at.distance_to(heart.center) > heart.body_radius + pr, "entrée de l'arène de %s hors du Cœur %s" % [reg, heart.flag])

	# Un lieu ne tombe pas dans la zone d'un autre (on s'y tiendrait pour l'un en déclenchant l'autre).
	# Les masques d'avant sont cachés exprès près de leur trouvaille ; une pierre de rejeu reste en dehors
	# de toute la place d'une trouvaille (le Nid de l'aîné se réveillait sous la pierre de l'Épine).
	print("Lieux qui se chevauchent")
	for i in places.size():
		for j in range(i + 1, places.size()):
			var a: Array = places[i]
			var b: Array = places[j]
			if str(a[0]).begins_with("masque") or str(b[0]).begins_with("masque"):
				continue
			var d: float = a[1].distance_to(b[1])
			var stone: bool = str(a[0]).begins_with("pierre") or str(b[0]).begins_with("pierre")
			var limit: float = a[2] + b[2] if stone else maxf(a[2], b[2]) + 20.0
			check(d >= limit, "%s et %s ne se gênent pas (%.0f px, au moins %.0f)" % [a[0], b[0], d, limit])

	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	main.queue_free()
	quit(1 if failures > 0 else 0)
