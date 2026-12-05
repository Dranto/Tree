## Scénario « cycle_souvenirs » du banc visuel (runner.gd ; worldbuilding W4, 5/12) : ce que le cycle d'avant a laissé, au cycle 2 et 3. Le masque du héros posé à plat au pied de la pierre de la Flétrissure (un, puis trois, de branches différentes), l'empreinte fanée d'une arène guérie (stade 1, stade 2) sous son gardien endormi, le chiffre du cycle avec le nom du jeu pâle dessous. Ne s'appuie que sur des drapeaux : sans le chantier, les mêmes vues montrent le monde « avant ». Tout est figé.
extends RefCounted

const Regions = preload("res://scripts/regions.gd")
const CycleTint = preload("res://scripts/cycle_tint.gd")

var r
var main
var zoom0 := Vector2.ONE


func run(runner) -> void:
	r = runner
	main = r.main
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.spawn_paused = true
	main.player.set_physics_process(false)
	main.hud.glyphs.hide()
	zoom0 = main.camera.zoom
	Game.cycle = 2
	CycleTint.apply(2)
	var sanct = main.sanctuary("graine")
	var mg = main.masques_graine
	mg.set_physics_process(false)
	# La Graine sans rien (le monde « avant »), puis le masque du cycle 1 posé.
	await _look("cycle_souvenirs_graine_vide", sanct.position + Vector2(0, 150), sanct.position)
	Game.flags["masque_cycle_1"] = "seve:0.72"
	Game.flags["masque_cycle_1_pierre"] = true
	_refresh(mg)
	await _look("cycle_souvenirs_graine_un", sanct.position + Vector2(0, 150), sanct.position)
	# Plus près du pied de la pierre de la Flétrissure.
	var foot := _foot(sanct, mg)
	await _look("cycle_souvenirs_masque_un", foot + Vector2(0, 90), foot)
	Game.cycle = 3
	Game.flags["masque_cycle_2"] = "ronce:0.40"
	Game.flags["masque_cycle_2_pierre"] = true
	Game.flags["masque_cycle_3"] = "aube:1.00"
	Game.flags["masque_cycle_3_pierre"] = true
	_refresh(mg)
	await _look("cycle_souvenirs_masque_trois", foot + Vector2(0, 90), foot)
	Game.cycle = 2
	# Le chiffre du cycle, le nom pâle dessous.
	var ending = main.quest_ui.world_ending
	Game.flags.erase("cycle_wave")
	ending.setup_numeral()
	ending.t = INF
	ending.set_process(false)
	await _look("cycle_souvenirs_chiffre", ending.title_pos() + Vector2(0, 230), ending.title_pos() + Vector2(0, 40), ending, 0.9)
	# Les arènes : l'empreinte fanée, sous le gardien endormi.
	Game.flags["trace_ronce"] = 2
	Game.flags["trace_spore"] = 1
	for reg in ["ronce", "spore"]:
		var a = main.arenas.get(reg)
		var to_seed: Vector2 = (Vector2.ZERO - a.center).normalized()
		await _look("cycle_souvenirs_arene_" + reg, a.center + to_seed * 60.0, a.center, a, 0.62)



func _refresh(mg) -> void:
	if mg.has_method("sync_cycles"):
		mg.sync_cycles()
	for h in mg.hooks:
		h.queue_redraw()


## Pied de la pierre de la Flétrissure (monde).
func _foot(sanct, mg) -> Vector2:
	var i: int = mg.where["fond"][0] if mg.where.has("fond") else 0
	return sanct.position + sanct._piece_pos(i)


func _look(shot_name: String, pos: Vector2, look: Vector2, node = null, zoom := 0.0) -> void:
	var p = main.player
	main.camera.zoom = Vector2(zoom, zoom) if zoom > 0.0 else zoom0
	main.camera.position = Vector2.ZERO
	p.position = pos
	p.aim = (look - pos).normalized()
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	await r._frames(40)
	if zoom > 0.0:
		# L'arène repousse le héros : la caméra se pose sur le point voulu.
		main.camera.position = look - p.position
		main.camera.reset_smoothing()
		await r._frames(6)
	if node != null:
		node.queue_redraw()
	main.masques_graine.queue_redraw()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	await r._frames(4)
	await r._shot(shot_name, "jeu")
