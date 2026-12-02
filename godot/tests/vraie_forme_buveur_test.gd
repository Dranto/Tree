## Test du Buveur de nappe (vraie forme de l'étage III, jalon 15 V3, boss_buveur.gd) : il s'éveille dans sa
## chambre, prend la main sur la marée (il boit : elle baisse ; il recrache : elle monte), passe ses cinq
## phases avec les attaques de chacune (liane dès la 2, failles en phase 5, marée à zéro), et vaincu pose
## etage3_buveur et rend la marée à la musique. Sert aussi au Socle (vraie_forme_socle_test.gd).
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/vraie_forme_buveur_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0
var game
var etages
var m
## Classe Maree (chargée à l'exécution : les autoloads ne sont pas connus à la compilation du test).
var Mar
## Gardien essayé et attaques attendues par phase (au moins une de chaque liste).
var id := "buveur"
var expect := {1: ["racines", "crachat", "pluie", "boire"], 2: ["liane"], 3: ["crachat"], 4: ["boire", "crachat"], 5: ["craque"]}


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


## Le héros ne tombe pas (sa mort rendormirait le gardien) et ne frappe pas de lui-même.
func _keep_alive() -> void:
	m.player.hp = maxf(m.player.hp, 1.0e5)


func _run() -> void:
	game = root.get_node("Game")
	etages = root.get_node("Etages")
	Mar = load("res://scripts/etage_maree.gd")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.spawn_paused = true
	game.flags[etages.WELL_OPEN] = true
	m.etage_map.go_to(3)
	await _frames(3)
	var a = m.etage_map.arena_of(id)
	check(a != null and a.state == "ouverte", "%s : arène dans sa chambre de l'étage III" % id)
	if a == null:
		_end()
		return
	m.player.position = a.center + Vector2(0.0, a.radius * 0.45)
	await _frames(5)
	check(a.in_combat() and is_instance_valid(a.boss), "entrer dans la chambre l'éveille")
	var b = a.boss
	await _until(func(): return b.intro <= 0.0, 900)
	await _specific_start(b)
	print("Cinq phases")
	var seen := {}
	for ph in range(1, 6):
		if ph > 1:
			b.hp = b.max_hp * (float(b.phase_limits[ph - 2]) - 0.01)
		var got := {}
		for i in 60 * 22:
			_keep_alive()
			if not is_instance_valid(b) or b.dead:
				break
			var hi: float = float(b.phase_limits[ph - 2]) if ph > 1 else 1.0
			var lo: float = float(b.phase_limits[ph - 1]) if ph < 5 else 0.0
			b.hp = clampf(b.hp, b.max_hp * (lo + 0.02), b.max_hp * (hi - 0.01))
			if b.attack != "":
				got[b.attack] = true
			await _specific_step(b, ph)
			await physics_frame
			var all := true
			for k in expect[ph]:
				all = all and got.has(k)
			if b.phase == ph and all and i > 60 * 6:
				break
		seen[ph] = got
		check(b.phase == ph, "phase %d atteinte" % ph)
		var missing: Array = []
		for k in expect[ph]:
			if not got.has(k):
				missing.append(k)
		check(missing.is_empty(), "phase %d : %s (vu : %s)" % [ph, ", ".join(expect[ph]), ", ".join(got.keys())])
	await _specific_end(b)
	print("Victoire")
	b.hp = 1.0
	for i in 600:
		_keep_alive()
		if not is_instance_valid(b) or b.dead:
			break
		if not b.music_waiting():
			b.take_damage(10.0, false)
		await physics_frame
	await _frames(240)
	check(a.state == "vaincue" and bool(game.flags.get("etage3_%s" % id, false)), "vaincu : drapeau etage3_%s" % id)
	check(Mar.law() != null and Mar.law().fixed < 0.0, "la marée revient à la musique")
	_end()


func _end() -> void:
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _until(cond: Callable, limit := 900) -> bool:
	for i in limit:
		_keep_alive()
		if cond.call():
			return true
		await physics_frame
	return cond.call()


# --- Propre au Buveur ---

var _low := 1.0
var _high := 0.0


func _specific_start(b) -> void:
	await _frames(10)
	check(Mar.law() != null and Mar.law().fixed >= 0.0, "il prend la main sur la marée")


func _specific_step(b, ph: int) -> void:
	if ph < 5:
		_low = minf(_low, Mar.level())
		_high = maxf(_high, Mar.level())


func _specific_end(b) -> void:
	check(b.drinks > 0 and _low < 0.25, "il boit : la marée baisse (%.2f)" % _low)
	check(b.spits > 0 and _high > 0.85, "il recrache : la marée monte (%.2f)" % _high)
	check(Mar.level() < 0.15, "phase 5 : il a tout bu (%.2f)" % Mar.level())
	# Ses coups d'eau ne touchent que dans l'eau : un îlot est un abri.
	var isl: Array = Mar.islands()
	var dry := false
	for s in isl:
		if s["kind"] == "ilot":
			dry = not b.wet(s["pos"])
			break
	check(dry, "le cœur d'un îlot est à sec (abri)")
