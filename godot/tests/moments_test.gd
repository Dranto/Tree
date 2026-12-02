## Test des moments forts (jalon Éclat, tâche A, scripts/moments.gd) : impact frames « encre » et
## « region », priorités (un moment plus fort remplace un plus faible, jamais l'inverse), options à 0
## (contour sans éclair, caméra immobile, vitesse normale), plafond de 3 éclairs par seconde sur un
## combat de boss simulé, ralenti réservé aux Cœurs et aux boss, et vitesse du jeu toujours revenue à 1.
## Boss : concentration (aucun éclair), puis impact frame qui éclate et retombe en fondu. Critiques
## lourds : plus d'impact frame, un trait d'encre (fx.gd › ink_mark).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/moments_test.gd
extends SceneTree

const Content = preload("res://scripts/content.gd")

var failures := 0
var main
var settings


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
		await process_frame


## Attend « sec » secondes du temps réel des moments (leur horloge : delta ramené à l'échelle du jeu,
## plafonné à 0,1 s par image). Pas l'horloge murale : sur une machine chargée, une image longue
## faisait dépasser l'attente alors que les moments n'avaient pas encore avancé.
## Garde-fou : au plus 20 images par seconde attendue, plus 120.
func _wait_real(sec: float) -> void:
	var end: float = main.moments._clock + sec
	var guard := int(sec * 20.0) + 120
	while main.moments._clock < end and guard > 0:
		guard -= 1
		await process_frame


## Termine tout moment en cours (impact frame, ralenti, caméra, arrêt sur image).
func _settle(m) -> void:
	m._end_frame()
	m._slow = {}
	m._zoom = {}
	m._focus = {}
	m._kick = Vector2.ZERO
	m._flashes = []
	m._gather = {}
	main.fx._hitstop_left = 0.0
	main.fx._hitstop_cd = 0.0
	main.fx._apply_time()


