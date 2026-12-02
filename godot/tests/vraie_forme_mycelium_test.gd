## Test du Mycélium (vraie forme de l'Amanite-Mère, étage I, jalon 15 V1) : cinq phases sur la musique, chapeaux qui poussent puis s'allument, cœur cuirassé, chapeau brisé qui met le cœur à découvert, ronds concentriques en phase 5, drapeau etage1_mycelium.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/vraie_forme_mycelium_test.gd
extends "res://tests/vraie_forme_commun.gd"


func _setup_ids() -> void:
	etage = 1
	id = "mycelium"


func _phase_checks(b, ph: int) -> void:
	match ph:
		1:
			check(b.nodes.size() == 10 and b.edges.size() >= 10, "réseau de dix nœuds et ses fils")
			check(b.kinds_seen.has("fils") and b.kinds_seen.has("ronds"), "fils et ronds de sorcière joués")
			# Cœur cuirassé : un coup de face ne compte qu'en partie.
			var before: float = b.hp
			b.take_damage(100.0, false)
			check(is_equal_approx(before - b.hp, 100.0 * b.HEART_ARMOR) or b.heart_exposed(), "le cœur de face ne prend qu'une part des coups")
		2:
			check(b.kinds_seen.has("saisie"), "mains de fils (saisie) dès la phase 2")
			var lit := -1
			for i in b.nodes.size():
				if b.nodes[i]["state"] == "allume":
					lit = i
					break
			if lit < 0:
				b._sprout(1)
				for i in b.nodes.size():
					if b.nodes[i]["state"] == "pousse":
						b._light(i)
						lit = i
						break
			check(lit >= 0 and b.nodes[lit]["part"] != null, "un chapeau allumé est frappable")
			var part = b.nodes[lit]["part"]
			check(m.enemies_near(part.position, 10.0).has(part), "le chapeau est trouvé par les coups du héros")
			var hp0: float = b.hp
			m.player_hit_enemy(part, b.max_hp * 0.05)
			check(b.hp < hp0, "frapper le chapeau blesse le Mycélium")
			check(b.caps_broken >= 1 and b.heart_exposed(), "le chapeau brisé coupe son fil : cœur à découvert")
			check(b.nodes[lit]["state"] == "brise", "le nœud reste vide un moment")
		3, 4:
			check(b.kinds_seen.has("spores") or b.cycle > 3, "les chapeaux allumés crèvent (spores) ou la partition avance")
		5:
			check(b.kinds_seen.has("reseau"), "phase 5 : tout le réseau en ronds concentriques")
			check(b._pose_n() == 2, "le cœur s'ouvre en couronne de lanières")


func _end_checks(b) -> void:
	check(b.drums_played >= 20, "la batterie se densifie (%d coups)" % b.drums_played)
