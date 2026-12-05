## Test des trouvailles de la nappe (étage III : curiosites/maree_basse.gd, curiosites/graine_noyee.gd), des crochets de la marée qu'elles lisent (grande marée basse, cuvette et haut-fond des données) et des détails (reflets des gardiens, ombres de poissons) : marée ordinaire inchangée, échec (courant de la cuvette, graine flottante), résolution, état retrouvé.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/curiosites_nappe_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var Maree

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
	etages.forced = 3
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	# Les gardiens dorment pour de bon : aucun ne prend la marée en main pendant l'essai.
	for a in m.etage_map.arenas:
		a.state = "vaincue"
	return m


func _curio(m, id: String):
	for c in m.etage_map.curiosites:
		if is_instance_valid(c) and c.id == id:
			return c
	return null


## Marée posée à la main : au cycle x (basses aux entiers), sans fondu ; « great » : part de grande basse.
func _tide_at(law, x: float, great := -1.0) -> void:
	law.fixed = -1.0
	law._blend = 0.0
	law.beats = x * float(law.cfg.get("temps_montee", 16.0)) * 2.0
	law._last_clock = root.get_node("Music").clock
	if great >= 0.0:
		law._great = great
	law._step(0.0)


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	Maree = load("res://scripts/etage_maree.gd")
	game.reset()
	check(Maree.cycle() == 0.0 and not Maree.great_low() and Maree.under_layer() == null, "sans étage III : pas de marée, pas de grande basse")
	var m = await _new_main()
	var law = Maree.law()
	check(law != null, "étage III monté")
	if law != null:
		_hooks(m, law)
		await _maree_basse(m, law)
		await _graine(m, law)
		_details(m, law)
	# Une partie chargée : les drapeaux d'avant (la nouvelle scène repart de zéro), trouvailles reposées.
	var saved: Dictionary = game.flags.duplicate()
	m.queue_free()
	await _frames(2)
	m = await _new_main()
	for k in saved:
		game.flags[k] = saved[k]
	m.etage_map._build_curiosites(3)
	await _restored(m)
	m.queue_free()
	await _frames(2)
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _hooks(m, law) -> void:
	print("Crochets de la marée")
	check(law.hollows.size() == 1 and law.shoals.size() == 1, "une cuvette et son haut-fond, lus dans les trouvailles")
	var c: Vector2 = law.hollows[0]["pos"]
	var r: float = law.hollows[0]["r"]
	check(m.etage_map.room("spore")["pos"].distance_to(c) + r < m.etage_map.room("spore")["r"], "la cuvette tient dans la chambre du marais")
	check(absf(law.ground(c) - 0.12) < 0.01, "au milieu : le haut-fond (0,12)")
	check(law.ground(c + Vector2(r * 0.62, 0.0)) <= 0.06, "au fond de la cuvette : bas (fond 0,04)")
	# Hors de la cuvette, rien ne change.
	var keep: Array = law.hollows
	var keep_s: Array = law.shoals
	var probes := [c + Vector2(r + 5.0, 0.0), c + Vector2(0.0, -r - 30.0), m.etage_map.room("ronce")["pos"]]
	var before: Array = probes.map(func(p): return law.ground(p))
	law.hollows = []
	law.shoals = []
	var same := true
	for i in probes.size():
		same = same and absf(law.ground(probes[i]) - before[i]) < 0.0001
	law.hollows = keep
	law.shoals = keep_s
	check(same, "hors de la cuvette, le relief est celui d'avant")
	# Une marée sur quatre : la quatrième de chaque série.
	check(not law._is_great(0.0) and not law._is_great(1.0) and not law._is_great(2.0) and law._is_great(3.0) and law._is_great(7.0), "grande marée basse : une sur quatre")
	_tide_at(law, 2.0, 0.0)
	check(absf(law.water_h() - 0.18) < 0.001, "marée basse ordinaire : la basse d'avant (0,18)")
	check(Maree.flooded(c) and Maree.flooded(c + Vector2(r * 0.42, 0.0)), "à marée basse ordinaire, la cuvette et le haut-fond sont sous l'eau")
	_tide_at(law, 2.5, 0.0)
	check(absf(law.water_h() - 0.8) < 0.001, "marée haute : inchangée")
	_tide_at(law, 3.0, 1.0)
	check(Maree.great_low() and absf(law.water_h() - 0.02) < 0.001, "grande marée basse : l'eau descend à 0,02")
	check(not Maree.flooded(c) and not Maree.flooded(c + Vector2(r * 0.42, 0.0)), "à la grande marée basse, la cuvette est à sec")
	# Une vraie forme qui tient la marée la ramène à l'ordinaire, en douceur.
	Maree.hold(0.0)
	law._step(0.5)
	check(law._great < 1.0 and law._great > 0.0, "tenue par un gardien : la grande basse s'efface en douceur")
	Maree.release()
	check(Maree.under_layer() == law._decor, "couche sous l'eau donnée aux trouvailles")


