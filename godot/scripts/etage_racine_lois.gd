## Lois des étages mêlées au fond pendant le combat de la Racine de la Flétrissure (jalon 15 V4) : nuit, murs, marée, une par phase.
##
## Le fond n'a pas de loi propre (data/etages.json › 4) : la Racine reprend celles des trois étages
## qu'elle a nourris, une par phase, puis les trois ensemble (vraie_forme_racine.gd › fond_law_for) :
## phase 2 la nuit de l'humus, phase 3 les murs des galeries, phase 4 la marée de la nappe, phase 5
## les trois, plus douces. Tout est retiré quand le combat se termine (clear).
##   - nuit : la passe de l'humus (Nuit, etage_nuit.gd) ; l'œil-cœur de la Racine éclaire autour du
##     pivot (plus fort pendant ses annonces), le rayon du balayage éclaire où il passe ; en phase 5,
##     une lueur de braise adoucit le noir de toute la chambre.
extends Node

const NuitRef = preload("res://scripts/etage_nuit.gd")
const RacineArt = preload("res://scripts/boss_art/racine_fletrissure.gd")

## Lumière de l'œil (rayon, intensité au repos, pendant une annonce) ; lueur douce de la phase 5.
const EYE_LIGHT := [300.0, 0.55, 0.95]
const SOFT_LIGHT := [0.85, 0.3]

var boss
## Lois posées (noms : nuit, murs, maree).
var on: Array = []
## Nuit posée par le combat (null : aucune, ou celle de l'étage).
var nuit: Node = null
var _beam_t := 0.0


func set_phase(n: int) -> void:
	var want: Array = boss.fond_law_for(n) if boss != null else []
	for law in on.duplicate():
		if not (law in want):
			_off(law)
	for law in want:
		if not (law in on):
			_on(law, n)


func clear() -> void:
	for law in on.duplicate():
		_off(law)


func _on(law: String, _n: int) -> void:
	on.append(law)
	match law:
		"nuit":
			if not NuitRef.active():
				nuit = NuitRef.new()
				nuit.main = boss.main
				boss.main.add_child(nuit)


func _off(law: String) -> void:
	on.erase(law)
	match law:
		"nuit":
			if nuit != null and is_instance_valid(nuit):
				nuit.queue_free()
			nuit = null


func _process(delta: float) -> void:
	if boss == null or not is_instance_valid(boss) or not ("nuit" in on) or not NuitRef.active():
		return
	# L'œil-cœur éclaire autour du pivot ; une lumière brève renouvelée à chaque image.
	var eye: Vector2 = boss.anchor + Vector2(0, boss.radius * 0.3) + RacineArt.EYE * boss.art_h() / 100.0
	var k: float = EYE_LIGHT[2] if boss.stage == "annonce" else EYE_LIGHT[1]
	if boss.dead:
		k *= 1.0 - clampf(boss.dying / maxf(boss.death_time, 0.01), 0.0, 1.0)
	NuitRef.add_light(eye, EYE_LIGHT[0], 0.08, k)
	if on.size() > 1:
		NuitRef.add_light(boss.arena.center, boss.arena.radius * SOFT_LIGHT[0], 0.08, SOFT_LIGHT[1])
	# Le rayon de verre éclaire où il passe.
	_beam_t -= delta
	if boss.attack == "balayage" and boss.stage == "frappe" and _beam_t <= 0.0:
		_beam_t = 0.05
		var dir := Vector2.from_angle(boss.beam_angle())
		for i in 4:
			NuitRef.add_light(boss.anchor + dir * (120.0 + 160.0 * i), 120.0, 0.12, 0.8)
