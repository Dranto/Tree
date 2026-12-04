## Scénario « carte_etage » du banc visuel (runner.gd) : la carte (touche M) sous terre, qui montre l'étage
## où l'on est (chambres, couloirs, puits, sceaux des gardiens, trouvailles, masques), d'abord en cours
## (un gardien vaincu, une trouvaille vue), puis l'étage fait (faille ouverte, restants cerclés).
extends RefCounted

var r
var main


## Un masque d'avant posé comme son thread le fera : groupe « masque », « id » et « etage ».
func _mask(id: String, etage: int, at: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar id := \"\"\nvar etage := 0\n"
	s.reload()
	var n: Node2D = s.new()
	n.set("id", id)
	n.set("etage", etage)
	n.position = at
	n.add_to_group("masque")
	return n


func run(runner) -> void:
	r = runner
	main = r.main
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.player.set_physics_process(false)
	main.hud.glyphs.hide()
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []
	Game.flags[Etages.WELL_OPEN] = true
	Game.etage_max = 1
	var em = main.etage_map
	em.go_to(1)
	for a in em.arenas:
		a.frozen = true
	main.screen_fx.fade(Color(0, 0, 0), 0.0, 0.0, 0.01)
	# Une trouvaille vue (signe creux), une résolue (plein), un masque de l'étage pas encore ramassé.
	for e in [["carte_vue", "ronce", Vector2(80, -60), false], ["carte_faite", "seve", Vector2(-90, 40), true]]:
		var cu: Node2D = load("res://scripts/curiosite.gd").new()
		cu.id = e[0]
		cu.etage = 1
		cu.position = em.room(e[1])["pos"] + e[2]
		em.add_child(cu)
		Game.flags["curio_%s_vu" % e[0]] = true
		if e[3]:
			Game.flags["curio_" + e[0]] = true
	em.add_child(_mask("carte_masque", 1, em.room("vent")["pos"] + Vector2(-70, 90)))
	Game.flags[Etages.flag(1, "mycelium")] = true
	main.player.position = em.room("racine")["pos"] + Vector2(0, 60)
	main.player.aim = Vector2.RIGHT
	await r._frames(6)
	var tag: String = r._res_tag()
	var q = main.quest_ui
	q.toggle("carte")
	await r._frames(3)
	await r._shot("carte_etage_" + tag, "carte")
	q.close()
	# L'étage fait : la faille s'ouvre au nord du puits, ce qui reste paraît, cerclé de pointillés.
	for id in Etages.requirements(1):
		Game.flags[Etages.flag(1, str(id))] = true
	q.toggle("carte")
	await r._frames(3)
	await r._shot("carte_etage_fait_" + tag, "carte")
	q.close()
	await r._frames(2)
