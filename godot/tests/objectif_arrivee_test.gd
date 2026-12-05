## Objectif à l'arrivée (30/11) : la graine-boussole et l'appel du gardien.
##   - les sept pierres du sanctuaire de la Graine portent chacune un gardien : une par région, la pierre
##     qui reste à la Flétrissure ; chaque région a la pierre la plus proche de son axe ;
##   - au départ, seul le gardien de la Ronce est « courant » ; vaincu, sa pierre fleurit et le suivant
##     s'allume ; toutes les régions libérées, c'est la Flétrissure ; sa vraie forme vaincue aussi, la
##     pierre passe à « racines » ;
##   - l'appel de la Mère-Ronce s'entend dès la graine, monte en approchant, étouffé tant que ses Cœurs
##     ne sont pas purifiés, et se tait une fois vaincue ;
##   - six stèles au bord de l'îlot, une par région, de son côté : devant l'une, l'aperçu de son morceau
##     (boucle de batterie du clip « approche ») l'emporte sur l'appel ; boss_track passe d'un boss à
##     l'autre par un fondu court ;
##   - beat_pulse.update_call suit la grille du clip « approche » (grosse caisse de la boucle notée) et
##     ne vaut que pour l'image où il est posé.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/objectif_arrivee_test.gd
## Ne lit ni n'écrit la sauvegarde.
extends SceneTree

const BeatPulse = preload("res://scripts/beat_pulse.gd")
const BossTrack = preload("res://scripts/boss_track.gd")
const Regions = preload("res://scripts/regions.gd")
const Gardiens = preload("res://scripts/world_art/gardiens_pierres.gd")
const Lieux = preload("res://scripts/world_art/lieux.gd")
const Stele = preload("res://scripts/guardian_stele.gd")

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
	_stones()
	_states()
	_call()
	_steles()
	await _preview()
	await _pulse()
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _stones() -> void:
	var kinds := Gardiens.stone_kinds()
	check(kinds.size() == Lieux.STONES, "une pierre par gardien (%d)" % kinds.size())
	for reg in Regions.ids():
		check(kinds.count(reg) == 1, "%s : une pierre" % reg)
	check(kinds.count(Gardiens.FLETRISSURE) == Lieux.STONES - Regions.ids().size(), "la pierre qui reste : la Flétrissure")
	for i in kinds.size():
		if kinds[i] == Gardiens.FLETRISSURE:
			continue
		var d := absf(angle_difference(Gardiens.stone_angle(i), Regions.angle_of(kinds[i])))
		check(d < PI / Lieux.STONES + 0.05, "%s : sa pierre regarde sa région (écart %.0f°)" % [kinds[i], rad_to_deg(d)])
	var seed_site = null
	for s in main.sanctuaries:
		if s.id == "graine":
			seed_site = s
	check(seed_site != null and seed_site.guardian_kinds == kinds, "le sanctuaire de la Graine porte les gardiens")


func _states() -> void:
	var saved: Dictionary = game().flags.duplicate()
	var first: String = Regions.ids()[0]
	check(Gardiens.state(first) == "courant", "au départ : %s brille" % first)
	var lit := 0
	for k in Gardiens.stone_kinds():
		if Gardiens.state(k) == "courant":
			lit += 1
	check(lit == 1, "au départ : une seule pierre brille (%d)" % lit)
	check(Gardiens.state(Gardiens.FLETRISSURE) == "dormant", "la Flétrissure dort")
	game().flags[Regions.boss_flag(first)] = true
	Gardiens.forget()
	check(Gardiens.state(first) == "vaincu", "%s vaincu : sa pierre fleurit" % first)
	var next := Gardiens.current_region()
	check(next != "" and next != first and Gardiens.state(next) == "courant", "puis la suivante s'allume (%s)" % next)
	for reg in Regions.ids():
		game().flags[Regions.boss_flag(reg)] = true
	Gardiens.forget()
	check(Gardiens.state(Gardiens.FLETRISSURE) == "courant", "toutes libérées : la Flétrissure brille")
	game().flags["finale_vaincue"] = true
	check(Gardiens.state(Gardiens.FLETRISSURE) == "vaincu", "la Flétrissure vaincue")
	# Sa vraie forme vaincue aussi, sous terre : radicelles sur la pierre (descente_traces.gd).
	var Traces = load("res://scripts/world_art/descente_traces.gd")
	game().flags[Traces.true_form_flag(first)] = true
	check(Gardiens.state(first) == "racines" and Gardiens.defeated("racines"), "%s : vraie forme vaincue, la pierre se couvre de radicelles" % first)
	game().flags = saved
	Gardiens.forget()


