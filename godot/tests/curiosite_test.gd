## Test du socle des trouvailles (scripts/curiosite.gd) : création par sorte ou script, place en surface et dans un étage, drapeau « vu », énigme à pas fixe, récompense donnée une seule fois (drapeau, point d'arbre, greffe au sol), état retrouvé au chargement, trouvailles d'étage posées et remplacées quand l'étage change.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosite_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")
const Content = preload("res://scripts/content.gd")
const FAKE := "res://tests/curiosite_fake.gd"

## Chargé après les autoloads (le socle les nomme).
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


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	Curio = load("res://scripts/curiosite.gd")
	Curio.warn = false
	_data()
	var m = await _new_main(0)
	await _surface(m)
	m.queue_free()
	await _frames(2)
	game.reset()
	await _etage()
	game.reset()
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _data() -> void:
	print("Données")
	check(Curio.create({"id": "x", "sorte": "inconnue_de_test"}) == null, "sorte inconnue : rien de créé")
	var c = Curio.create({"id": "x", "script": FAKE})
	check(c != null and c.id == "x", "script donné : trouvaille créée")
	c.free()
	var ids: Array = []
	for reg in Regions.ids():
		for e in Regions.def(reg).get("curiosites", []):
			check(not ids.has(e.get("id")), "id unique : %s" % e.get("id"))
			ids.append(e.get("id"))
			check(Curio.create(e) != null, "« %s » : sorte connue" % e.get("id"))
			var g := str(e.get("graft", ""))
			check(g == "" or Content.grafts().has(g), "« %s » : greffe connue" % e.get("id"))
	var srcs := 0
	for id in Content.grafts():
		if "curiosite" in Content.grafts()[id].get("sources", []):
			srcs += 1
	check(srcs >= 19, "les greffes des trouvailles existent (%d)" % srcs)


func _surface(m) -> void:
	print("En surface")
	var reg: String = Regions.ids()[0]
	var e := {"id": "essai_surface", "script": FAKE, "graft": "greffe_belier", "points": 1, "dist": 1500.0, "side": 0.3, "tenir": 0.5}
	var p: Vector2 = Curio.surface_position(e, reg)
	var sector: float = absf(angle_difference(p.angle(), Regions.angle_of(reg)))
	check(absf(p.length() - 1500.0) < 1.0 and sector <= Regions.half_width() + 0.01, "place dans le secteur de la région")
	var c = Curio.create(e)
	c.main = m
	c.region = reg
	c.position = m.player.position + Vector2(400, 0)
	m.add_child(c)
	await _frames(2)
	check(c.is_in_group("curiosite") and c.setups == 1 and not c.done, "posée, préparée, pas résolue")
	check(c.ticks > 0, "l'énigme tourne à pas fixe")
	check(not game.flags.get("curio_essai_surface_vu", false), "pas encore vue de loin")
	var pts: int = game.points
	m.player.position = c.position + Vector2(20, 0)
	await _frames(45)
	check(game.flags.get("curio_essai_surface_vu", false), "vue de près : drapeau « _vu »")
	check(c.done and game.flags.get("curio_essai_surface", false), "résolue : drapeau posé")
	check(game.points == pts + 1 and c.solved_calls == 1, "un point d'arbre, on_solved une fois")
	check(game.grafts_on_ground.has("greffe_belier") or game.has_graft("greffe_belier"), "la greffe prévue tombe")
	var ticks: int = c.ticks
	c.solve()
	await _frames(3)
	check(game.points == pts + 1 and c.solved_calls == 1 and c.ticks == ticks, "résolue : plus de récompense ni d'énigme")
	var again = Curio.create(e)
	again.main = m
	m.add_child(again)
	await _frames(1)
	check(again.done and again.restored == 1 and game.points == pts + 1, "recréée (chargement) : état final, sans récompense")
	again.queue_free()
	c.queue_free()


func _etage() -> void:
	print("Dans un étage")
	var e1 := {"id": "essai_chambre", "script": FAKE, "chambre": "ronce", "decalage": [30, -20]}
	var e2 := {"id": "essai_couloir", "script": FAKE, "couloir": ["puits", "ronce"], "t": 0.5}
	var e3 := {"id": "essai_perdu", "script": FAKE, "chambre": "nulle_part"}
	var saved: Dictionary = etages._data.duplicate(true)
	etages._data["etages"]["1"]["curiosites"] = [e1, e2, e3]
	# L'étage II garde ses propres trouvailles (galeries) : vidées ici pour voir celles d'avant partir.
	etages._data["etages"]["2"]["curiosites"] = []
	var m = await _new_main(1)
	var map = m.etage_map
	var room: Dictionary = map.room("ronce")
	check(Curio.etage_position(e1, map) == room["pos"] + Vector2(30, -20), "chambre + décalage")
	check(Curio.etage_position(e2, map).distance_to(map.room("puits")["pos"].lerp(room["pos"], 0.5)) < 0.5, "milieu d'un couloir")
	check(Curio.etage_position(e3, map) == null, "chambre absente : pas de place")
	var ids: Array = map.curiosites.map(func(c): return c.id)
	ids.sort()
	check(ids == ["essai_chambre", "essai_couloir"], "les trouvailles de l'étage sont posées (%s)" % ", ".join(ids))
	check(map.curiosites[0].etage == 1, "elles savent leur étage")
	var first = map.curiosites[0]
	etages.set_current(2)
	await _frames(4)
	check(not is_instance_valid(first) or first.is_queued_for_deletion(), "étage suivant : celles d'avant partent")
	check(map.curiosites.is_empty(), "l'étage II n'en a pas ici")
	etages._data = saved
	m.queue_free()
	await _frames(2)
