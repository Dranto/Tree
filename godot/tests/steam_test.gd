## Test de la passerelle Steam (jalon 12 D), sans Steam : le jeu tourne pareil sans la bibliothèque,
## puis un faux Steam (tests/steam_fake.gd) vérifie les succès (un par boss, rattrapage au
## chargement), Steam Cloud (la copie la plus récente gagne), la présence enrichie, le Steam Deck
## (échelle de texte par défaut, clavier virtuel) et les crochets des arènes de boss.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/steam_test.gd
## Écrit dans user:// (sauvegarde et options) : tools/unit-tests.sh l'isole dans son propre dossier.
extends SceneTree

const SteamFake = preload("res://tests/steam_fake.gd")

var failures := 0
var bridge
var fakes: Array = []


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _fake():
	var f = SteamFake.new()
	fakes.append(f)
	return f


func _save_bytes(saved_at: int) -> PackedByteArray:
	return JSON.stringify({"format": "seve-save", "version": 8, "saved_at": saved_at, "game": {"level": 3}}).to_utf8_buffer()


func _write(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _saved_at(path: String) -> int:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return int(d.get("saved_at", -1)) if d is Dictionary else -1


func _run() -> void:
	bridge = root.get_node("SteamBridge")
	var save = root.get_node("SaveGame")
	var settings = root.get_node("Settings")
	var game = root.get_node("Game")
	var SAVE: String = bridge.SAVE_PATH
	var CFG: String = bridge.SETTINGS_PATH

	print("Sans Steam")
	check(not bridge.active() and bridge.status == "absent", "pas de bibliothèque GodotSteam : la passerelle est inactive (%s)" % bridge.status)
	bridge.unlock("BOSS_RONCE")
	bridge.set_region("ronce")
	bridge.sync_achievements({"ronce_boss_vaincu": true})
	bridge.cloud_push(SAVE)
	check(not bridge.text_input_available() and not bridge.ask_text("x", "y", 24, func(_t): pass), "pas de clavier virtuel sans Steam")
	check(save.save_now(null) and save.has_save(), "la sauvegarde s'écrit comme avant")
	check(not bridge.attach(null) and not bridge.active(), "attach(null) laisse le jeu sans Steam")

	print("App ID et succès")
	var steam_json = JSON.parse_string(FileAccess.get_file_as_string("res://data/steam.json"))
	check(steam_json is Dictionary and bridge.app_id() == int(steam_json["app_id"]) and bridge.app_id() == 480, "App ID lu dans data/steam.json, 480 en attendant le vrai (%d)" % bridge.app_id())
	check(not FileAccess.file_exists("res://steam_appid.txt"), "pas de second endroit pour l'App ID (steam_appid.txt)")
	var Demo = load("res://scripts/demo.gd")
	Demo.forced = 1
	check(bridge.app_id() == int(steam_json["demo_app_id"]) and bridge.achievements() == ["BOSS_RONCE"], "démo : App ID de la démo, un seul succès (BOSS_RONCE)")
	check(bridge.earned({"ronce_boss_vaincu": true, "spore_boss_vaincu": true}) == ["BOSS_RONCE"], "démo : seul le succès de la Mère-Ronce peut se débloquer")
	Demo.forced = -1
	print("Liste de souhaits")
	var Wishlist = load("res://scripts/wishlist.gd")
	Demo.forced = 1
	check(Wishlist.app_id() == int(steam_json["app_id"]), "la liste de souhaits vise le jeu complet (app_id), pas la démo")
	check(Wishlist.url() == "https://store.steampowered.com/app/%d" % Wishlist.app_id(), "adresse de repli : la page boutique du jeu (%s)" % Wishlist.url())
	var shop = _fake()
	check(not bridge.open_store(480), "sans Steam, open_store() laisse le navigateur faire")
	bridge.attach(shop)
	check(Wishlist.open(bridge) == "overlay" and shop.store_opened == [[480, 0]], "avec Steam : la page s'ouvre dans l'overlay")
	shop.overlay = false
	check(not bridge.open_store(480) and shop.store_opened.size() == 1, "overlay coupé : rien dans l'overlay (repli navigateur)")
	bridge.attach(null)
	Demo.forced = 0
	check(Wishlist.open(bridge) == "" and not Wishlist.available(), "jeu complet : pas de liste de souhaits")
	Demo.forced = -1
	check(bridge.missing_api(_fake()).is_empty(), "le faux Steam a toutes les fonctions GodotSteam utilisées (API)")
	check(bridge.missing_api(null) == bridge.API.keys(), "sans Steam, toutes les fonctions manquent")
	check(bridge.BOSS_ACHIEVEMENTS == ["BOSS_RONCE", "BOSS_SPORE", "BOSS_VENT", "BOSS_SEVE", "BOSS_AUBE", "BOSS_RACINE", "BOSS_FINALE"], "un succès par boss, noms convenus")
	check(bridge.ACHIEVEMENTS == bridge.BOSS_ACHIEVEMENTS + ["CYCLE_2", "CYCLE_3"] + bridge.FORME_ACHIEVEMENTS.keys() + ["DESCENTE"] + bridge.COLLECTION_ACHIEVEMENTS, "plus un succès par cycle fini (CYCLE_2, CYCLE_3), par vraie forme, pour la descente et pour le contenu facultatif")
	check(bridge.FORME_ACHIEVEMENTS.size() == 7 and bridge.forme_achievement(1, "nymphe") == "FORME_NYMPHE" and bridge.forme_achievement(4, "racine") == "FORME_RACINE" and bridge.forme_achievement(1, "racine") == "", "sept vraies formes, une par gardien d'étage")
	var etages = root.get_node("Etages")
	for a in bridge.FORME_ACHIEVEMENTS:
		var e: Array = bridge.FORME_ACHIEVEMENTS[a]
		check(str(e[1]) in etages.value("gardiens", [], e[0]), "%s : gardien %s décrit à l'étage %d" % [a, e[1], e[0]])
	check([1, 2, 3, 4].map(bridge.etage_presence) == ["humus", "galeries", "nappe", "fond"], "jetons de présence des quatre étages")
	var Regions = load("res://scripts/regions.gd")
	var all_flags := {"finale_vaincue": true}
	for id in ["ronce", "spore", "vent", "seve", "aube", "racine"]:
		all_flags[Regions.boss_flag(id)] = true
		check(bridge.boss_achievement(id) in bridge.ACHIEVEMENTS, "région %s : succès %s" % [id, bridge.boss_achievement(id)])
	check(bridge.earned({"etage2_rhizome": true, "etage4_racine": true, "fond_vaincu": true}) == ["FORME_RHIZOME", "FORME_RACINE", "DESCENTE"], "vraies formes et descente rattrapées d'après les drapeaux d'étage")
	check(bridge.earned({"etage1_nymphe_heritage": true, "etage4_racine_heritage": true}, 2) == bridge.BOSS_ACHIEVEMENTS + ["FORME_NYMPHE", "FORME_RACINE", "DESCENTE"], "cycle suivant : vraies formes et descente des cycles passés rattrapées d'après leurs héritages")
	check(bridge.earned(all_flags, 1).size() == 7, "tous les boss vaincus au cycle 1 : 7 succès, aucun de cycle")
	check(bridge.earned(all_flags, 2).size() == 8 and "CYCLE_2" in bridge.earned(all_flags, 2) and not ("CYCLE_3" in bridge.earned(all_flags, 2)), "Flétrissure vaincue au cycle 2 : CYCLE_2")
	check("CYCLE_2" in bridge.earned(all_flags, 3) and "CYCLE_3" in bridge.earned(all_flags, 3) and "CYCLE_3" in bridge.earned(all_flags, 5), "cycle 3 fini : CYCLE_2 et CYCLE_3 ; au-delà, rien de plus")
	check(not ("CYCLE_2" in bridge.earned({"ronce_boss_vaincu": true}, 2)), "cycle 2 en cours, Flétrissure debout : pas de succès de cycle")
	check(bridge.earned({}, 2).size() == 7 and not ("CYCLE_2" in bridge.earned({}, 2)), "cycle 2 neuf : les 7 boss du cycle 1 rattrapés, pas encore CYCLE_2")
	check("CYCLE_2" in bridge.earned({}, 3) and not ("CYCLE_3" in bridge.earned({}, 3)), "cycle 3 neuf : CYCLE_2 rattrapé (cycle 2 fini), pas CYCLE_3")
	Demo.forced = 1
	check(bridge.earned(all_flags, 3) == ["BOSS_RONCE"], "démo : aucun succès de cycle (pas de NG+)")
	Demo.forced = -1
	# Contenu facultatif (F-E) : épreuves, masques, trouvailles, Difficile.
	var epr := {"succes_epreuve_larve": true, "succes_epreuve_greffe": true}
	check(not ("TROIS_EPREUVES" in bridge.earned(epr)), "deux épreuves sur trois : pas de TROIS_EPREUVES")
	check("TROIS_EPREUVES" in bridge.earned({"etage1_larve": true, "etage2_greffe": true, "etage3_remontee": true}), "les trois épreuves du cycle : TROIS_EPREUVES")
	check("TROIS_EPREUVES" in bridge.earned({"succes_epreuve_larve": true, "succes_epreuve_greffe": true, "succes_epreuve_remontee": true}, 2), "épreuves faites aux cycles passés : TROIS_EPREUVES (drapeaux succes_ gardés)")
	var masks := {}
	for mid in Masques.ids():
		masks[Masques.PREFIX + mid] = true
	check("DIX_MASQUES" in bridge.earned(masks) and not ("DIX_MASQUES" in bridge.earned({"masque_" + str(Masques.ids()[0]): true})), "tous les masques : DIX_MASQUES, un seul : non")
	var cur := {}
	for cid in bridge.curio_ids():
		cur["curio_" + cid] = true
	check(bridge.curio_ids().size() >= 18 and "TROUVAILLES" in bridge.earned(cur), "toutes les trouvailles : TROUVAILLES")
	cur.erase("curio_" + bridge.curio_ids()[0])
	check(not ("TROUVAILLES" in bridge.earned(cur)), "une trouvaille manquante : pas de TROUVAILLES")
	check(bridge.earned({"succes_ronce_difficile": true}) == ["RONCE_DIFFICILE"] and bridge.earned({"succes_finale_difficile": true}) == ["FINALE_DIFFICILE"], "Difficile : un succès par boss, d'après le drapeau succes_")
	check(not ("TROIS_EPREUVES" in root.get_node("Cycles").kept_flags(epr)) and root.get_node("Cycles").kept_flags({"succes_epreuve_larve": true}).has("succes_epreuve_larve"), "les drapeaux succes_ passent au cycle suivant")
	check(bridge.earned({"ronce_coeur_purifie": true, "spore_boss_vaincu": false}).is_empty(), "un Cœur purifié ou un drapeau faux ne débloque rien")

	var f = _fake()
	check(bridge.attach(f) and bridge.active() and bridge.status == "actif", "un Steam qui répond est branché")
	check(OS.get_environment("SteamAppId") == "480", "App ID transmis à l'API Steam")
	bridge.unlock("BOSS_RONCE")
	bridge.unlock("BOSS_RONCE")
	bridge.unlock("PAS_UN_SUCCES")
	check(f.achievements == ["BOSS_RONCE"] and f.stores == 1, "succès envoyé une fois, identifiant inconnu ignoré")
	save.apply({"game": {"level": 9, "flags": {"vent_boss_vaincu": true, "finale_vaincue": true, "aube_coeur_purifie": true}}}, null)
	check("BOSS_VENT" in f.achievements and "BOSS_FINALE" in f.achievements and not ("BOSS_AUBE" in f.achievements), "rattrapage au chargement : boss déjà vaincus débloqués")
	etages.guardian_defeated.emit(1, "mycelium")
	etages.guardian_defeated.emit(3, "socle")
	check("FORME_MYCELIUM" in f.achievements and "FORME_SOCLE" in f.achievements and not ("DESCENTE" in f.achievements), "gardien d'étage vaincu : sa vraie forme")
	etages.guardian_defeated.emit(4, "racine")
	check("FORME_RACINE" in f.achievements and "DESCENTE" in f.achievements, "racine du fond vaincue : FORME_RACINE et DESCENTE")
	f.achievements.clear()
	bridge._unlocked.clear()
	game.cycle = 2
	bridge.unlock_finale(root.get_node("Cycles").current())
	check("CYCLE_2" in f.achievements and not ("CYCLE_3" in f.achievements), "mort de la Flétrissure au cycle 2 : CYCLE_2 envoyé")
	game.cycle = 3
	bridge.unlock_finale(root.get_node("Cycles").current())
	check("CYCLE_3" in f.achievements and f.achievements.count("CYCLE_2") == 1, "au cycle 3 : CYCLE_3, sans renvoyer CYCLE_2")
	f.achievements.clear()
	bridge._unlocked.clear()
	save.apply({"game": {"level": 9, "cycle": 2, "flags": {"finale_vaincue": true}}}, null)
	check("CYCLE_2" in f.achievements, "rattrapage au chargement d'une sauvegarde de cycle 2 dont la Flétrissure est vaincue")
	game.cycle = 1
	var g = _fake()
	g.init_ok = false
	check(not bridge.attach(g) and not bridge.active(), "Steam qui refuse l'initialisation : le jeu continue sans")

	print("Présence enrichie")
	f = _fake()
	bridge.attach(f)
	bridge.set_region("spore")
	check(f.presence.get("region") == "spore" and f.presence.get("steam_display") == "#Explore", "région en cours envoyée")
	f.presence["region"] = "touché"
	bridge.set_region("spore")
	check(f.presence["region"] == "touché", "même région : pas de nouvel envoi")
	bridge.set_region("")
	check(f.presence.is_empty(), "hors région : présence effacée")
	# Hors du projet Godot (non exporté) : steam/ à la racine du dépôt.
	var vdf := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../steam/rich_presence.vdf"))
	for id in ["graine", "ronce", "spore", "vent", "seve", "aube", "racine", "finale"]:
		check(vdf.contains("\"#Region_%s\"" % id), "jeton de présence #Region_%s (steam/rich_presence.vdf)" % id)
	for tok in ["humus", "galeries", "nappe", "fond"]:
		check(vdf.count("\"#Region_%s\"" % tok) == 2, "présence « %s » en français et en anglais" % tok)

	print("Steam Cloud")
	# Cloud plus récent que le disque : la copie du Cloud est reprise, l'ancienne gardée en .bak.
	_write(SAVE, _save_bytes(100))
	f = _fake()
	f.cloud["partie_1.json"] = {"bytes": _save_bytes(200), "time": 1}
	bridge.attach(f)
	check(_saved_at(SAVE) == 200 and _saved_at(SAVE + ".bak") == 100, "sauvegarde plus récente dans le Cloud : reprise (date saved_at)")
	check(f.writes.has("settings.cfg") or not FileAccess.file_exists(CFG), "options locales absentes du Cloud : envoyées")
	# Ancien nom du Cloud (une seule place, avant F-E) : repris comme place 1.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	f = _fake()
	f.cloud["partie.json"] = {"bytes": _save_bytes(250), "time": 1}
	bridge.attach(f)
	check(_saved_at(SAVE) == 250 and f.writes.has("partie_1.json"), "ancien « partie.json » du Cloud : repris comme place 1")
	# Disque plus récent : il est envoyé.
	_write(SAVE, _save_bytes(300))
	f = _fake()
	f.cloud["partie_1.json"] = {"bytes": _save_bytes(200), "time": 2000000000}
	bridge.attach(f)
	check(_saved_at(SAVE) == 300 and f.writes.has("partie_1.json"), "sauvegarde locale plus récente : envoyée au Cloud")
	var sent = JSON.parse_string((f.cloud["partie_1.json"]["bytes"] as PackedByteArray).get_string_from_utf8())
	check(sent is Dictionary and int(sent["saved_at"]) == 300, "le Cloud contient la sauvegarde locale")
	# Disque tronqué (coupure pendant l'écriture), plus récent par sa date de fichier : il n'écrase pas le
	# Cloud, c'est la copie saine du Cloud qui revient.
	var cut := _save_bytes(500)
	_write(SAVE, cut.slice(0, cut.size() / 2))
	f = _fake()
	f.cloud["partie_1.json"] = {"bytes": _save_bytes(450), "time": 1}
	bridge.attach(f)
	check(_saved_at(SAVE) == 450 and not f.writes.has("partie_1.json"), "sauvegarde locale tronquée : le Cloud n'est pas écrasé, sa copie saine revient")
	# Rien sur le disque : le Cloud est repris (nouvelle machine).
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	f = _fake()
	f.cloud["partie_1.json"] = {"bytes": _save_bytes(400), "time": 1}
	bridge.attach(f)
	check(_saved_at(SAVE) == 400, "nouvelle machine : la sauvegarde du Cloud est posée")
	# Écritures du jeu → Cloud.
	f.writes.clear()
	save.save_now(null)
	settings.save_settings()
	check(f.writes.has("partie_1.json") and f.writes.has("settings.cfg"), "chaque écriture de la sauvegarde et des options part dans le Cloud")
	f.writes.clear()
	save.save_now(null, "user://saves/autre.json")
	check(f.writes.is_empty(), "un autre fichier (tests, essais) n'est pas envoyé")
	# Options : la date du fichier départage.
	var cfg_local := FileAccess.get_file_as_bytes(CFG)
	var cfg_cloud := ("[access]\n\ntext_scale=1.3\n").to_utf8_buffer()
	f = _fake()
	f.cloud["settings.cfg"] = {"bytes": cfg_cloud, "time": 4000000000}
	f.cloud["partie_1.json"] = {"bytes": FileAccess.get_file_as_bytes(SAVE), "time": 1}
	bridge.attach(f)
	check(FileAccess.get_file_as_bytes(CFG) == cfg_cloud, "options plus récentes dans le Cloud : reprises")
	_write(CFG, cfg_local)
	f = _fake()
	f.cloud_enabled = false
	f.cloud["settings.cfg"] = {"bytes": cfg_cloud, "time": 4000000000}
	bridge.attach(f)
	save.save_now(null)
	check(FileAccess.get_file_as_bytes(CFG) == cfg_local and f.writes.is_empty(), "Cloud désactivé par le joueur : rien n'est lu ni écrit")

	print("Steam Deck")
	bridge.attach(null)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	OS.set_environment("SteamDeck", "1")
	settings.text_scale = 1.0
	settings.load_settings()
	check(is_equal_approx(settings.text_scale, settings.DECK_TEXT_SCALE) and settings.DECK_TEXT_SCALE in settings.TEXT_SCALES, "sur le Deck, texte plus grand par défaut (%.2f)" % settings.text_scale)
	check(settings.fullscreen, "sur le Deck, plein écran par défaut")
	settings.text_scale = 1.0
	settings.save_settings()
	settings.text_scale = 1.3
	settings.load_settings()
	check(is_equal_approx(settings.text_scale, 1.0), "un choix enregistré l'emporte sur le défaut du Deck")
	OS.set_environment("SteamDeck", "")
	settings.fullscreen = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	settings.text_scale = 1.0
	settings.load_settings()
	check(is_equal_approx(settings.text_scale, 1.0), "hors Deck, taille normale par défaut")

	f = _fake()
	bridge.attach(f)
	check(not bridge.is_deck() and not bridge.text_input_available(), "PC sans Big Picture : pas de clavier virtuel")
	f.deck = true
	check(bridge.is_deck() and bridge.text_input_available(), "Deck détecté par l'API Steam : clavier virtuel disponible")
	check(Loc.steam_language == "french", "la langue du jeu choisie dans Steam est lue au démarrage")
	var got := [""]
	check(bridge.ask_text("Nom du build", "Build 1", 24, func(t: String): got[0] = t), "clavier plein écran ouvert")
	check(f.text_input.get("current") == "Build 1" and f.text_input.get("max") == 24, "le nom actuel et la longueur maximale sont transmis")
	f.gamepad_text_input_dismissed.emit(true, "Fouet sanglant", 480)
	check(got[0] == "Fouet sanglant", "le texte validé revient au jeu")
	bridge.ask_text("Nom du build", "x", 24, func(t: String): got[0] = t)
	f.gamepad_text_input_dismissed.emit(false, "", 480)
	check(got[0] == "Fouet sanglant", "saisie annulée : rien ne change")
	var opened := [0]
	bridge.overlay_opened.connect(func(): opened[0] += 1)
	f.overlay_toggled.emit(true, true, 480)
	f.overlay_toggled.emit(false, true, 480)
	check(opened[0] == 1, "overlay Steam ouvert : la passerelle le dit au jeu (pause), une fois, pas à la fermeture")
	check("SteamBridge.overlay_opened.connect(_pause_on_focus_loss)" in FileAccess.get_file_as_string("res://scripts/main.gd"), "main.gd met la partie en pause à l'ouverture de l'overlay")

	# Crochets du jeu : arènes de boss (succès), boucle de main (présence), panneau des builds.
	print("Dans le jeu")
	game.reset()
	f = _fake()
	f.deck = true
	bridge.attach(f)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 90:
		await physics_frame
	check(f.presence.get("region", "") != "", "la boucle du jeu envoie la région du héros (%s)" % f.presence.get("region", ""))
	main.arena.boss_defeated()
	check("BOSS_" + main.arena.region.to_upper() in f.achievements, "mort de la Mère-Ronce : succès %s" % ("BOSS_" + main.arena.region.to_upper()))
	if main.get("finale") != null:
		main.finale.boss_defeated()
		check("BOSS_FINALE" in f.achievements and not ("CYCLE_2" in f.achievements), "mort de la Flétrissure : succès BOSS_FINALE (cycle 1 : pas de succès de cycle)")
	# Frise Timeline : entrée, phase, victoire d'un boss ; étage ; vraie forme ; fin.
	print("Frise Timeline")
	f.timeline.clear()
	var nm: String = Loc.data(main.arena.boss_name)
	bridge.boss_entered(main.arena.boss_name)
	check(f.timeline.size() == 1 and nm in f.timeline[0][0] and f.timeline[0][2] == "steam_attack", "entrée en arène : un marqueur")
	check(f.tooltip.contains(nm) and f.game_modes.back() == 1, "état « combat » sur la frise, mode en jeu")
	bridge.boss_phase(main.arena.boss_name, 2)
	check(f.timeline.size() == 2 and "2" in f.timeline[1][0], "changement de phase : un marqueur")
	bridge.boss_won(main.arena.boss_name)
	check(f.timeline.size() == 3 and f.timeline[2][2] == "steam_completed" and f.timeline[2][5] == 2 and f.tooltip == "", "victoire : marqueur à clip, état effacé")
	game.etage_entered.emit(2)
	check(f.timeline.size() == 4 and f.timeline[3][2] == "steam_flag", "entrée dans un étage : un marqueur")
	game.etage_entered.emit(0)
	check(f.timeline.size() == 4, "retour en surface : rien")
	root.get_node("Etages").guardian_defeated.emit(1, "mycelium")
	check(f.timeline.size() == 5 and f.timeline[4][2] == "steam_crown", "vraie forme vaincue : un marqueur")
	bridge.ending_begun()
	check(f.timeline.size() == 6 and f.timeline[5][2] == "steam_ribbon", "la fin : un marqueur")
	bridge.boss_entered("x")
	bridge.attach(null)
	bridge.boss_entered("x")
	bridge.timeline_event("a", "", "steam_flag")
	check(f.timeline.size() == 7, "sans Steam : rien n'est envoyé, rien ne plante")
	f = _fake()
	f.deck = true
	bridge.attach(f)
	var TreeBuilds = load("res://scripts/tree_builds.gd")
	var panel = TreeBuilds.new()
	root.add_child(panel)
	await process_frame
	var renames: Array = []
	for b in panel.find_children("*", "Button", true, false):
		if b.text == "Renommer":
			renames.append(b)
	check(renames.size() == game.build_slots(), "Deck : un bouton « Renommer » par build, joignable à la manette (%d)" % renames.size())
	check(panel.ask_name(0) and f.text_input.get("description") == "Nom du build", "« Renommer » ouvre le clavier de Steam")
	f.gamepad_text_input_dismissed.emit(true, "Racines", 480)
	check(game.build_name(0) == "Racines", "le build est renommé")
	panel.queue_free()
	main.queue_free()
	await process_frame

	bridge.attach(null)
	for x in fakes:
		x.free()
	print("RÉSULTAT : ", "OK" if failures == 0 else "%d échec(s)" % failures)
	quit(0 if failures == 0 else 1)