func _run() -> void:
	settings = root.get_node("Settings")
	var saved := [settings.reduce_effects, settings.hitstop_scale, settings.flash_scale, settings.shake_scale]
	settings.reduce_effects = false
	settings.hitstop_scale = 1.0
	settings.flash_scale = 1.0
	settings.shake_scale = 1.0

	print("Données")
	var feel := Content.feel()
	for section in ["impact_frame", "camera", "slowmo"]:
		check(feel.get(section) is Dictionary, "feel.json › %s présent" % section)
	check(int(feel["impact_frame"].get("max_per_second", 9)) <= 3, "au plus 3 éclairs par seconde (WCAG 2.3.1)")
	for key in ["boss_phase", "boss_kill", "heart"]:
		# Boss : animation de 1 à 5 s (concentration, explosion, fondu) ; Cœur : bref.
		var cap := 2.0 if key == "heart" else 5.0
		check(float(feel["slowmo"].get(key, 0)) > 0.0 and float(feel["slowmo"].get(key, 0)) <= cap, "ralenti « %s » borné (%.1f s)" % [key, float(feel["slowmo"].get(key, 0))])
	for key in ["crit", "elite", "siege", "wave"]:
		check(not feel["slowmo"].has(key) and not feel["slowmo"].has(key + "_kill"), "pas de ralenti pour « %s »" % key)

	main = load("res://scenes/main.tscn").instantiate()
	main.autotest = true
	main.autotest_shots = []
	main.autotest_done = true
	root.add_child(main)
	await _frames(2)
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.player.set_physics_process(false)
	main.player.invuln = 1.0e9
	var at := Vector2(-1500, 600)
	main.player.position = at
	var m = main.moments
	m.framing_instant = true   # cadrage posé tout de suite : le zoom de repos ne glisse pas pendant les mesures
	var p = main.player
	check(m != null, "main.moments existe")
	await _frames(2)
	_settle(m)

	print("Impact frame « encre »")
	var e = main.spawn_enemy_at(at + Vector2(60, 0), 0)
	await _frames(1)
	var z0: int = p.z_index
	var n0: int = m.impact_frames
	check(m.impact_frame(0.5, [e], "encre"), "lancée")
	check(m.impact_frames == n0 + 1 and m.last_seq == ["A", "A"], "deux images papier/encre (%s)" % [m.last_seq])
	check(p.z_index == 4001 and p.material == m._mat, "le héros passe devant le fond, en silhouette")
	check(e.z_index == 4001 and e.material == m._mat, "la cible aussi")
	var ink := Color(str(feel["impact_frame"]["encre"]))
	var paper := Color(str(feel["impact_frame"]["papier"]))
	check(m.shown_back.is_equal_approx(Color(paper, 1.0)) and m.shown_sil.is_equal_approx(ink), "fond papier clair, silhouettes à l'encre")
	check(not m.impact_frame(0.3, [e], "encre"), "un moment plus faible n'interrompt pas celui en cours")
	await _frames(1)
	check(m.in_impact_frame(), "encore là après quelques images : chaque image dure frame_time")
	await _wait_real(float(feel["impact_frame"]["frame_time"]) * 2.0 + 0.1)
	check(not m.in_impact_frame(), "finie après ses deux images")
	check(p.z_index == z0 and p.material == null and e.material == null, "héros et cible rendus tels quels")
	_settle(m)
	m.impact_frame(0.9, [e], "encre")
	check(m.last_seq == ["A", "B", "A"], "coup très fort : alternance avec la variante inverse (%s)" % [m.last_seq])
	var g1 := 600
	while int(m._frame.get("i", 0)) < 1 and g1 > 0:
		g1 -= 1
		await _frames(1)
	check(m.shown_back.is_equal_approx(Color(ink, 1.0)) and m.shown_sil.is_equal_approx(paper), "variante inverse : fond encre, silhouettes papier")
	_settle(m)

	print("Impact frame « region »")
	var cols: Array = m.colors("region", "A", "ronce")
	check(cols[1].is_equal_approx(Color(str(feel["impact_frame"]["region_colors"]["ronce"]))), "Ronce : silhouettes rouge sang")
	check(absf(fposmod(cols[0].h - cols[1].h, 1.0) - 0.5) < 0.02, "fond dans la couleur complémentaire")
	for id in ["spore", "vent", "seve", "aube", "racine", "finale"]:
		var c: Array = m.colors("region", "A", id)
		check(not c[0].is_equal_approx(c[1]) and c[1] != Color.MAGENTA, "%s : couleurs propres (%s sur %s)" % [id, c[1].to_html(false), c[0].to_html(false)])
	m.impact_frame(0.5, [e], "encre")
	check(m.impact_frame(0.9, [e], "region", "spore") and m.last_style == "region", "un moment plus fort remplace le plus faible")
	_settle(m)

	print("Options à 0")
	settings.flash_scale = 0.0
	var o0: int = m.outline_frames
	m.impact_frame(1.0, [e], "region", "ronce")
	check(m.outline_frames == o0 + 1 and p.material == null and m.shown_back.a == 0.0, "éclairs à 0 : contour lumineux, sans fond ni inversion")
	_settle(m)
	settings.flash_scale = 1.0
	settings.reduce_effects = true
	m.impact_frame(1.0, [e], "encre")
	check(p.material == null, "« Réduire les effets » : contour seulement")
	settings.reduce_effects = false
	_settle(m)
	settings.shake_scale = 0.0
	m.camera_kick(Vector2.RIGHT, 1.0)
	m.zoom_pulse(1.0, 0.5)
	m.focus(at + Vector2(500, 0), 0.5)
	await _frames(2)
	# Zoom de repos : le cadrage selon la situation (moments.gd › _step_framing), sans à-coup ni zoom bref.
	var rest: Vector2 = Vector2.ONE * m.zoom_base * m.frame_zoom
	check(main.camera.offset == Vector2.ZERO and main.camera.zoom == rest, "secousse à 0 : caméra immobile")
	settings.shake_scale = 1.0
	settings.hitstop_scale = 0.0
	check(not m.slowmo(1.0, 0.3) and Engine.time_scale == 1.0, "arrêts à 0 : pas de ralenti")
	settings.hitstop_scale = 1.0
	_settle(m)

	print("Caméra")
	m.camera_kick(Vector2.RIGHT, 1.0)
	m.zoom_pulse(1.0, 0.4)
	await _wait_real(0.06)
	check(main.camera.offset.x > 1.0, "à-coup dans le sens du coup (%.1f px)" % main.camera.offset.x)
	var base: float = m.zoom_base * m.frame_zoom
	check(main.camera.zoom.x > base and main.camera.zoom.x <= base + float(feel["camera"]["zoom_max"]) + 0.001, "zoom bref, vers l'avant seulement (%.3f)" % main.camera.zoom.x)
	await _wait_real(0.5)
	await _frames(2)
	check(main.camera.zoom == Vector2.ONE * m.zoom_base * m.frame_zoom and main.camera.offset.length() < 0.5, "retour au cadrage normal")
	_settle(m)

	print("Ralenti")
	var s0: int = m.slowmos
	var el = main.spawn_enemy_at(at + Vector2(-60, 0), 0)
	main.make_elite(el)
	await _frames(1)
	main.elite_killed.emit(el)
	check(m.in_impact_frame() and m.last_seq.size() == 3 and m.last_style == "encre", "mort d'élite : impact frame « encre » forte")
	check(m.slowmos == s0 and not m.in_slowmo(), "mort d'élite : pas de ralenti")
	_settle(m)
	var inks0: int = main.fx.inks.size()
	main.fx.impact(at + Vector2(60, 0), 50.0, true, 14.0, "", true)
	check(not m.in_impact_frame() and not m.in_slowmo(), "critique lourd : ni impact frame ni ralenti")
	check(main.fx.inks.size() == inks0 + 1, "critique lourd : un trait d'encre sur la cible")
	_settle(m)
	var f0: int = m._flashes.size()
	main.fx.boss_phase(at, 60.0)
	check(m.in_gather() and m.in_slowmo() and not m.in_impact_frame(), "phase de boss : concentration d'abord, avec ralenti")
	check(m._flashes.size() == f0, "la concentration ne compte aucun éclair")
	await _wait_real(0.3)
	check(Engine.time_scale < 0.9, "le jeu ralentit (%.2f)" % Engine.time_scale)
	check(not m.slowmo(0.5, 0.9), "un ralenti plus léger n'en remplace pas un plus profond")
	var bi: Dictionary = feel["boss_impact"]
	await _wait_real(float(bi["boss_phase_gather"]) - 0.3 + 0.05)
	check(not m.in_gather() and m.in_impact_frame() and m.last_style == "region", "puis l'impact frame « region » éclate")
	check(m.last_seq.size() == int(bi["boss_phase_frames"]), "tenue %d images (%s)" % [int(bi["boss_phase_frames"]), m.last_seq])
	var held := float(bi["boss_phase_frames"]) * float(bi["boss_phase_per"])
	await _wait_real(held + float(bi["boss_phase_release"]) * 0.4)
	check(m.in_impact_frame() and m.shown_back.a > 0.05 and m.shown_back.a < 0.95, "fondu progressif après l'explosion (fond à %.2f)" % m.shown_back.a)
	await _wait_real(float(bi["boss_phase_release"]) * 0.6 + 0.1)
	check(not m.in_impact_frame() and p.material == null, "fondu fini : héros rendu tel quel")
	await _wait_real(maxf(0.0, float(feel["slowmo"]["boss_phase"]) - float(bi["boss_phase_gather"]) - held - float(bi["boss_phase_release"])) + 0.2)
	check(not m.in_slowmo() and is_equal_approx(Engine.time_scale, 1.0), "vitesse revenue à 1 après le ralenti")
	_settle(m)
	var h = main.heart
	h.main = main
	var hs0: int = m.slowmos
	# Matériau des lieux cuits (refonte du monde, vague 1 C) : rendu tel quel après la silhouette.
	var h_mat = h.body.material
	h.purify()
	check(m.slowmos == hs0 + 1 and m.last_style == "region" and m.in_impact_frame(), "Cœur purifié : impact frame « region » et ralenti")
	check(h.body.material == m._mat, "le Cœur passe en silhouette")
	_settle(m)
	await _frames(1)
	check(h.body.material == h_mat, "le Cœur rendu tel quel")

	print("Critiques lourds : jamais d'impact frame")
	var hits := 0
	for k in 40:
		_settle(m)
		m.crit_chance = 0.05
		var before: int = m.impact_frames + m.outline_frames
		main.fx.impact(at + Vector2(60, 0), 50.0, true, 14.0, "", true)
		hits += m.impact_frames + m.outline_frames - before
	check(hits == 0, "40 critiques lourds, aucune impact frame (%d)" % hits)
	m.crit_chance = 0.0
	_settle(m)

	print("Sans éclairs : pas de concentration, contour tout de suite")
	settings.flash_scale = 0.0
	main.fx.boss_phase(at, 60.0)
	check(not m.in_gather() and m.in_impact_frame() and m._frame["outline"], "phase de boss : contour, sans attendre")
	settings.flash_scale = 1.0
	_settle(m)

	print("Drop d'un boss : concentration en encre jusqu'au premier temps, puis explosion")
	var dummy := Node2D.new()
	main.add_child(dummy)
	dummy.global_position = at + Vector2(120, 0)
	check(m.boss_drop_gather(dummy, 0.8) and m.in_gather() and not m.in_impact_frame(), "la concentration commence avant la reprise")
	await _wait_real(0.4)
	check(m.in_gather(), "elle attend le premier temps")
	m.boss_drop(dummy)
	check(not m.in_gather() and m.in_impact_frame() and m.last_style == "encre", "le premier temps la fait éclater, en encre")
	var g0: int = m.gathers
	m.boss_drop(dummy)
	check(m.gathers == g0, "pas de second éclat au même temps")
	_settle(m)
	m.boss_drop_gather(dummy, 0.3)
	await _wait_real(0.3 + float(feel["boss_impact"]["manual_margin"]) + 0.1)
	check(not m.in_gather(), "sans premier temps (son coupé, retard), elle éclate d'elle-même")
	_settle(m)
	dummy.queue_free()

	print("Combat de boss simulé : au plus 3 éclairs par seconde")
	var stamps: Array = []
	var end: float = m._clock + 2.6
	var i := 0
	var guard := 600
	while m._clock < end and guard > 0:
		guard -= 1
		i += 1
		var before: int = m._flashes.size()
		match i % 4:
			0:
				main.fx.impact(at + Vector2(60, 0), 50.0, true, 14.0, "", true)
			1:
				main.elite_killed.emit(el)
			2:
				main.fx.boss_phase(at, 60.0)
			3:
				main.fx.boss_kill(at, 60.0)
		if m._flashes.size() > before:
			for k in m._flashes.size() - before:
				stamps.append(m._clock)
		await process_frame
	var worst := 0
	for a in stamps:
		var n := 0
		for b in stamps:
			if b >= a and b - a < 1.0:
				n += 1
		worst = maxi(worst, n)
	check(stamps.size() >= 3, "des éclairs ont bien eu lieu (%d)" % stamps.size())
	check(worst <= 3, "jamais plus de 3 éclairs par seconde (au plus %d)" % worst)
	# Concentration, explosion et fondu de la dernière mort de boss : au plus quelques secondes.
	var g2 := 0
	while (m.in_gather() or m.in_impact_frame() or m.in_slowmo()) and g2 < 600:
		g2 += 1
		await _wait_real(0.05)
	await _frames(3)
	check(not m.in_slowmo() and is_equal_approx(Engine.time_scale, 1.0), "après le combat, la vitesse est revenue à 1 (%.2f)" % Engine.time_scale)
	check(p.z_index == z0 and p.material == null, "le héros est rendu tel quel")

	print("Zoom de la caméra (option, jalon Vitrine V2)")
	_settle(m)
	var zoom_saved: String = settings.camera_zoom
	for id in settings.CAMERA_ZOOMS:
		settings.set_camera_zoom(id)
		await _frames(2)
		var want: float = settings.CAMERA_ZOOM_SCALE[id]
		check(is_equal_approx(main.camera.zoom.x, want), "cran « %s » : zoom %.2f (%.2f attendu)" % [id, main.camera.zoom.x, want])
	check(settings.CAMERA_ZOOM_SCALE["large"] < 1.0 and settings.CAMERA_ZOOM_SCALE["proche"] > 1.0, "trois crans : large, normal, rapproché")
	settings.set_camera_zoom("proche")
	m.zoom_pulse(1.0, 0.4)
	await _wait_real(0.08)
	check(main.camera.zoom.x > settings.CAMERA_ZOOM_SCALE["proche"], "le zoom bref part du cran choisi (%.3f)" % main.camera.zoom.x)
	_settle(m)
	settings.set_camera_zoom("inconnu")
	check(settings.camera_zoom == "normal", "cran inconnu : normal")
	await _frames(2)
	check(main.camera.zoom == Vector2.ONE, "cran normal : zoom 1")
	settings.set_camera_zoom(zoom_saved)
	await _frames(2)

	print("Pause")
	m.slowmo(1.0, 0.3)
	await _wait_real(0.2)
	paused = true
	await _frames(2)
	check(is_equal_approx(Engine.time_scale, 1.0), "menu ouvert : le jeu n'est pas ralenti derrière")
	paused = false
	_settle(m)

	main.queue_free()
	await _frames(2)
	check(is_equal_approx(Engine.time_scale, 1.0), "scène fermée : vitesse 1")
	settings.reduce_effects = saved[0]
	settings.hitstop_scale = saved[1]
	settings.flash_scale = saved[2]
	settings.shake_scale = saved[3]
	print("moments_test : %s" % ("OK" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
