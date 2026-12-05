## Test des héritages des gardiens (scripts/heritage.gd) : la grappe de la Mère-Ronce sous la cendre
## tant qu'elle n'est pas vaincue, son nœud exalté (New Game+), un seul nœud clé d'héritage à la fois
## (deux après la Flétrissure), drapeaux gardés d'un cycle à l'autre, partie d'avant les héritages,
## Fouet de la Mère (modificateur d'attaque « fouet_mere »), et (jalon 15 H) les héritages des vraies formes
## de la descente, les greffes d'étage (« min_etage ») et l'emplacement de couronne par étage fait.
## Lancer : tools/godot.sh --headless -s res://tests/heritage_test.gd
extends SceneTree

const AttackScript = preload("res://scripts/attack.gd")
const Regions = preload("res://scripts/regions.gd")
## Détour toléré autour des grappes fermées (héritages) sur le chemin d'un build, depuis la graine.
const DETOUR_MAX := 4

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
	_test_etages()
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
	# Une grappe fermée ne barre pas le chemin d'un build : contournée, elle l'allonge de peu (la
	# grappe de la Phalène, posée sur le chemin du prisme, le faisait passer de 6 à 28 nœuds).
	var TP = load("res://scripts/tree_planner.gd")
	var builds: Dictionary = load("res://scripts/build_bot.gd").load_all()
	var worst := ""
	var worst_d := 0
	for b in builds:
		for uid in builds[b]["targets"]:
			var id: int = game.tree.id_for_uid(uid)
			if id < 0 or locked.has(id):
				continue
			var free: Array = TP.shortest_path(game.tree, {0: true}, id)
			var around: Array = TP.shortest_path(game.tree, {0: true}, id, locked)
			var d: int = (around.size() if not around.is_empty() else 999) - free.size()
			if d > worst_d:
				worst_d = d
				worst = "%s, build %s : %d → %d nœuds" % [uid, b, free.size(), around.size()]
	check(worst_d <= DETOUR_MAX, "les grappes fermées allongent les chemins des builds d'au plus %d nœuds (pire : %s)" % [DETOUR_MAX, worst if worst != "" else "aucun"])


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


## Gardien d'étage -> [branche, clé du nœud clé] (data/branches/<branche>.json › clusters › etage_<id>).
const VRAIES_FORMES := {
	"etage1_mycelium": "reseau_fils", "etage1_nymphe": "eclosion_nymphe",
	"etage2_rhizome": "rhizome_sans_fin", "etage2_harfang": "cendre_harfang",
	"etage3_buveur": "buveur_nappe", "etage3_socle": "socle_roche", "etage4_racine": "pivot_fletrissure",
}