func _maree_basse(m, law) -> void:
	print("La grande marée basse")
	var c = _curio(m, "nappe_maree_basse")
	check(c != null and not c.done and c.pearl == "moule", "posée, perle dans sa moule")
	if c == null:
		return
	var p = m.player
	p.dash_time = 0.0
	check(c._bed.get_parent() == law._decor, "haut-fond et moule dessinés sous l'eau")
	# Marée ordinaire : le courant rejette au bord qui reste dans l'eau de la cuvette.
	_tide_at(law, 2.0, 0.0)
	p.position = c.position + Vector2(c.r * 0.4, 0.0)
	await _frames(int(c.GRACE * 60.0) + 12)
	check(c.thrown == 1 and p.position.distance_to(c.position) > c.r, "marée ordinaire : le courant rejette le héros au bord")
	check(c.pearl == "moule" and not c.done, "et la perle reste au fond")
	# L'esquive échappe au courant.
	p.position = c.position + Vector2(c.r * 0.4, 0.0)
	p.dash_time = 5.0
	await _frames(int(c.GRACE * 60.0) + 6)
	check(c.thrown == 1, "en esquive, le courant ne prend pas")
	p.dash_time = 0.0
	# Grande marée basse : la cuvette se vide, on prend la perle.
	_tide_at(law, 3.0, 1.0)
	p.position = c.position + Vector2(8.0, 0.0)
	await _frames(3)
	check(c.pearl == "portee" and c._cargo != null, "grande marée basse : la perle prise sur le haut-fond")
	# L'eau revient avant qu'on sorte : la perle retombe, le héros est rejeté.
	_tide_at(law, 3.5, 1.0)
	p.position = c.position + Vector2(c.r * 0.45, 0.0)
	await _frames(int(c.GRACE * 60.0) + 12)
	check(c.thrown == 2 and c.pearl == "moule" and not c.done, "l'eau revenue : rejeté, la perle retombe dans sa moule")
	check(not game.flags.get("curio_nappe_maree_basse", false), "rien de résolu")
	# Prise et sortie à temps.
	_tide_at(law, 7.0, 1.0)
	p.position = c.position
	await _frames(3)
	check(c.pearl == "portee", "reprise à la grande marée basse suivante")
	# Mort en la portant (renaissance dans la même image) : la perle retombe dans sa moule.
	m.player_died()
	await _frames(3)
	check(c.pearl == "moule", "mort en portant la perle : elle retombe dans sa moule")
	_tide_at(law, 7.0, 1.0)
	p.position = c.position
	await _frames(3)
	check(c.pearl == "portee", "reprise après la mort")
	var pts: int = game.points
	p.position = c.position + Vector2(c.r + 30.0, 0.0)
	await _frames(3)
	check(c.done and game.flags.get("curio_nappe_maree_basse", false), "sortie de la cuvette avec la perle : trouvée")
	check(game.points == pts + 1, "un point d'arbre")
	check(game.grafts_on_ground.has("greffe_maree_basse") or game.has_graft("greffe_maree_basse"), "la greffe de la grande marée basse tombe")
	check(c._cargo == null and c.pearl == "prise", "la perle n'est plus portée")
	_tide_at(law, 2.0, 0.0)


