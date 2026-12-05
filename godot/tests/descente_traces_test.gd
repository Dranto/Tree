## La descente marque la surface (worldbuilding W1, descente_traces.gd) : les trois états d'un gardien de région et de sa vraie forme, lus sur les drapeaux.
##   - chaque région a sa vraie forme (Mycélium ↔ Spore, Nymphe ↔ Aube, Rhizome ↔ Ronce, Harfang terré ↔
##     Vent, Buveur ↔ Sève, Socle ↔ Racine) ; le fond n'en est pas une ;
##   - avant : gardien vaincu, vraie forme non → une racine de cendre de l'arène vers la Graine (des
##     tronçons au sol), qui part de l'arène, finit près de la Graine et contourne le Cœur ;
##   - pendant : la vraie forme porte le signe brûlé de son gardien (BossBase › brand) ;
##   - après : la racine disparaît, la pierre passe à « racines », la stèle montre le filigrane,
##     l'arène guérie est adulte ;
##   - descente coupée (démo, « actif » faux) : rien ne change.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/descente_traces_test.gd
## Ne lit ni n'écrit la sauvegarde.
extends SceneTree

const Traces = preload("res://scripts/world_art/descente_traces.gd")
const Gardiens = preload("res://scripts/world_art/gardiens_pierres.gd")
const Regions = preload("res://scripts/regions.gd")
const Racines = preload("res://scripts/descente_racines.gd")

const PAIRS := {"spore": [1, "mycelium"], "aube": [1, "nymphe"], "ronce": [2, "rhizome"], "vent": [2, "harfang"],
	"seve": [3, "buveur"], "racine": [3, "socle"]}

var failures := 0
var main


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func game() -> Node:
	return root.get_node("Game")


func _initialize() -> void:
	_run.call_deferred()


func _steps(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _steps(3)
	main.spawn_paused = true
	_pairs()
	await _states()
	await _brand()
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _pairs() -> void:
	for reg in PAIRS:
		check(Traces.pair_of(reg) == PAIRS[reg], "%s : sa vraie forme est %s (étage %d)" % [reg, PAIRS[reg][1], PAIRS[reg][0]])
		check(Traces.region_of(PAIRS[reg][0], PAIRS[reg][1]) == reg, "%s porte le signe de %s" % [PAIRS[reg][1], reg])
	check(Traces.region_of(4, "racine") == "", "le fond n'est la vraie forme d'aucune région")
	check(Traces.pairs().size() == Regions.ids().size(), "une vraie forme par région (%d)" % Traces.pairs().size())


func _roots_of(reg: String) -> Array:
	return main.descente_racines.get_children().filter(func(c): return c.region == reg and not c.is_queued_for_deletion())


func _states() -> void:
	var saved: Dictionary = game().flags.duplicate()
	var reg := "ronce"
	var a = main.arenas[reg]
	check(Traces.stage(reg) == "", "au départ : aucune trace")
	check(main.descente_racines != null and main.descente_racines.shown.is_empty(), "au départ : aucune racine de cendre")
	# Avant : la Mère-Ronce vaincue, le Rhizome pas encore.
	game().flags[Regions.boss_flag(reg)] = true
	a.state = "vaincue"
	check(Traces.stage(reg) == "avant", "Mère-Ronce vaincue : « avant »")
	main.descente_racines.refresh()
	await _steps(2)
	var chunks := _roots_of(reg)
	check(chunks.size() >= 3, "une racine de cendre au sol, en tronçons (%d)" % chunks.size())
	check(not a.adult(), "l'arène guérie reste jeune")
	Gardiens.forget()
	check(Gardiens.state(reg) == "vaincu", "la pierre fleurit, sans radicelles")
	var pts: Array = Racines.trace(reg, a.center, [[a.heart.center, Racines.AVOID_HEART]])
	var p0: Vector2 = pts[0][0]
	var p1: Vector2 = pts[pts.size() - 1][0]
	check(p0.distance_to(a.center) < Racines.FROM_ARENA + 40.0, "elle part de l'arène (%.0f px)" % p0.distance_to(a.center))
	check(p1.length() < Racines.TO_SEED + 60.0, "elle finit près de la Graine (%.0f px)" % p1.length())
	check(not bool(pts[pts.size() - 1][2]), "elle finit sous terre")
	var closest := INF
	for q in pts:
		closest = minf(closest, (q[0] as Vector2).distance_to(a.heart.center))
	check(closest > Racines.AVOID_HEART * 0.7, "elle contourne le Cœur (%.0f px au plus près)" % closest)
	# Après : le Rhizome vaincu.
	game().flags[Traces.true_form_flag(reg)] = true
	check(Traces.stage(reg) == "apres", "Rhizome vaincu : « apres »")
	main.descente_racines.refresh()
	await _steps(2)
	check(_roots_of(reg).is_empty(), "la racine de cendre s'efface")
	check(a.adult(), "l'arène guérie passe au stade adulte")
	Gardiens.forget()
	check(Gardiens.state(reg) == "racines", "la pierre se couvre de radicelles")
	var st = null
	for s in main.steles:
		if s.region == reg:
			st = s
	if st != null:
		st.state = Gardiens.state(reg)
		st._render_portrait()
		check(st._ghost or st.Cuisson.no_render(), "la stèle montre la vraie forme en filigrane")
	# Descente coupée : rien.
	root.get_node("Etages").override_active = false
	check(Traces.stage(reg) == "" and not a.adult(), "sans descente : aucune trace")
	Gardiens.forget()
	check(Gardiens.state(reg) == "vaincu", "sans descente : la pierre reste fleurie")
	main.descente_racines.refresh()
	check(main.descente_racines.shown.is_empty(), "sans descente : aucune racine")
	root.get_node("Etages").override_active = null
	game().flags = saved
	Gardiens.forget()


## Le signe brûlé : chaque vraie forme d'étage le porte, le fond non.
func _brand() -> void:
	var etages = root.get_node("Etages")
	game().flags[etages.WELL_OPEN] = true
	for reg in PAIRS:
		var n: int = PAIRS[reg][0]
		var id: String = PAIRS[reg][1]
		# Les étages d'avant faits, et l'autre gardien de l'étage vaincu (« apres » : l'ordre des gardiens).
		var keep: Dictionary = game().flags.duplicate()
		for k in range(1, n):
			for r in etages.requirements(k):
				game().flags[etages.flag(k, str(r))] = true
		for other in PAIRS:
			if PAIRS[other][0] == n and other != reg:
				game().flags[etages.flag(n, PAIRS[other][1])] = true
		main.etage_map.go_to(n)
		await _steps(4)
		var a = main.etage_map.arena_of(id)
		check(a != null, "étage %d : l'arène de %s" % [n, id])
		if a == null:
			game().flags = keep
			continue
		main.player.position = a.center + Vector2(0, 60)
		main.player.invuln = 1.0e9
		for i in 30:
			await physics_frame
		var b = a.boss
		check(b != null and b.brand_region == reg and b.brand != null, "%s porte le signe brûlé de %s" % [id, reg])
		if b != null:
			var at: Vector2 = b.brand_point()
			check(not at.is_finite() or at.length() < 400.0, "%s : le signe se tient sur le corps (%s)" % [id, at])
		game().flags = keep
	game().flags.clear()
