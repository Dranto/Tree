## Test du Socle (vraie forme de l'étage III, jalon 15 V3, boss_socle.gd) : mêmes étapes que le Buveur
## (vraie_forme_buveur_test.gd : éveil, cinq phases, victoire, drapeau etage3_socle), plus les poings qui
## frappent en cercles sur les temps et les épaules qui affleurent en îlots dès la phase 3.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/vraie_forme_socle_test.gd
extends "res://tests/vraie_forme_buveur_test.gd"


func _init() -> void:
	id = "socle"
	expect = {1: ["poings", "eboulis", "balayage"], 2: ["saisie"], 3: ["seisme"], 4: ["dalle"], 5: ["fente"]}


func _specific_start(b) -> void:
	await _frames(2)
	check(b.position.y < b.arena.center.y - 100.0, "le visage affleure au fond de la chambre")


var _fist_hits := []
var _fists := 0
var _beat := 0.75


func _specific_step(b, _ph: int) -> void:
	if b.fists != _fists:
		_fists = b.fists
		_fist_hits.append(fposmod(b.beat_pos() + 0.5, 1.0) - 0.5)
		_beat = b.beat_s()


func _specific_end(b) -> void:
	check(b.fists >= 3, "les poings frappent (%d coups)" % b.fists)
	# Chaque coup tombe sur un temps du morceau du gardien (ou de la boucle de 0,75 s sans morceau).
	var off := 0.0
	for x in _fist_hits:
		off = maxf(off, absf(float(x)) * _beat)
	check(_fist_hits.size() > 0 and off < 0.06, "les poings tombent sur les temps (écart %.3f s)" % off)
	check(b.shoulders_up, "les épaules affleurent")
	Mar.hold(1.0)
	await _frames(2)
	check(not Mar.flooded(b.shoulder(1.0)) and Mar.flooded(b.shoulder(1.0) + Vector2(0, 220)), "à marée haute, l'épaule est un îlot")
	Mar.release()