func _graine(m, law) -> void:
	print("La graine noyée")
	var g = _curio(m, "nappe_graine_noyee")
	check(g != null and not g.done, "posée")
	if g == null:
		return
	check(g.stops.size() == 4 and not "seve" in g.stops and not "racine" in g.stops, "elle s'échoue dans les quatre chambres sans gardien")
	var all_spots := true
	for rid in g.stops:
		all_spots = all_spots and not g.spots.get(rid, []).is_empty()
	check(all_spots, "des places d'échouage dans chacune")
	var dry := true
	var drowned := true
	for rid in g.spots:
		for q in g.spots[rid]:
			_tide_at(law, 2.0, 0.0)
			dry = dry and not Maree.flooded(q)
			_tide_at(law, 2.5, 0.0)
			drowned = drowned and Maree.flooded(q)
			for h in law.hollows:
				dry = dry and q.distance_to(h["pos"]) > h["r"]
	check(dry, "échouée au sec à marée basse (hors de la cuvette)")
	check(drowned, "noyée à marée haute")
	var other := true
	for k in 8:
		other = other and g.stop_of(k) != g.stop_of(k + 1)
	check(other, "chaque marée basse, ailleurs")
	var p = m.player
	p.dash_time = 0.0
	p.position = m.etage_map.landing()
	# À marée haute, elle flotte sur le trajet ; le trajet reste dans les salles et couloirs.
	_tide_at(law, 4.5, 0.0)
	g._follow(false)
	check(not g.stranded, "à marée haute, elle flotte")
	var inside := true
	for i in 41:
		var q: Vector2 = g._along(i / 40.0)
		inside = inside and m.etage_map.holds(q) and m.etage_map._inside(q, 0.0)
	check(inside, "son trajet reste dans les salles et couloirs")
	check(g._along(0.0).distance_to(g.spot_of(4)) < 1.0 and g._along(1.0).distance_to(g.spot_of(5)) < 1.0, "d'une place d'échouage à la suivante")
	# Flottante, on ne l'attrape pas.
	p.position = g.position
	await _frames(2)
	p.position = g.position
	await _frames(1)
	check(not g.done, "flottante, elle glisse entre les doigts")
	# Échouée, si.
	p.position = m.etage_map.landing()
	_tide_at(law, 5.0, 0.0)
	await _frames(1)
	check(g.stranded and g.position.distance_to(g.spot_of(5)) < 1.0, "à marée basse, échouée à sa place")
	p.position = g.position
	await _frames(2)
	check(g.done and game.flags.get("curio_nappe_graine_noyee", false), "attrapée échouée : trouvée")
	check(game.grafts_on_ground.has("greffe_graine_noyee") or game.has_graft("greffe_graine_noyee"), "la greffe de la graine noyée tombe")
	check(not g.visible, "la graine n'est plus là")


func _details(m, law) -> void:
	print("Détails")
	var over = null
	for ch in law.get_children():
		if ch is Node2D and ch.get("under") == false:
			over = ch
	var refl = null
	if over != null:
		for ch in over.get_children():
			if ch.get_script() == load("res://scripts/etage_nappe_reflets.gd"):
				refl = ch
	check(refl != null and refl.spots.size() == 6, "un reflet de gardien par chambre")
	if refl != null:
		var ok := true
		for s in refl.spots:
			var rm: Dictionary = m.etage_map.room(s["room"])
			ok = ok and s["pos"].distance_to(rm["pos"]) < rm["r"] and refl._clearance(s["pos"], rm) > refl.MIN_CLEAR
		check(ok, "chaque reflet dans l'eau libre de sa chambre")
	check(law._decor._shadows.size() == law._decor.SHADOWS, "ombres de poissons sous la surface")


func _restored(m) -> void:
	print("Chargement")
	var c = _curio(m, "nappe_maree_basse")
	var g = _curio(m, "nappe_graine_noyee")
	var pts: int = game.points
	await _frames(2)
	check(c != null and c.done and c.pearl == "prise", "grande marée basse : retrouvée, moule fermée")
	check(g != null and g.done and not g.visible, "graine noyée : retrouvée prise")
	check(game.points == pts, "pas de récompense en double")
