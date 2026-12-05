## Test des abords du fond (finitions D4, world_art/fond_abords.gd, cuits par etage_decor.gd) : au fond seulement, les carreaux de la terre autour de l'arène de la Racine et du puits sont prévus (les plus loin à demi-résolution), les éléments et les braises restent hors du sol marchable, la palette « fond » a son décor ; rien aux autres étages.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/fond_abords_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const Abords = preload("res://scripts/world_art/fond_abords.gd")
const Paint = preload("res://scripts/world_art/etage_paint.gd")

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
		await process_frame


func _run() -> void:
	var game = root.get_node("Game")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.autosave_enabled = false
	await _frames(3)
	for e in m.enemies:
		e.queue_free()
	m.enemies = []
	m.spawn_paused = true
	var em = m.etage_map
	game.flags["puits_ouvert"] = true

	print("Palette du fond")
	var fond: Dictionary = Art.ETAGES["fond"]
	for key in ["croute", "strate_haut", "strate_bas", "fissure", "dessus", "racine_ombre", "racine_reflet", "fil"]:
		check(fond.has(key), "Art.ETAGES.fond a « %s » (le décor ne retombe pas sur le gris)" % key)

	print("Un étage du dessus : pas d'abords")
	em.go_to(1)
	await _frames(3)
	var dec = em.decor
	check(not dec.g.has("abords") and dec.embers.is_empty() and dec.half_keys.is_empty(), "l'humus n'a ni abords, ni braises, ni carreaux à demi-résolution")
	var busy_only := true
	for k in dec.todo_keys:
		if not Paint.rect_busy(dec.g, dec.tile_rect(k)):
			busy_only = false
	check(busy_only, "à l'humus, seuls les carreaux qui touchent un creux sont prévus")

	print("Le fond")
	em.go_to(4)
	await _frames(3)
	dec = em.decor
	check(dec.g.has("abords"), "le fond cuit ses abords dans les carreaux du décor")
	var extra := 0
	for k in dec.todo_keys:
		if not Paint.rect_busy(dec.g, dec.tile_rect(k)):
			extra += 1
	check(extra > 10, "des carreaux de la terre seule sont prévus autour des creux (%d)" % extra)
	check(dec.half_keys.size() > 0 and dec.half_keys.size() < dec.todo_keys.size(), "les plus loin sont cuits à demi-résolution (%d sur %d)" % [dec.half_keys.size(), dec.todo_keys.size()])
	# Mémoire : un carreau plein (512², RGB8) fait 0,79 Mo, un demi 0,2 Mo.
	var mo: float = (dec.todo_keys.size() - dec.half_keys.size()) * 0.79 + dec.half_keys.size() * 0.2
	check(mo < 60.0, "le fond cuit tient en mémoire (%.1f Mo prévus)" % mo)
	var items: Array = Abords.items(dec.g)
	check(items.size() > 200, "les abords ont de quoi regarder (%d éléments)" % items.size())
	var inside := 0
	for it in items:
		var box: Rect2 = it[0]
		if box.size.length() < 300.0 and Paint.walk_dist(dec.g, box.get_center()) < 0.0:
			inside += 1
	check(inside == 0, "aucun petit élément n'est posé sur le sol marchable (%d)" % inside)
	check(dec.embers.size() > 5, "les veines ont des braises vivantes (%d)" % dec.embers.size())
	var hot_inside := 0
	for q in dec.embers:
		if Paint.walk_dist(dec.g, q) < 0.0:
			hot_inside += 1
	check(hot_inside == 0, "aucune braise sur le sol marchable")
	var arena = em.arena_of("racine")
	check(arena != null, "l'arène de la Racine est au fond")
	if arena != null:
		check(Abords.arena(dec.g)["pos"].distance_to(arena.center) < 1.0, "les abords entourent l'arène de la Racine")

	print("Retour à la surface")
	em.go_to(0)
	await _frames(3)
	check(dec.embers.is_empty() and dec.half_keys.is_empty() and dec.tiles.is_empty(), "les abords partent avec l'étage")
	print("fond_abords : %d échec(s)" % failures)
	quit(1 if failures > 0 else 0)
