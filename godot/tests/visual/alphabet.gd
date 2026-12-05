## Scénario « alphabet » du banc visuel (runner.gd) : le signe des Porte-Graine (worldbuilding W5) gravé sur la pierre de sanctuaire effondré au pied de chaque ruine (gardien vivant, puis vaincu pour la Ronce), sur un autel, et au front des masques d'avant accrochés aux pierres de la Graine. Tout est figé.
extends RefCounted

const Regions = preload("res://scripts/regions.gd")
const RuinePierre = preload("res://scripts/ruine_pierre.gd")

var r
var main


func run(runner) -> void:
	r = runner
	main = r.main
	main.autotest = false
	main.spawn_timer = 1.0e9
	main.player.set_physics_process(false)
	for reg in Regions.ids():
		var at: Vector2 = RuinePierre.spot(reg, main.flora)
		if at == Vector2.INF:
			continue
		await _shot_at("alphabet_ruine_" + reg, at + Vector2(60, 150))
	Game.flags[Regions.boss_flag("ronce")] = true
	for n in main.actors_layer.get_children():
		if n is RuinePierre:
			n._check = 0.0
	await _shot_at("alphabet_ruine_ronce_vaincu", RuinePierre.spot("ronce", main.flora) + Vector2(60, 150))
	if not main.altars.is_empty():
		await _shot_at("alphabet_autel", main.altars[0].position + Vector2(0, 120))
	# Masques d'avant accrochés aux pierres de la Graine.
	for id in ["ronce", "vent", "aube", "racine", "etage1", "fond"]:
		Game.flags[Masques.PREFIX + id] = true
		Game.flags[Masques.PREFIX + id + "_pierre"] = true
	for h in main.masques_graine.hooks:
		h.queue_redraw()
	await _shot_at("alphabet_masques", main.sanctuary("graine").position + Vector2(0, 120))
	# Les dix masques en grand, le signe au front (le dessin de masques_avant.gd, sur une planche posée au sol).
	var board := Board.new()
	board.position = main.player.position + Vector2(0, -170)
	board.z_index = 50
	main.add_child(board)
	await _shot_at("alphabet_masques_planche", main.player.position)
	board.queue_free()


class Board extends Node2D:
	func _draw() -> void:
		var D = load("res://scripts/creature_art/heros/masques_avant.gd")
		draw_rect(Rect2(-620, -150, 1240, 300), Color(0.93, 0.9, 0.82))
		for i in D.IDS.size():
			var c := Vector2(-540 + (i % 5) * 270, -70 + (i / 5) * 150)
			D.draw(self, Transform2D.IDENTITY, c, 46.0, D.IDS[i], {"glow": 0.4, "t": 0.0})


func _clear() -> void:
	for e in main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	main.enemies = []


func _shot_at(shot_name: String, pos: Vector2) -> void:
	_clear()
	var p = main.player
	p.position = pos
	p.aim = Vector2.UP
	p.reset_physics_interpolation()
	main.camera.reset_smoothing()
	main.hud.banner_queue = []
	main.hud.banner_time = 0.0
	await r._frames(10)
	_clear()
	await r._frames(2)
	await r._shot(shot_name, "jeu")
