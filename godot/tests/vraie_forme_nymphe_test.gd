## Test de la Nymphe (vraie forme de la Phalène de verre, étage I, jalon 15 V1) : cinq phases sur la musique, éclosion entre les phases 2 et 3, regard qui monte quand on frappe, reflet quand elle voit tout, extinction du masque en phase 5, drapeau etage1_nymphe.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/vraie_forme_nymphe_test.gd
extends "res://tests/vraie_forme_commun.gd"


func _setup_ids() -> void:
	etage = 1
	id = "nymphe"


func _phase_checks(b, ph: int) -> void:
	match ph:
		1:
			check(not b.hatched and b._pose_n() == 0, "chrysalide entière")
			check(b.kinds_seen.has("eclats") and b.kinds_seen.has("rayons"), "éclats et rayons joués")
			var s0: float = b.seen
			for i in 5:
				b.take_damage(1.0, false)
			check(b.seen > s0, "chaque coup la fait mieux voir le héros")
		2:
			var r0: int = b.reflects
			for i in 300:
				b.seen = 1.0
				if b.reflects > r0:
					break
				await _frames(1)
			check(b.reflects > r0, "pleinement vue, elle renvoie la lumière (reflet)")
		3:
			check(b.hatched and b._pose_n() == 1, "elle a éclos entre les phases 2 et 3")
			check(b.kinds_seen.has("balayage"), "balayage de lumière dès l'éclosion")
		5:
			check(b._pose_n() == 2, "phase 5 : elle plane au-dessus de la coque vide")
			for i in 900:
				if b.dark_until > 0.0:
					break
				await _frames(1)
			check(b.kinds_seen.has("extinction") and b.kinds_seen.has("pluie"), "extinction du masque et pluie de verre")
			check(load("res://scripts/etage_nuit.gd").active(), "la nuit est montée à l'étage I")
			check(b.dark_until > 0.0, "le noir est tombé au moins une fois")


func _end_checks(_b) -> void:
	pass
