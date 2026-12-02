## Test du Harfang terré (jalon 15 V2, boss_harfang_terre.gd) : réveil dans sa chambre de l'étage II,
## cinq phases atteintes, coups sur les temps, batterie qui joue, cendre le long des galeries (couloir),
## envol vers le puits en phase 5 (l'arène suit), drapeau etage2_harfang posé.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/vraie_forme_harfang_test.gd
extends SceneTree

const Cas = preload("res://tests/descente/vraie_forme_cas.gd")

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var r: Dictionary = await Cas.play(self, 2, "harfang")
	print("Harfang terré : ", {"phases": r.get("phases"), "attaques": r.get("kinds", {}).keys(), "sur le temps": r.get("on_beat"), "à côté": r.get("off_beat"), "trajets": r.get("travels")})
	check(r.get("arena") != null, "arène du gardien « harfang » à l'étage II")
	check(r.get("started", false), "entrer dans la chambre réveille le Harfang terré")
	check(r.get("phases", []) == [1, 2, 3, 4, 5], "cinq phases, dans l'ordre")
	var kinds: Dictionary = r.get("kinds", {})
	for k in ["souffle", "griffes", "ruee", "couloir", "terrier", "pique", "rasante"]:
		check(kinds.has(k), "attaque « %s » jouée" % k)
	check(int(r.get("on_beat", 0)) >= 20 and int(r.get("off_beat", 0)) == 0, "chaque frappe tombe sur un temps")
	var b = r.get("boss")
	if b != null and is_instance_valid(b):
		check(b.drums_played.size() >= 3, "la batterie attaque (grosses caisses, caisses claires, charlestons…)")
	check(int(r.get("travels", 0)) == 1, "phase 5 : l'arène gagne le puits")
	check(r.get("flag", false) and r.get("state") == "vaincue", "vaincu : drapeau etage2_harfang")
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