func _call() -> void:
	var g = main.arenas.get("ronce")
	check(g != null, "l'arène de la Mère-Ronce est posée")
	if g == null:
		return
	var p = main.player
	var keep: Vector2 = p.position
	p.position = Vector2.ZERO
	var at_seed: float = g.call_level()
	check(at_seed > 0.03, "l'appel s'entend dès la graine (%.2f)" % at_seed)
	var wall: Vector2 = g.center + (Vector2.ZERO - g.center).normalized() * (g.max_radius + 60.0)
	p.position = wall
	var near: float = g.call_level()
	check(near > at_seed, "il monte en approchant (%.2f)" % near)
	var cfg: Dictionary = {"portee": 2600.0, "proche": 0.6, "ferme": 0.45}
	check(g.call_at(60.0, false, cfg) < g.call_at(60.0, true, cfg), "étouffé tant que ses Cœurs ne sont pas purifiés")
	check(g.call_at(5000.0, true, cfg) == 0.0, "rien au-delà de sa portée")
	game().flags[g.flag] = true
	check(g.call_level() == 0.0, "vaincue : elle se tait")
	game().flags.erase(g.flag)
	var other = main.arenas.get("spore")
	if other != null:
		p.position = Vector2.ZERO
		check(other.call_level() == 0.0, "un boss sans « appel » ne s'entend pas de loin")
	p.position = keep


func _steles() -> void:
	check(main.steles.size() == Regions.ids().size(), "une stèle par région (%d)" % main.steles.size())
	var p = main.player
	var keep: Vector2 = p.position
	var ronce = main.arenas.get("ronce")
	for st in main.steles:
		var reg: String = st.region
		var d: float = st.position.length()
		check(absf(d - Stele.RING) < 60.0, "%s : sa stèle au bord de l'îlot (%.0f px)" % [reg, d])
		var da := absf(angle_difference(st.position.angle(), Regions.angle_of(reg)))
		check(da < PI / 6.0, "%s : sa stèle de son côté (écart %.0f°)" % [reg, rad_to_deg(da)])
		check(Stele.ARTS.has(reg) and ResourceLoader.exists(Stele.ARTS[reg][0]), "%s : le portrait de son gardien" % reg)
		p.position = Vector2.ZERO
		check(st.preview_level() == 0.0, "%s : rien depuis la graine" % reg)
		p.position = st.position + Vector2(0, 30)
		var lv: float = st.preview_level()
		if st.has_preview():
			var cl: float = ronce.call_level() if ronce != null else 0.0
			check(lv > 0.5 and lv > cl, "%s : devant sa stèle, son morceau (%.2f, appel %.2f)" % [reg, lv, cl])
		else:
			check(lv == 0.0, "%s : sans aperçu, rien" % reg)
	p.position = keep


## Aperçu dans boss_track : boucle de batterie, puis passage à l'appel d'un autre boss.
func _preview() -> void:
	var bt = BossTrack.new()
	root.add_child(bt)
	var spore = main.arenas.get("spore")
	var ronce = main.arenas.get("ronce")
	if spore == null or ronce == null:
		check(false, "arènes posées")
		return
	bt.approach(spore, 0.8, true)
	check(bt.state == "approche" and bt.preview and bt.boss_id == "spore", "aperçu de l'Amanite-Mère lancé")
	check(not bt.approaching("spore") and bt.enter() == -1, "un aperçu n'est pas une approche d'arène")
	var data := BossTrack.track_data("spore")
	var loop_from := float(data["clips"]["approche"].get("boucle_depuis", 0))
	await _steps(2)
	var bars: float = bt.approach_bars()
	check(bars < 0.0 or bars >= loop_from - 0.1, "l'aperçu part de la batterie (mesure %.2f)" % bars)
	bt.approach(ronce, 0.4)
	check(bt.boss_id == "spore" and bt.approach_target == 0.0, "un autre boss : celui-ci s'efface d'abord")
	for i in 60:
		bt.approach(ronce, 0.4)
		await process_frame
		if bt.boss_id == "ronce":
			break
	check(bt.boss_id == "ronce" and not bt.preview and bt.state == "approche", "puis l'appel de la Mère-Ronce reprend")
	bt.stop()
	bt.queue_free()


func _pulse() -> void:
	var data := BossTrack.track_data("ronce")
	check(not data.is_empty() and data["clips"].has("approche"), "le morceau de la Ronce a son clip « approche »")
	if data.is_empty():
		return
	var bar: float = BossTrack.bar_time(data)
	# Premier temps de la boucle de batterie (mesure 9 du clip) : un coup de grosse caisse.
	BeatPulse.update_call(data, "approche", 8.0, 0.3, "ronce")
	check(BeatPulse.calling() and BeatPulse.active(), "l'appel pose le rythme")
	check(BeatPulse.kick_env() > 0.95 and BeatPulse.beat_env() > 0.95, "grosse caisse et temps au début de la boucle")
	BeatPulse.update_call(data, "approche", 8.0 + 0.5 / 4.0 * 1.0, 0.3, "ronce")
	check(BeatPulse.beat_env() < 0.35, "entre deux temps, la pulsation retombe (%.2f)" % BeatPulse.beat_env())
	# Après la fin du clip, il boucle sur sa batterie : même coup une boucle plus tard.
	BeatPulse.update_call(data, "approche", 16.0, 0.3, "ronce")
	check(BeatPulse.kick_env() > 0.95, "la boucle recommence sur la grosse caisse")
	check(BeatPulse.strength() > 0.0 and BeatPulse.strength() <= 1.0, "pulsations dosées (%.2f)" % BeatPulse.strength())
	check(absf(BeatPulse.beat_len * BeatPulse.bar_beats - bar) < 0.001, "la grille est celle du morceau")
	await _steps(3)
	check(not BeatPulse.calling() and not BeatPulse.active(), "l'appel parti, plus rien ne pulse")
