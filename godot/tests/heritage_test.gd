## Test des héritages des gardiens (scripts/heritage.gd) : la grappe de la Mère-Ronce sous la cendre
## tant qu'elle n'est pas vaincue, son nœud exalté (New Game+), un seul nœud clé d'héritage à la fois
## (deux après la Flétrissure), drapeaux gardés d'un cycle à l'autre, partie d'avant les héritages,
## Fouet de la Mère (modificateur d'attaque « fouet_mere »).
## Lancer : tools/godot.sh --headless -s res://tests/heritage_test.gd
extends SceneTree

const AttackScript = preload("res://scripts/attack.gd")
const Regions = preload("res://scripts/regions.gd")

var failures := 0
var game


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _node(uid: String) -> Dictionary:
	# Un nœud clé de grappe se sauvegarde par sa clé.
	if uid == "c:ronce:heritage:m7":
		uid = "key:rose_cendre"
	for n in game.tree.nodes:
		if n["uid"] == uid:
			return n
	return {}


func _run() -> void:
	game = root.get_node("Game")
	game.reset()
	_test_cluster()
	_test_keystone_limit()
	_test_flags()
	_test_save()
	_test_attack()
	_test_all_guardians()
	_test_finale_arms()
	print("RÉSULTAT %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _test_cluster() -> void:
	print("Grappe d'héritage de la Mère-Ronce")
	var ids := ["m1", "m2", "m3", "m4", "m5", "m6", "m7", "m8"]
	var found := 0
	for l in ids:
		if not _node("c:ronce:heritage:" + l).is_empty():
			found += 1
	var missing: Array = []
	for l in ids:
		if _node("c:ronce:heritage:" + l).is_empty():
			missing.append(l)
	check(found == ids.size(), "les 8 nœuds de la grappe existent (manquent : %s)" % [missing])
	var m1 := _node("c:ronce:heritage:m1")
	var m7 := _node("c:ronce:heritage:m7")
	var m8 := _node("c:ronce:heritage:m8")
	if m1.is_empty() or m7.is_empty() or m8.is_empty():
		return
	check(m1["requires_flag"] == Heritage.flag("ronce"), "la grappe prend le drapeau de son gardien")
	check(m8["requires_flag"] == Heritage.exalted_flag("ronce"), "le nœud exalté a son propre drapeau")
	check(m7["type"] == "keystone" and m7["heritage"], "« Rose de cendre » est un nœud clé d'héritage")
	check(_node("c:ronce:heritage:m2")["type"] == "attack", "le geste du gardien est un nœud d'attaque")
	check(m1["ring"] <= 5, "la grappe est près du tronc (anneau %d)" % m1["ring"])
	game.flags = {}
	var why0: String = game.lock_reason(m1["id"])
	check(why0 != "", "fermée tant que la Mère-Ronce n'est pas vaincue (%s)" % why0)
	game.flags = {Heritage.flag("ronce"): true}
	check(game.lock_reason(m1["id"]) == "", "ouverte une fois la Mère-Ronce vaincue")
	check(game.lock_reason(m8["id"]) != "", "le nœud exalté reste fermé au cycle 1")
	game.flags[Heritage.exalted_flag("ronce")] = true
	check(game.lock_reason(m8["id"]) == "", "le nœud exalté s'ouvre après la phase exaltée")
	var h3 := _node("c:ronce:coeur:h3")
	check(not h3.is_empty() and h3["requires_flag"] == "" and h3["type"] == "notable", "l'ancien nœud du fond est devenu un original libre")
	# Aucun nœud généré ne dépend de la grappe fermée : tout reste relié à la graine sans elle.
	var locked := {}
	for n in game.tree.nodes:
		if n["requires_flag"] != "":
			locked[n["id"]] = true
	var seen := {0: true}
	var stack: Array = [0]
	while stack.size() > 0:
		var u: int = stack.pop_back()
		for m in game.tree.nodes[u]["neighbors"]:
			if not seen.has(m) and not locked.has(m):
				seen[m] = true
				stack.append(m)
	check(seen.size() + locked.size() >= game.tree.nodes.size(), "tout nœud libre se rejoint sans traverser une grappe fermée")


func _test_keystone_limit() -> void:
	print("Un seul nœud clé d'héritage à la fois")
	var m7 := _node("c:ronce:heritage:m7")
	if m7.is_empty():
		return
	# Un second nœud clé d'héritage, le temps du test : un nœud clé de la branche Racine.
	var other := {}
	for n in game.tree.nodes:
		if n["type"] == "keystone" and not n["heritage"] and n["requires_flag"] == "":
			other = n
			break
	other["heritage"] = true
	game.flags = {Heritage.flag("ronce"): true}
	var owned := {0: true, m7["id"]: true}
	var why: String = game.lock_reason(other["id"], owned)
	check(why != "", "un second héritage est fermé tant qu'on porte le premier (%s)" % why)
	check(game.lock_reason(m7["id"], {0: true, other["id"]: true}) != "", "et dans l'autre sens")
	check(game.lock_reason(m7["id"], {0: true}) == "", "libre si on n'en porte aucun")
	game.flags[Heritage.FINALE_FLAG] = true
	check(Heritage.keystone_limit(game.flags) == 2, "deux après la Flétrissure")
	check(game.lock_reason(other["id"], owned) == "", "le second s'ouvre après la Flétrissure")
	other["heritage"] = false
	game.flags = {}


func _test_flags() -> void:
	print("Drapeaux d'héritage")
	var f := {}
	Heritage.on_boss_defeated(f, "ronce", false)
	check(f.get("ronce_heritage", false) and not f.has("ronce_heritage_exalte"), "boss vaincu au cycle 1 : l'héritage seul")
	Heritage.on_boss_defeated(f, "spore", true)
	check(f.get("spore_heritage", false) and f.get("spore_heritage_exalte", false), "phase exaltée vaincue : le nœud exalté aussi")
	f["ronce_boss_vaincu"] = true
	f["ronce_heritage_vu"] = true
	var kept: Dictionary = root.get_node("Cycles").kept_flags(f)
	check(kept.has("ronce_heritage") and kept.has("spore_heritage_exalte") and kept.has("ronce_heritage_vu"), "les héritages passent au cycle suivant")
	check(not kept.has("ronce_boss_vaincu"), "le drapeau du boss, lui, est remis à zéro")
	var old := {"ronce_boss_vaincu": true}
	Heritage.sync(old, 1, Regions.ids())
	check(old.get("ronce_heritage", false) and not old.has("spore_heritage") and not old.has(Heritage.FINALE_FLAG), "partie d'avant les héritages, cycle 1 : celui du boss vaincu")
	var ng := {}
	Heritage.sync(ng, 2, Regions.ids())
	var all := true
	for r in Regions.ids():
		all = all and ng.get(Heritage.flag(r), false)
	check(all and ng.get(Heritage.FINALE_FLAG, false), "cycle 2 : tous les héritages (l'aventure a été finie)")


func _test_save() -> void:
	print("Sauvegarde")
	var save = root.get_node("SaveGame")
	save.apply({"version": save.VERSION, "game": {"level": 12, "flags": {"ronce_boss_vaincu": true}}, "tree": {}}, null)
	check(game.flags.get("ronce_heritage", false), "une ancienne partie retrouve l'héritage de la Mère-Ronce au chargement")
	game.reset()


func _test_attack() -> void:
	print("Fouet de la Mère")
	check(AttackScript.mods().has("fouet_mere"), "le modificateur existe")
	var st: Dictionary = AttackScript.resolve([], [{"attack_mod": "fouet_mere", "value": 4}, {"attack_mod": "fouet_mere", "value": 2}])
	check(is_equal_approx(AttackScript.mod(st, "fouet_mere"), 2.0), "« une sur N » : le plus fréquent l'emporte (une sur 2)")
	check(AttackScript.mod_text("fouet_mere", 4.0, 0.0).contains("4"), "texte : une attaque sur 4")


## Lot 2 : une grappe d'héritage par gardien de région, chacune avec son geste (modificateur
## « une sur N »), son nœud clé d'héritage et son nœud exalté.
func _test_all_guardians() -> void:
	print("Grappes des six gardiens")
	var Arme = load("res://scripts/creature_art/heros/arme.gd")
	for r in Regions.ids():
		var cl: Array = []
		for n in game.tree.nodes:
			if str(n["uid"]).begins_with("c:%s:heritage:" % r) or (n.get("heritage", false) and n["requires_flag"] == Heritage.flag(r)):
				cl.append(n)
		var keys := 0
		var exalted := 0
		var gesture := ""
		for n in cl:
			if n["type"] == "keystone" and n["heritage"]:
				keys += 1
			if n["requires_flag"] == Heritage.exalted_flag(r):
				exalted += 1
			if n["type"] == "attack":
				for e in n["effects"]:
					gesture = str(e.get("attack_mod", ""))
		check(cl.size() == 8 and keys == 1 and exalted == 1, "%s : 8 nœuds, un nœud clé d'héritage, un nœud exalté (%d, %d, %d)" % [r, cl.size(), keys, exalted])
		check(gesture != "" and AttackScript.mods().has(gesture) and gesture in Arme.ORNEMENTS, "%s : geste du gardien « %s » (modificateur et ornement)" % [r, gesture])
		var ring := 99.0
		for n in cl:
			ring = minf(ring, n["pos"].length() / 110.0)
		check(ring <= 4.5, "%s : grappe près du tronc (anneau %.1f)" % [r, ring])
	for g in AttackScript.GESTURES:
		check(AttackScript.mods().has(g) and str(AttackScript.mods()[g].get("stack", "")) == "min", "geste « %s » : une attaque sur N" % g)


func _test_finale_arms() -> void:
	print("Les bras de la Flétrissure reconnaissent l'héritage porté")
	var Finale = load("res://scripts/boss_finale.gd")
	var m7 := _node("c:ronce:heritage:m7")
	var worn: Array = Heritage.worn_regions(game.tree, {m7["id"]: true, 0: true})
	check(worn == ["ronce"], "nœud clé de la Mère-Ronce porté : héritage de Ronce (%s)" % [worn])
	check(Heritage.worn_regions(game.tree, {0: true}).is_empty(), "sans nœud clé d'héritage : aucun")
	var arms: Array = Finale.kin_arms(worn)
	check(arms.size() == Finale.ARMS.size() and arms[0]["kin"] and not arms[1]["kin"], "seul le bras des épines (Ronce) te reconnaît")
	check(Finale.ARMS[0].get("kin", null) == null, "ARMS n'est pas modifié")
	check(is_equal_approx(Finale.kin_hurt(10.0, 0, arms), 10.0 * Finale.KIN["hurt"]), "ses coups te blessent moins")
	check(is_equal_approx(Finale.kin_hurt(10.0, 1, arms), 10.0) and is_equal_approx(Finale.kin_hurt(10.0, -1, arms), 10.0), "les autres bras et les ondes, non")
	for i in Finale.ARMS.size():
		check(Heritage.flag(Finale.ARM_REGIONS[i]) in _cluster_flags(), "le bras %s a sa grappe d'héritage" % Finale.ARMS[i]["trait"])


func _cluster_flags() -> Array:
	var out: Array = []
	for n in game.tree.nodes:
		if n["heritage"] and not n["requires_flag"] in out:
			out.append(n["requires_flag"])
	return out
