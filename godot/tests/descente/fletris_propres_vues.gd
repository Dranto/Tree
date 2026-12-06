## Vues des Flétris nés sous terre (F-F, un par étage) : dans un étage (« -- --etage=N »), quelques scènes
## figées autour du héros qui montrent ce que la loi fait au Flétri de l'étage (humus : la Courtilière aveugle
## invisible dans le noir parmi des yeux qui luisent, débusquée au bord de la lanterne, sonnée sous un
## champignon, son bond annoncé ; galeries : le Passe-racine fondu dans une porte de racines fermée, qui en
## ressort du côté du héros et le fouette ; nappe : le Silure sous l'eau à marée haute, son bond, échoué à
## marée basse ; « --nuit=0 » : la même scène sans le noir, pour le détail).
## Lancer : tools/godot.sh --xvfb --audio-driver Dummy --resolution 1600x900 -s res://tests/descente/fletris_propres_vues.gd -- --etage=1 --out=DOSSIER [--nuit=0] [--zoom=1.6]
extends SceneTree

var main
var out := "user://fletris_propres"
var zoom := 1.6


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	var night := true
	var etage := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--zoom="):
			zoom = float(a.substr(7))
		elif a.begins_with("--etage="):
			etage = int(a.substr(8))
		elif a == "--nuit=0":
			night = false
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(3)
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.spawn_paused = true
	main.player.set_physics_process(false)
	_clear()
	if main.hud != null:
		main.hud.visible = false
	var em = main.etage_map
	em.go_to(etage)
	await _frames(40)
	main.spawn_paused = true
	_clear()
	var nuit = em.get("nuit")
	if nuit != null and not night:
		nuit.disabled = true
	await _frames(5)
	match etage:
		1:
			await _humus(em, night)
		2:
			await _galeries(em)
		3:
			await _nappe(em)
	quit(0)


func _clear() -> void:
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []


## Un Flétri figé dans un état (et un avancement d'état) donné.
func _put(kind: String, pos: Vector2, st := "", st_t := 0.0, dir := Vector2.ZERO):
	var e = main.spawn_enemy_kind(kind, pos, 1.0)
	e.state = st
	e.state_t = st_t
	if dir != Vector2.ZERO:
		e.attack_dir = dir
	e.set_physics_process(false)
	return e


func _place(center: Vector2) -> void:
	main.player.position = center
	main.player.reset_physics_interpolation()
	await physics_frame
	main.camera.zoom = Vector2(zoom, zoom)
	main.camera.reset_smoothing()


func _shot(name: String) -> void:
	await _frames(20)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("VUE ", name)
	_clear()
	await _frames(3)


func _humus(em, night: bool) -> void:
	var rooms: Array = em.rooms.filter(func(r): return r["kind"] == "chambre")
	var rm: Dictionary = rooms.filter(func(r): return r["id"] == "vent")[0]
	var c: Vector2 = rm["pos"] + Vector2(0, -rm["r"] * 0.2)
	var suffix := "" if night else "_jour"
	# 1. Le noir : des Flétris ordinaires trahis par leurs yeux ; deux Courtilières sous terre, rien ne les montre.
	await _place(c)
	for q: Vector2 in [Vector2(-330, -60), Vector2(300, 90), Vector2(60, -260)]:
		_put("fletri", c + q)
	for q: Vector2 in [Vector2(-280, 150), Vector2(330, -150)]:
		_put("courtiliere", c + q, "sous")
	await _shot("humus_1_noir" + suffix)
	# 2. Au bord de la lanterne : une Courtilière débusquée (sursaut), une autre qui annonce son bond.
	await _place(c)
	_put("courtiliere", c + Vector2(-150, 30), "ebloui", 0.2)
	_put("courtiliere", c + Vector2(190, -90), "windup", 0.25, Vector2(-190, 90).normalized())
	_put("fletri", c + Vector2(-60, -330))
	await _shot("humus_2_lanterne" + suffix)
	# 3. Une autre lumière la débusque loin du héros : sonnée sous l'éclair (lumière longue pour la capture).
	await _place(c)
	var far := c + Vector2(330, 60)
	if night:
		load("res://scripts/etage_nuit.gd").add_light(far, 200.0, 60.0, 0.9)
	_put("courtiliere", far, "ebloui", 1.2)
	_put("courtiliere", c + Vector2(-170, -40), "fuite", 2.0)
	_put("courtiliere", c + Vector2(-120, 230), "sous")
	await _shot("humus_3_eclair" + suffix)
	# 4. Masque éteint : elle marque sous le héros le cercle où elle va jaillir.
	await _place(c)
	if night:
		load("res://scripts/etage_nuit.gd").dim_mask(0.15, 60.0)
	_put("courtiliere", c + Vector2(4, 2), "remonte", 0.3)
	await _shot("humus_4_masque_eteint" + suffix)


func _galeries(em) -> void:
	var murs = root.get_node("Murs")
	# Une porte fermée (on attend qu'il y en ait une, poussée jusqu'au bout).
	var gi := -1
	for i in 60 * 20:
		await physics_frame
		for g in murs.gates.size():
			if murs.k_gate[g] >= 1.0 and murs.closed[g]:
				gi = g
				break
		if gi >= 0:
			break
	if gi < 0:
		print("VUE aucune porte fermée")
		return
	murs.manual = true
	var gate: Dictionary = murs.gates[gi]
	var along: Vector2 = gate["dir"]
	var mid: Vector2 = gate["mid"]
	var hero_at: Vector2 = em.keep_inside(mid + along * 170.0, 16.0)
	# 1. Fondu dans la porte fermée ; un autre ressort déjà du côté du héros.
	await _place(hero_at)
	_put("passe_racine", mid, "fondu", 2.0)
	_put("passe_racine", em.keep_inside(mid + along * 50.0 + gate["across"] * 40.0, 16.0), "sort", 0.15)
	await _shot("galeries_1_fondu")
	# 2. Ressorti du côté du héros : le fouet annoncé, la porte fermée derrière lui.
	await _place(hero_at)
	var from: Vector2 = mid + along * 52.0
	_put("passe_racine", from, "windup", 0.2, (hero_at - from).normalized())
	_put("passe_racine", mid - along * 160.0, "", 0.0)
	await _shot("galeries_2_fouet")
	murs.manual = false


func _nappe(em) -> void:
	var Maree = load("res://scripts/etage_maree.gd")
	var rooms: Array = em.rooms.filter(func(r): return r["kind"] == "chambre" and r["id"] == "vent")
	var rm: Dictionary = rooms[0] if not rooms.is_empty() else em.rooms[1]
	var c: Vector2 = rm["pos"]
	# 1. Marée haute : deux Silures sous l'eau (une nageoire, un sillage), un troisième se cabre.
	Maree.hold(1.0)
	await _frames(200)
	await _place(c)
	for q: Vector2 in [Vector2(-260, 90), Vector2(240, 150)]:
		var e = _put("silure", c + q)
		e.face = Vector2.RIGHT if q.x < 0 else Vector2.LEFT
	_put("silure", c + Vector2(200, -120), "windup", 0.25, Vector2(-200, 120).normalized())
	await _shot("nappe_1_maree_haute")
	# 2. Marée basse : échoués sur la vase, ils se tordent ; on les frappe.
	Maree.hold(0.0)
	await _frames(200)
	await _place(c)
	for q: Vector2 in [Vector2(-180, 60), Vector2(170, -70), Vector2(40, 190)]:
		_put("silure", c + q, "echoue")
	await _shot("nappe_2_maree_basse")
	Maree.release()
