## Test du partage de builds (jalon Vitrine, lot S, scripts/build_share.gd) : aller-retour du code
## (build → code → build identique, puis chargé dans une autre partie), codes abîmés refusés, nœuds
## sous la cendre et greffes pas encore trouvées laissés de côté, panneau (copier, coller) et nom de
## l'image enregistrée.
## Lancer : tools/godot.sh --headless -s res://tests/partage_test.gd
extends SceneTree

const TreePlanner = preload("res://scripts/tree_planner.gd")
const Content = preload("res://scripts/content.gd")
const BuildShare = preload("res://scripts/build_share.gd")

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


## Apprend le chemin le plus court vers chaque cible (nœuds ouverts seulement).
func _learn_to(target: int) -> bool:
	var p: Array = TreePlanner.shortest_path(game.tree, game.allocated, target)
	if p.is_empty():
		return false
	for id in p:
		if not game.allocate(id):
			return false
	return true


## Un nœud de l'anneau « ring », de la branche « bi », qu'on peut apprendre par un chemin sans règle.
func _target(ring: int, bi: int) -> int:
	for n in game.tree.nodes:
		if n["ring"] != ring or n["branch"] != bi or n["type"] in ["withered", "mutation"] or n["requires_flag"] != "":
			continue
		var p: Array = TreePlanner.shortest_path(game.tree, game.allocated, n["id"])
		if p.is_empty():
			continue
		var ok := true
		for id in p:
			if game.lock_reason(id) != "" or game.tree.nodes[id]["type"] == "mutation" or game.tree.nodes[id]["requires_flag"] != "":
				ok = false
		if ok:
			return n["id"]
	return -1


