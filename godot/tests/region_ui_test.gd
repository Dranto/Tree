## Test de la carte, du journal, du suivi d'objectif, de l'ambiance et du son de plusieurs régions : la région
## factice des tests (tests/regions/essai.json, avec sa section « audio ») s'ajoute à Ronce, et tout se lit dans
## les fichiers de régions, sans rien écrire de propre à une région.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/region_ui_test.gd
## Ne lit ni n'écrit la sauvegarde par défaut.
extends SceneTree

const Regions = preload("res://scripts/regions.gd")
const RegionAudio = preload("res://scripts/region_audio.gd")
const Synth = preload("res://scripts/synth.gd")
const MusicSynth = preload("res://scripts/music_synth.gd")

# region_ui.gd lit l'autoload Game : chargé à l'exécution, pas à la compilation du test.
var RegionUi
var failures := 0
var main


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Textes de tous les Label d'un nœud.
func _texts(n: Node, out: Array) -> Array:
	if n is Label:
		out.append(n.text)
	for c in n.get_children():
		_texts(c, out)
	return out


func _run() -> void:
	var game = root.get_node("Game")
	var obj = root.get_node("Objectives")
	RegionUi = load("res://scripts/region_ui.gd")
	Regions.set_extra_dirs(["res://tests/regions/"], ["racine"])
	game.reset()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.autosave_enabled = false
	await _frames(3)
	main.spawn_timer = 1.0e9
	main.set_physics_process(false)
	main.player.set_physics_process(false)

	print("Régions")
	check(Regions.ids()[0] == "ronce" and "essai" in Regions.ids(), "Ronce d'abord, et la région d'essai (%s)" % [Regions.ids()])
	check(RegionUi.full_name("essai") == "Région d'essai" and RegionUi.short_name("essai") == "Essai", "noms lus dans le fichier de la région")
	var p: Dictionary = RegionUi.progress("essai", {})
	check(p["sanctuaires"] == [0, 1] and not p["coeur"] and not p["boss"], "avancement de départ : rien de fait")
	var flags := {"sanctuaire_essai_halte": true, "essai_coeur_purifie": true}
	check(RegionUi.progress("essai", flags)["sanctuaires"] == [1, 1] and RegionUi.state("essai", flags) == "Cœur purifié", "sanctuaire ravivé, Cœur purifié")
	check(RegionUi.state("essai", {"essai_boss_vaincu": true}) == "région purifiée", "boss vaincu : région purifiée")
	check(RegionUi.summary("ronce", {}) == "0 / 4 sanctuaires · 0 / 4 autels", "ligne d'avancement de Ronce : %s" % RegionUi.summary("ronce", {}))
	# Pour qui veut tout trouver : le boss vaincu, les secrets entrent dans l'avancement, et la région
	# devient « complète » quand tout y est ravivé.
	var won := {"ronce_boss_vaincu": true}
	check(RegionUi.summary("ronce", won) == "0 / 4 sanctuaires · 0 / 4 autels · 0 / 1 secret · 0 / 2 trouvailles · 0 / 1 masque", "boss vaincu : les secrets s'ajoutent : %s" % RegionUi.summary("ronce", won))
	check(RegionUi.state("ronce", won) == "région purifiée" and not RegionUi.complete("ronce", won), "boss vaincu, rien trouvé : pas encore complète")
	var all_ := won.duplicate()
	for pair in [["sanctuaries", "sanctuaire_"], ["altars", "autel_"], ["secrets", "secret_"]]:
		for spot in Regions.def("ronce").get(pair[0], []):
			all_[pair[1] + str(spot["id"])] = true
	# Les trouvailles (curiosites, drapeau curio_<id>) comptent aussi : une seule manque, pas complète.
	check(not RegionUi.complete("ronce", all_), "trouvailles non résolues : pas encore complète")
	all_["curio_ronce_haie"] = true
	check(RegionUi.progress("ronce", all_)["trouvailles"] == [1, 2] and RegionUi.summary("ronce", all_).contains("1 / 2 trouvailles"), "une trouvaille résolue sur deux : %s" % RegionUi.summary("ronce", all_))
	all_["curio_ronce_nid_aine"] = true
	all_["curio_ronce_nid_aine_vu"] = true
	# Les masques d'avant (data/masques.json, drapeau masque_<id>) aussi, dès que le fichier existe.
	for m in RegionUi.masks_of("region", "ronce"):
		all_["masque_" + str(m["id"])] = true
	check(RegionUi.complete("ronce", all_) and RegionUi.state("ronce", all_) == "région complète", "tout trouvé : région complète")
	all_.erase("ronce_boss_vaincu")
	check(not RegionUi.complete("ronce", all_), "tout trouvé mais boss debout : pas complète")

	print("Sous la graine (finale)")
	check(RegionUi.finale_state({}) == "scellée" and RegionUi.finale_state({"finale_ouverte": true}) == "brèche ouverte", "état de la finale : scellée, puis brèche ouverte")
	check(RegionUi.finale_state({"finale_ouverte": true, "finale_vaincue": true}) == "Flétrissure vaincue", "état de la finale : vaincue")
	check(RegionUi.finale_summary({}).begins_with("scellée  ·  0 / "), "légende : régions purifiées tant que la brèche est scellée : %s" % RegionUi.finale_summary({}))
	check(RegionUi.journal_section(obj.get_def("finale")) == RegionUi.UNDER_SEED_ID, "l'objectif de la finale va dans la section « sous la graine »")
	check(RegionUi.journal_section(obj.get_def("premier_noeud")) == "" and RegionUi.journal_section(obj.get_def("boss")) == "ronce", "les autres objectifs gardent leur section")

	print("Son et ambiance de la région")
	check(RegionAudio.of("essai").has("music"), "la section « audio » du fichier de la région prime")
	check("essai" in RegionAudio.music_regions() and not "ronce" in RegionAudio.music_regions(), "les régions qui ont leur musique (pas Ronce, qui garde la musique de base) : %s" % [RegionAudio.music_regions()])
	check(RegionAudio.boss_sound("essai", "eveil") == "vent_boss_eveil" and RegionAudio.boss_sound("essai", "phase") == "", "sons du boss : ceux qui sont réglés")
	check(RegionAudio.boss_sound("ronce", "mort") == "ronce_boss_mort", "Ronce : les sons de son boss (data/audio.json)")
	check(RegionAudio.validate().is_empty(), "réglages valides : %s" % [RegionAudio.validate()])
	check(MusicSynth.fingerprint("sombre", RegionAudio.music_style("essai")) != MusicSynth.fingerprint("sombre", {}), "la musique d'essai n'est pas celle de Ronce")

	var ambience = null
	for c in main.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("ambience.gd"):
			ambience = c
	check(ambience != null, "l'ambiance est dans la scène")
	if ambience != null:
		var spot: Vector2 = Regions.place("essai", {"dist": 1500.0, "side": 0.0})
		main.player.position = spot
		var styled := 0
		var plain := 0
		for i in 60:
			var m: Dictionary = ambience._new_mote(Rect2(spot - Vector2(300, 300), Vector2(600, 600)), true)
			if m.has("shape"):
				styled += 1
			else:
				plain += 1
		check(styled == 60 and plain == 0, "les particules nées dans la région prennent son style")
		var home: Vector2 = Regions.place("ronce", {"dist": 1500.0, "side": 0.0})
		var rp := 0
		for i in 20:
			if ambience._new_mote(Rect2(home - Vector2(300, 300), Vector2(600, 600)), true).has("shape"):
				rp += 1
		check(rp == 0, "dans Ronce : les cendres et le pollen de toujours")

	print("Carte")
	var q = main.quest_ui
	game.flags["sanctuaire_essai_halte"] = true
	q.toggle("carte")
	await _frames(2)
	var texts := _texts(q.world_map._legend, [])
	check("Région d'essai" in texts and "Région de Ronce" in texts, "la légende nomme chaque région")
	check("1 / 1 sanctuaires" in texts, "la légende donne l'avancement de la région d'essai : %s" % [texts])
	check(RegionUi.UNDER_SEED_NAME in texts and "scellée" in " ".join(texts.filter(func(t): return t.begins_with("scellée"))), "la légende montre la brèche sous la graine : %s" % [texts.slice(-8)])
	check(not "Arène de la Mère-Ronce" in texts, "plus de nom de boss écrit en dur")
	check(not "Reste à trouver" in texts and not "Secret trouvé" in texts, "aucun boss vaincu ni secret trouvé : la légende reste courte")
	q.close()
	# Le boss de Ronce vaincu : la carte montre ce qu'il y reste à trouver, et la légende l'explique.
	game.flags["ronce_boss_vaincu"] = true
	q.toggle("carte")
	await _frames(2)
	texts = _texts(q.world_map._legend, [])
	check("Reste à trouver" in texts and "Secret trouvé" in texts, "boss vaincu : la légende montre les lieux restants : %s" % [texts.slice(-12)])
	check(q.world_map.remaining_shown("ronce") and not q.world_map.remaining_shown("essai"), "les lieux restants paraissent seulement dans la région purifiée")
	check("Trouvaille" in texts, "boss vaincu : les trouvailles restantes de Ronce paraissent (légende : %s)" % [texts.slice(-12)])
	q.close()
	game.flags.erase("ronce_boss_vaincu")

	print("Feuille de sève (plus de journal ni de suivi écrit)")
	var tracker = q.tracker
	obj.complete("premier_noeud", true)
	check(tracker.find_children("*", "Label", true, false).is_empty(), "la feuille ne porte aucun texte")

	root.remove_child(main)
	main.queue_free()
	Regions.set_extra_dirs([])
	print("ÉCHECS : %d" % failures if failures > 0 else "Tout est bon.")
	quit(1 if failures > 0 else 0)
