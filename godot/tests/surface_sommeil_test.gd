## Test du sommeil de la surface sous terre (scripts/surface_sommeil.gd) et des redessins une fois par image (scripts/redessin.gd) : à l'étage I, sol, bord du monde, autels, Cœurs et sanctuaires ne tournent plus et sont retirés du rendu sans toucher à leur propriété visible ; la flore, la Larve et les ennemis restent éveillés ; de retour à la surface, tout reprend comme avant ; un redessin demandé à chaque pas de jeu ne dessine qu'une fois par image.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/surface_sommeil_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

var failures := 0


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


func _run() -> void:
	var etages = root.get_node("Etages")
	etages.forced = 1
	# Une partie reprise sous terre : les lieux de la surface relisent leurs drapeaux avant de dormir.
	var game = root.get_node("Game")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	# (posé après _ready, qui remet la partie à zéro, et avant le premier pas : comme un chargement)
	game.flags["ronce_coeur_purifie"] = true
	m.autosave_enabled = false
	await _frames(3)
	m.spawn_paused = true
	var ss = m.surface_sommeil
	check(ss != null, "main a son sommeil de la surface")
	check(m.in_etage(), "la partie commence à l'étage I")
	await _frames(2)
	check(ss.asleep, "sous terre, la surface dort")
	var heart = null
	var sanct = null
	for n in m.get_children():
		var s = n.get_script()
		if s != null and s.resource_path.ends_with("/heart.gd") and heart == null:
			heart = n
		if s != null and s.resource_path.ends_with("/sanctuary.gd") and sanct == null:
			sanct = n
	for pair in [["le sol", m.ground], ["le bord du monde", m.world_edge], ["un autel", m.altars[0] if not m.altars.is_empty() else null], ["un Cœur", heart], ["un sanctuaire", sanct]]:
		var n = pair[1]
		check(n != null and n.process_mode == Node.PROCESS_MODE_DISABLED, "%s : ne tourne plus" % pair[0])
		if n != m.world_edge:
			check(n != null and n.visible, "%s : propriété visible intacte" % pair[0])
	check(m.etage_map.process_mode != Node.PROCESS_MODE_DISABLED, "la carte de l'étage reste éveillée")
	check(m.flora.process_mode != Node.PROCESS_MODE_DISABLED, "la flore reste éveillée (fleurs et décor des étages)")
	check(m.enemies_layer.process_mode != Node.PROCESS_MODE_DISABLED and m.player.process_mode != Node.PROCESS_MODE_DISABLED, "héros et ennemis restent éveillés")
	if m.etage_larve.body != null:
		check(m.etage_larve.body.process_mode != Node.PROCESS_MODE_DISABLED, "la Larve (dans l'étage) reste éveillée")
	var ronce_hearts: Array = m.region_hearts.get("ronce", [])
	check(not ronce_hearts.is_empty() and ronce_hearts.all(func(h): return h.state == "purifie"), "les Cœurs dont le drapeau est posé sont purifiés, même endormis")
	check(m.arenas["ronce"].state == "ouverte", "l'arène dont le Cœur est purifié s'est ouverte avant de dormir (%s)" % m.arenas["ronce"].state)
	var before: int = m.ground.process_mode
	# Retour à la surface : tout reprend.
	m.etage_map.go_to(0)
	await _frames(3)
	check(not m.in_etage() and not ss.asleep, "à la surface, la surface est réveillée")
	check(m.ground.process_mode != Node.PROCESS_MODE_DISABLED and m.world_edge.process_mode != Node.PROCESS_MODE_DISABLED, "sol et bord du monde tournent de nouveau")
	check(heart == null or heart.process_mode != Node.PROCESS_MODE_DISABLED, "les Cœurs tournent de nouveau")
	check(before == Node.PROCESS_MODE_DISABLED, "(contrôle) le sol dormait bien avant")
	# Redessin demandé à chaque pas de jeu : un seul _draw par image, même à 4 pas par image.
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 240
	var probe := Probe.new()
	m.add_child(probe)
	await process_frame
	await process_frame
	probe.draws = 0
	probe.asks = 0
	for i in 20:
		await process_frame
	Engine.physics_ticks_per_second = ticks
	check(probe.asks >= 60, "le témoin a demandé des redessins au pas de jeu (%d)" % probe.asks)
	check(probe.draws <= 21, "un dessin par image au plus (%d dessins en 20 images, %d demandes)" % [probe.draws, probe.asks])
	m.queue_free()
	await _frames(2)
	etages.forced = 0
	game.flags.erase("ronce_coeur_purifie")
	print("RÉSULTAT : %s" % ("OK" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


class Probe extends Node2D:
	var draws := 0
	var asks := 0

	func _physics_process(_d: float) -> void:
		asks += 1
		Redessin.une_fois(self)

	func _draw() -> void:
		draws += 1
