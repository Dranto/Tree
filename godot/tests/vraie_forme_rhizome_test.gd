## Test du Rhizome (jalon 15 V2, boss_rhizome.gd) : réveil dans sa chambre de l'étage II, cinq phases,
## coups sur les temps, batterie ; la règle : la tête ne ressort jamais par le trou où elle est entrée ;
## trois chambres traversées puis le cœur au puits ; drapeau etage2_rhizome posé.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/vraie_forme_rhizome_test.gd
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
	var r: Dictionary = await Cas.play(self, 2, "rhizome", 14.0, _watch)
	print("Rhizome : ", {"phases": r.get("phases"), "attaques": r.get("kinds", {}).keys(), "sur le temps": r.get("on_beat"), "à côté": r.get("off_beat"), "trajets": r.get("travels"), "sorties": _exits, "règle enfreinte": _broken, "salles": _rooms})
	check(r.get("arena") != null, "arène du gardien « rhizome » à l'étage II")
	check(r.get("started", false), "entrer dans la chambre réveille le Rhizome")
	check(r.get("phases", []) == [1, 2, 3, 4, 5], "cinq phases, dans l'ordre")
	var kinds: Dictionary = r.get("kinds", {})
	for k in ["percee", "tetes", "fouet", "etreinte"]:
		check(kinds.has(k), "attaque « %s » jouée" % k)
	check(int(r.get("on_beat", 0)) >= 20 and int(r.get("off_beat", 0)) == 0, "chaque frappe tombe sur un temps")
	check(_exits >= 8 and _broken == 0, "la tête ressort toujours par un autre trou que celui où elle est entrée")
	check(int(r.get("travels", 0)) == 3 and _rooms.size() == 4, "trois chambres, puis le cœur au puits")
	var b = r.get("boss")
	if b != null and is_instance_valid(b):
		check(b.drums_played.size() >= 3, "la batterie attaque")
	check(r.get("flag", false) and r.get("state") == "vaincue", "vaincu : drapeau etage2_rhizome")
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


var _exits := 0
var _broken := 0
var _rooms: Array = []
var _was_out := false


## Chaque image : une sortie de la tête est comparée au trou d'entrée d'avant ; salles du combat.
func _watch(b, a) -> void:
	var c := str(a.center)
	if _rooms.is_empty() or _rooms.back() != c:
		_rooms.append(c)
	if b.head_out and not _was_out:
		_exits += 1
		if b.exit_hole == b.entry and b.entry >= 0:
			_broken += 1
	_was_out = b.head_out