func _test_etages() -> void:
	print("Héritages des vraies formes (jalon 15 H)")
	var Etages = root.get_node("Etages")
	var Cycles = root.get_node("Cycles")
	var other := {}
	for flag in VRAIES_FORMES:
		var n := _node("key:" + VRAIES_FORMES[flag])
		check(not n.is_empty() and n["type"] == "keystone" and n["heritage"], "%s : un nœud clé d'héritage « %s »" % [flag, VRAIES_FORMES[flag]])
		if n.is_empty():
			continue
		other = n
		var hf: String = flag + "_heritage"
		check(n["requires_flag"] == hf, "%s : verrouillé par %s (%s)" % [flag, hf, n["requires_flag"]])
		check(n["effects"].size() >= 2 and str(n["desc"]) != "", "%s : effets et fiche" % flag)
		var ring: float = n["pos"].length() / 110.0
		check(ring >= 1.7, "%s : pas de nouvelle grappe aux anneaux 0,4-1,6 (anneau %.1f)" % [flag, ring])
		game.flags = {}
		check(game.lock_reason(n["id"], {0: true}) != "", "%s : sous la cendre tant que la vraie forme vit" % flag)
		var id: String = flag.split("_", true, 1)[1]
		var floor_n := int(flag.substr(5, 1))
		Heritage.on_etage_defeated(game.flags, floor_n, id)
		check(game.flags.get(hf, false) and game.flags.get(hf) == game.flags.get(Heritage.etage_flag(floor_n, id)), "%s : la victoire pose %s" % [flag, hf])
		check(game.lock_reason(n["id"], {0: true}) == "", "%s : ouvert une fois la vraie forme vaincue" % flag)
	check(game.tree.nodes.size() <= 950, "l'arbre reste sous la borne de 950 nœuds (%d)" % game.tree.nodes.size())
	# Un seul nœud clé d'héritage à la fois, étages et régions confondus.
	var rose := _node("c:ronce:heritage:m7")
	var myc := _node("key:reseau_fils")
	game.flags = {Heritage.flag("ronce"): true, Heritage.etage_flag(1, "mycelium"): true}
	check(game.lock_reason(myc["id"], {0: true, rose["id"]: true}) != "", "l'héritage d'une vraie forme compte dans la limite")
	check(game.lock_reason(myc["id"], {0: true}) == "", "et s'ouvre seul")
	# Drapeaux : gardés d'un cycle à l'autre, retrouvés au chargement.
	var f := {"etage1_mycelium": true, "etage1_larve": true}
	Heritage.on_etage_defeated(f, 1, "mycelium")
	var kept: Dictionary = Cycles.kept_flags(f)
	check(kept.has("etage1_mycelium_heritage") and not kept.has("etage1_mycelium"), "l'héritage passe au cycle suivant, le drapeau du gardien non")
	var old := {"etage3_socle": true}
	Heritage.sync(old, 1, Regions.ids())
	check(old.get("etage3_socle_heritage", false) and not old.has("etage3_buveur_heritage"), "partie d'avant : l'héritage du gardien vaincu seul")
	var ng := {"etage1_mycelium_heritage": true}
	Heritage.sync(ng, 2, Regions.ids())
	var none := true
	for flag in VRAIES_FORMES:
		if flag != "etage1_mycelium":
			none = none and not ng.get(flag + "_heritage", false)
	check(none and ng.get("etage1_mycelium_heritage", false), "cycle 2 : seuls les héritages des gardiens battus (décision du 5/12)")
	check(ng.get("ronce_heritage", false) and ng.get(Heritage.FINALE_FLAG, false), "cycle 2 : les héritages de surface, eux, sont tous ouverts")
	check(Heritage.worn_regions(game.tree, {myc["id"]: true}).is_empty(), "les bras de la Flétrissure ne lisent que les héritages de région")
	game.flags = {}

	print("Greffes d'étage (min_etage)")
	var grafts: Dictionary = load("res://scripts/content.gd").grafts()
	var per := {}
	# Les greffes des trouvailles d'étage (source « curiosite », deux par étage) sont comptées à part.
	var curio := {}
	for id in grafts:
		var m := int(grafts[id].get("min_etage", 0))
		if m > 0 and "curiosite" in grafts[id].get("sources", []):
			curio[m] = int(curio.get(m, 0)) + 1
		elif m > 0:
			per[m] = int(per.get(m, 0)) + 1
	check(curio.get(1, 0) == 2 and curio.get(2, 0) == 2 and curio.get(3, 0) == 2, "deux greffes de trouvaille par étage (%s)" % [curio])
	check(per.get(1, 0) >= 3 and per.get(1, 0) <= 4 and per.get(2, 0) >= 3 and per.get(2, 0) <= 4 and per.get(3, 0) >= 3 and per.get(3, 0) <= 4 and per.get(4, 0) >= 1, "3 ou 4 greffes par étage, une au fond (%s)" % [per])
	var elites: Array = []
	for id in grafts:
		if int(grafts[id].get("min_etage", 0)) > 0 and "elite" in grafts[id]["sources"]:
			elites.append(id)
	game.graft_inventory = []
	game.grafts_on_ground = {}
	game.etage_max = 0
	var seen_early := false
	for i in 80:
		if game.roll_graft("elite") in elites:
			seen_early = true
	check(not seen_early, "avant d'avoir atteint l'étage, aucune greffe d'étage n'est tirée")
	game.etage_max = 3
	var seen := {}
	for i in 400:
		seen[game.roll_graft("elite")] = true
	var n_seen := 0
	for id in elites:
		if seen.has(id):
			n_seen += 1
	check(n_seen == elites.size(), "une fois l'étage atteint, elles sortent des élites (%d sur %d)" % [n_seen, elites.size()])
	var floors: Dictionary = load("res://scripts/content.gd").etages()["etages"]
	var fixed_ok := true
	for n in floors:
		var cfg: Dictionary = floors[n].get("gardiens_cfg", {})
		for g in cfg:
			var gid := str(cfg[g].get("greffe", ""))
			fixed_ok = fixed_ok and gid != "" and grafts.has(gid) and "boss" in grafts[gid]["sources"] and int(grafts[gid].get("min_etage", 0)) == int(n)
	check(fixed_ok, "chaque vraie forme donne la greffe de son étage")
	game.etage_max = 0

	print("Couronne : un emplacement par étage fait")
	var cr: Dictionary = load("res://scripts/content.gd").crown()
	check(int(cr.get("per_etage", 0)) == 1, "crown.json › per_etage = 1")
	game.flags = {}
	var base: int = game.crown_size(game.flags)
	var goals: int = game.etages_with_goals()
	check(goals >= 3, "au moins trois étages ont un gardien (%d)" % goals)
	game.flags[Etages.flag(1, "mycelium")] = true
	check(game.crown_size(game.flags) == base, "un seul gardien de l'étage vaincu : pas encore d'emplacement")
	game.flags[Etages.flag(1, "nymphe")] = true
	check(game.crown_size(game.flags) == base, "les deux gardiens vaincus, l'épreuve de la larve à faire : pas encore d'emplacement")
	game.flags[Etages.flag(1, "larve")] = true
	check(game.etages_done(game.flags) == 1 and game.crown_size(game.flags) == base + 1, "l'étage I fait : +1 emplacement")
	game.flags = {}