func _run() -> void:
	game = root.get_node("Game")
	game.reset()
	game.points = 60

	print("Aller-retour du code")
	var learned := 0
	for bi in 3:
		var t := _target(6, bi)
		if t >= 0 and _learn_to(t):
			learned += 1
	check(learned >= 2 and game.allocated.size() > 12, "un build de %d nœuds sur %d branches" % [game.allocated.size() - 1, learned])
	# Un choix fait sur une maîtrise ou une mutation apprise, s'il y en a une.
	for id in game.allocated:
		if not game.tree.nodes[id]["choices"].is_empty():
			game.set_choice(id, game.tree.nodes[id]["choices"].size() - 1)
			break
	var grafts: Array = Content.grafts().keys()
	game.set_graft(0, grafts[0])
	var plan_target := _target(9, 0)
	game.flags["plan_arbre"] = game.tree.nodes[plan_target]["uid"] if plan_target >= 0 else ""
	game.rename_build(game.active_build, "Épines & sang")
	var live: Dictionary = game.capture_build()
	var code: String = BuildShare.encode(live)
	print("  code : %d caractères" % code.length())
	check(code.begins_with(BuildShare.PREFIX), "le code commence par %s" % BuildShare.PREFIX)
	check(not code.contains("+") and not code.contains("/") and not code.contains("=") and not code.contains(" "), "le code passe dans un message ou une URL")
	check(code.length() < 2000, "le code reste court (%d caractères)" % code.length())
	var back: Dictionary = BuildShare.decode(code)
	check(back["allocated"] == live["allocated"], "mêmes nœuds appris")
	check(back["choices"] == live["choices"], "mêmes choix")
	check(back["crown"] == live["crown"].map(func(g): return str(g)), "même couronne")
	check(back["plan"] == live["plan"], "même plan")
	check(back["name"] == "Épines & sang", "même nom (accents compris)")
	check(BuildShare.decode("  " + code.substr(0, 40) + "\n" + code.substr(40) + "\n") == back, "un code coupé par des retours à la ligne se lit")
	check(BuildShare.encode(back) == code, "réencodé, le code ne change pas")

	print("Codes refusés")
	check(BuildShare.decode("").is_empty(), "code vide")
	check(BuildShare.decode("bonjour").is_empty(), "texte quelconque")
	check(BuildShare.decode(BuildShare.PREFIX).is_empty(), "préfixe seul")
	check(BuildShare.decode(code.substr(0, code.length() / 2)).is_empty(), "code tronqué")
	check(BuildShare.decode(BuildShare.PREFIX + "!!!!").is_empty(), "caractères étrangers")
	var flipped := code.substr(0, 30) + ("A" if code[30] != "A" else "B") + code.substr(31)
	check(BuildShare.decode(flipped).is_empty(), "un caractère changé")
	var packed := "[1,2]".to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	var not_build := BuildShare.PREFIX + Marshalls.raw_to_base64(BuildShare._check(packed) + packed).replace("+", "-").replace("/", "_").replace("=", "")
	check(BuildShare.decode(not_build).is_empty(), "données qui ne sont pas un build")

	print("Chargé dans une autre partie")
	var want: Array = live["allocated"]
	game.reset()
	game.points = want.size() + 5
	check(game.allocated.size() == 1 and BuildShare.free_slot(game) == 1, "partie neuve, emplacement 2 libre")
	var res: Dictionary = BuildShare.store(game, back, 1)
	check(res["ok"] and res["nodes"] == want.size() and res["unknown"] == 0, "rangé dans l'emplacement 2 : %d nœuds" % res["nodes"])
	check(res["missing_grafts"] == 1 and res["grafts"] == 0, "la greffe pas encore trouvée n'est pas donnée")
	check(game.build_name(1) == "Épines & sang" and not game.build_empty(1), "l'emplacement prend le nom du build")
	check(game.allocated.size() == 1, "coller ne change pas le build actif")
	check(game.switch_build(1), "« Charger » le build collé")
	check(game.allocated_uids() == want, "mêmes nœuds appris qu'à l'envoi")
	check(game.points == 5, "payés avec les points de la partie (%d restants)" % game.points)
	check(game.choices == live["choices"], "mêmes choix")
	check(not game.has_graft(grafts[0]) and not game.crown.has(grafts[0]), "aucune greffe offerte")
	check(str(game.flags.get("plan_arbre", "")) == live["plan"], "même plan")
	check(not BuildShare.store(game, back, game.active_build)["ok"], "on ne colle pas par-dessus le build actif")

	print("Moins de points, greffe trouvée")
	game.reset()
	game.give_graft(grafts[0])
	game.points = 4
	res = BuildShare.store(game, back, 2)
	check(res["grafts"] == 1 and res["missing_grafts"] == 0, "une greffe déjà trouvée est posée")
	check(game.switch_build(2), "chargé")
	check(game.allocated.size() == 5 and game.points == 0, "4 points : 4 nœuds, les plus près de la graine")
	var planned: Array = str(game.flags.get("plan_arbre", "")).split(",", false)
	check(planned.size() >= want.size() - 4, "le reste attend dans le plan (%d)" % planned.size())
	check(game.crown.has(grafts[0]), "la greffe est posée")

	print("Nœuds sous la cendre")
	game.reset()
	game.points = 80
	var ash := -1
	var flag := ""
	for n in game.tree.nodes:
		if n["requires_flag"] != "" and not n.get("heritage", false) and n["type"] not in ["mutation"]:
			game.flags[n["requires_flag"]] = true
			if _learn_to(n["id"]):
				ash = n["id"]
				flag = n["requires_flag"]
				break
			game.flags.erase(n["requires_flag"])
			game.reset()
			game.points = 80
	check(ash >= 0, "un build qui passe par un nœud libéré (%s)" % flag)
	var ash_code: String = BuildShare.encode(game.capture_build())
	var ash_uids: Array = game.allocated_uids()
	game.reset()
	game.points = 80
	res = BuildShare.store(game, BuildShare.decode(ash_code), 1)
	var stored: Dictionary = game.builds[1]
	check(res["ok"] and not (stored["allocated"] as Array).has(game.tree.nodes[ash]["uid"]), "le nœud sous la cendre n'est pas appris")
	check(str(stored["plan"]).split(",", false).has(game.tree.nodes[ash]["uid"]), "il attend dans le plan")
	check(res["nodes"] + res["planned"] >= ash_uids.size(), "rien n'est perdu (%d appris + %d au plan)" % [res["nodes"], res["planned"]])

	print("Panneau")
	game.reset()
	game.points = 10
	var TreeBuilds = load("res://scripts/tree_builds.gd")
	var panel = TreeBuilds.new()
	root.add_child(panel)
	await process_frame
	var labels: Array = panel.pad_controls().map(func(b): return b.text)
	check(labels.has("Copier le code") and labels.has("Coller un code") and labels.has("Enregistrer l'image"), "boutons du partage (manette comprise)")
	var copied: String = panel.copy_code()
	check(BuildShare.decode(copied)["allocated"] == game.allocated_uids(), "« Copier le code » donne le build actif")
	check(not panel.paste_code("n'importe quoi")["ok"], "un texte qui n'est pas un code est refusé")
	res = panel.paste_code(code)
	check(res["ok"] and not game.build_empty(1), "« Coller un code » remplit le premier emplacement libre")
	for i in game.build_slots():
		if game.build_empty(i):
			panel.paste_code(code)
	check(not panel.paste_code(code)["ok"], "sans emplacement libre, coller est refusé")
	panel.queue_free()

	print("Image")
	var nm: String = BuildShare.picture_name("Épines & sang / test")
	check(nm.begins_with("arbre-épines-sang-test-") and nm.ends_with(".png"), "nom de fichier sans caractère interdit (%s)" % nm)
	check(BuildShare.picture_name("").begins_with("arbre-2"), "nom sans build")
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color.DARK_GREEN)
	var dir := ProjectSettings.globalize_path("user://partage_test")
	var path: String = BuildShare.save_picture(img, "Essai", dir)
	check(path != "" and FileAccess.file_exists(path), "image enregistrée (%s)" % path)
	var again := Image.load_from_file(path) if path != "" else null
	check(again != null and again.get_size() == Vector2i(64, 32), "elle se relit")
	if path != "":
		DirAccess.remove_absolute(path)
	check(BuildShare.save_picture(null, "x", dir) == "", "rien à enregistrer : échec propre")

	game.reset()
	print("partage_test : %s" % ("OK" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)
